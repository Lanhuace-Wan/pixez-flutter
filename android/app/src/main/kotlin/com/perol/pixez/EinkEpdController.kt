package com.perol.pixez

import android.app.Activity
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import java.lang.ref.WeakReference
import java.lang.reflect.Method
import java.lang.reflect.Modifier
import java.util.Locale

/**
 * Reflection-based Onyx Boox Qualcomm EPD hardware refresh controller.
 *
 * Based on official OnyxAndroidDemo & KOReader QualcommEPDController reflection
 * against hidden `android.view.View` methods present on Onyx Boox Qualcomm ROMs
 * (Poke 3 sdm660, Nova, Leaf, Page, Palma, Note Air, Go, Tab Ultra, etc.).
 *
 * Guaranteed zero side effects on non-Onyx/Boox Android devices: detection short-circuits
 * on Build.MANUFACTURER/Build.BRAND without probing hidden View methods or allocating a Handler.
 */
class EinkEpdController(activity: Activity) {

    companion object {
        private const val TAG = "PixEzEPD"

        const val EINK_WAVEFORM_UPDATE_FULL = 32
        const val EINK_WAVEFORM_UPDATE_PARTIAL = 0
        const val EINK_WAVEFORM_MODE_WAIT = 64
        const val EINK_WAVEFORM_MODE_DU = 1
        const val EINK_WAVEFORM_MODE_GC16 = 2
        const val EINK_WAVEFORM_MODE_REAGL = 6

        const val MODE_FULL =
            EINK_WAVEFORM_UPDATE_FULL + EINK_WAVEFORM_MODE_WAIT + EINK_WAVEFORM_MODE_GC16 // 98
        const val MODE_REGAL =
            EINK_WAVEFORM_UPDATE_PARTIAL + EINK_WAVEFORM_MODE_REAGL // 6
        const val MODE_PARTIAL =
            EINK_WAVEFORM_UPDATE_PARTIAL + EINK_WAVEFORM_MODE_GC16 // 2
        const val MODE_FAST =
            EINK_WAVEFORM_UPDATE_PARTIAL + EINK_WAVEFORM_MODE_DU // 1

        private const val DEFAULT_DELAY_FULL_MS = 110L
        private const val DEFAULT_DELAY_REGAL_MS = 65L
        private const val DEFAULT_DELAY_PARTIAL_MS = 65L
        private const val DEFAULT_DELAY_FAST_MS = 16L

        private const val SCHEME_WAVEFORM_GC16 = 5
        private const val SCHEME_NORMAL = 1
        private const val SCHEME_MODE_DEFAULT = 0
    }

    private val activityRef = WeakReference(activity)
    private val lock = Any()

    @Volatile
    var isSupported: Boolean = false
        private set

    @Volatile
    var driverName: String = "none"
        private set

    @Volatile
    var hasSchemeControl: Boolean = false
        private set

    @Volatile
    private var eInkActive: Boolean = false

    @Volatile
    private var detected: Boolean = false

    private var refreshScreenMethod: Method? = null
    private var setWaveformAndSchemeMethod: Method? = null
    private var setDefaultUpdateModeMethod: Method? = null
    private var handler: Handler? = null
    private var pendingRunnable: Runnable? = null

    init {
        detect()
    }

    fun detect() {
        if (detected) return
        synchronized(lock) {
            if (detected) return
            detected = true

            val vendor = "${Build.MANUFACTURER} ${Build.BRAND}".lowercase(Locale.US)
            if (!vendor.contains("onyx") && !vendor.contains("boox")) {
                isSupported = false
                driverName = "none"
                hasSchemeControl = false
                return
            }

            try {
                val viewClass = View::class.java
                val refreshMethod = viewClass.getMethod(
                    "refreshScreen",
                    Int::class.javaPrimitiveType,
                    Int::class.javaPrimitiveType,
                    Int::class.javaPrimitiveType,
                    Int::class.javaPrimitiveType,
                    Int::class.javaPrimitiveType
                )
                val waveformSchemeMethod = try {
                    viewClass.getMethod(
                        "setWaveformAndScheme",
                        Int::class.javaPrimitiveType,
                        Int::class.javaPrimitiveType,
                        Int::class.javaPrimitiveType
                    )
                } catch (_: Throwable) {
                    null
                }
                val defaultUpdateModeMethod = try {
                    viewClass.getMethod(
                        "setDefaultUpdateMode",
                        Int::class.javaPrimitiveType
                    )
                } catch (_: Throwable) {
                    null
                }

                refreshScreenMethod = refreshMethod
                setWaveformAndSchemeMethod = waveformSchemeMethod
                setDefaultUpdateModeMethod = defaultUpdateModeMethod
                hasSchemeControl = waveformSchemeMethod != null
                handler = Handler(Looper.getMainLooper())
                isSupported = true
                driverName = "onyx_qualcomm_epd"
                Log.i(
                    TAG,
                    "Detected Onyx Boox EPD driver: $driverName " +
                        "(model=${Build.MODEL}, sdk=${Build.VERSION.SDK_INT}, " +
                        "scheme=${waveformSchemeMethod != null}, " +
                        "defaultMode=${defaultUpdateModeMethod != null})"
                )
            } catch (t: Throwable) {
                refreshScreenMethod = null
                setWaveformAndSchemeMethod = null
                setDefaultUpdateModeMethod = null
                hasSchemeControl = false
                handler = null
                isSupported = false
                driverName = "none"
                Log.w(TAG, "Onyx Boox EPD probe failed on ${Build.MODEL}", t)
            }
        }
    }

    fun setEInkActive(active: Boolean) {
        val wasActive = eInkActive
        eInkActive = active
        if (!isSupported) return
        if (!active) {
            cancelPending()
            if (wasActive) {
                restoreDefaultScheme()
            }
        }
    }

    fun requestRefresh(mode: String, delayMs: Long? = null): Boolean {
        if (!isSupported) return false
        eInkActive = true
        val mainHandler = handler ?: return false
        val refreshMethod = refreshScreenMethod ?: return false

        val normalizedMode = mode.lowercase(Locale.US)
        val waveformCode: Int
        val defaultDelay: Long
        when (normalizedMode) {
            "full" -> {
                waveformCode = MODE_FULL
                defaultDelay = DEFAULT_DELAY_FULL_MS
            }
            "regal" -> {
                waveformCode = MODE_REGAL
                defaultDelay = DEFAULT_DELAY_REGAL_MS
            }
            "partial" -> {
                waveformCode = MODE_PARTIAL
                defaultDelay = DEFAULT_DELAY_PARTIAL_MS
            }
            "fast" -> {
                waveformCode = MODE_FAST
                defaultDelay = DEFAULT_DELAY_FAST_MS
            }
            else -> return false
        }

        val effectiveDelay = (delayMs ?: defaultDelay).coerceAtLeast(0L)

        synchronized(lock) {
            pendingRunnable?.let { mainHandler.removeCallbacks(it) }
            val task = object : Runnable {
                override fun run() {
                    synchronized(lock) {
                        if (pendingRunnable === this) {
                            pendingRunnable = null
                        }
                    }
                    if (!isSupported || !eInkActive) return
                    val activity = activityRef.get() ?: return
                    if (activity.isFinishing || activity.isDestroyed) return
                    val targetView = activity.window?.decorView ?: return

                    val dm = activity.resources.displayMetrics
                    val w = if (targetView.width > 0) targetView.width else dm.widthPixels
                    val h = if (targetView.height > 0) targetView.height else dm.heightPixels
                    if (w <= 0 || h <= 0) return

                    val topInset = resolveStatusBarTopInset(activity, targetView)
                    val y = topInset.coerceIn(0, (h - 1).coerceAtLeast(0))
                    val refreshH = (h - y).coerceAtLeast(1)

                    invokeWaveformAndScheme(targetView)
                    try {
                        refreshMethod.invoke(targetView, 0, y, w, refreshH, waveformCode)
                        Log.i(TAG, "refresh mode=$normalizedMode waveform=$waveformCode rect=0,$y,${w}x${refreshH}")
                    } catch (t: Throwable) {
                        Log.w(TAG, "refreshScreen failed mode=$normalizedMode", t)
                    }
                }
            }
            pendingRunnable = task
            mainHandler.postDelayed(task, effectiveDelay)
        }
        return true
    }

    fun dispose() {
        eInkActive = false
        synchronized(lock) {
            val mainHandler = handler
            if (mainHandler != null) {
                pendingRunnable?.let { mainHandler.removeCallbacks(it) }
                mainHandler.removeCallbacksAndMessages(null)
            }
            pendingRunnable = null
        }
        activityRef.clear()
    }

    @Suppress("DEPRECATION")
    private fun resolveStatusBarTopInset(activity: Activity, targetView: View): Int {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val insets = targetView.rootWindowInsets
                if (insets?.isVisible(WindowInsets.Type.statusBars()) == true) {
                    insets.getInsets(WindowInsets.Type.statusBars()).top
                } else {
                    0
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val window = activity.window ?: return 0
                val isSystemUiVisible =
                    (targetView.systemUiVisibility and View.SYSTEM_UI_FLAG_FULLSCREEN) == 0
                val isWindowFlagVisible =
                    ((window.attributes?.flags ?: 0) and WindowManager.LayoutParams.FLAG_FULLSCREEN) == 0
                if (isSystemUiVisible && isWindowFlagVisible) {
                    targetView.rootWindowInsets?.systemWindowInsetTop ?: 0
                } else {
                    0
                }
            } else {
                0
            }
        } catch (_: Throwable) {
            0
        }
    }

    private fun cancelPending() {
        synchronized(lock) {
            val mainHandler = handler
            if (mainHandler != null) {
                pendingRunnable?.let { mainHandler.removeCallbacks(it) }
            }
            pendingRunnable = null
        }
    }

    private fun invokeWaveformAndScheme(targetView: View) {
        val method = setWaveformAndSchemeMethod ?: return
        try {
            val receiver = if (Modifier.isStatic(method.modifiers)) null else targetView
            method.invoke(receiver, SCHEME_WAVEFORM_GC16, SCHEME_NORMAL, SCHEME_MODE_DEFAULT)
        } catch (_: Throwable) {
        }
    }

    private fun restoreDefaultScheme() {
        if (!isSupported) return
        val activity = activityRef.get() ?: return
        if (activity.isFinishing || activity.isDestroyed) return
        val targetView = activity.window?.decorView ?: return
        invokeWaveformAndScheme(targetView)
    }
}
