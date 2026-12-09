package com.perol.pixez

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val EINK_EPD_CHANNEL = "com.perol.pixez/eink_epd"
    }

    private var epdController: EinkEpdController? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splashScreenView -> splashScreenView.remove() }
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        epdController?.dispose()
        val controller = EinkEpdController(this)
        epdController = controller

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EINK_EPD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCapabilities" -> {
                    result.success(
                        mapOf(
                            "supported" to controller.isSupported,
                            "driver" to controller.driverName,
                            "hasSchemeControl" to controller.hasSchemeControl,
                            "manufacturer" to Build.MANUFACTURER,
                            "model" to Build.MODEL
                        )
                    )
                }
                "getBatteryInfo" -> {
                    result.success(getBatteryInfo())
                }
                "setEInkActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    controller.setEInkActive(active)
                    result.success(null)
                }
                "refresh" -> {
                    val mode = call.argument<String>("mode")
                    val delayMs = call.argument<Number>("delayMs")?.toLong()
                    if (mode == null) {
                        result.success(false)
                    } else {
                        result.success(controller.requestRefresh(mode, delayMs))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getBatteryInfo(): Map<String, Any>? {
        return try {
            val batteryIntent = registerReceiver(
                null,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            )
            if (batteryIntent != null) {
                val level = batteryIntent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                val scale = batteryIntent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
                val status = batteryIntent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
                val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                    status == BatteryManager.BATTERY_STATUS_FULL
                if (level >= 0 && scale > 0) {
                    val pct = (level * 100 / scale).coerceIn(0, 100)
                    return mapOf(
                        "level" to pct,
                        "charging" to isCharging
                    )
                }
            }

            val batteryManager = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            val capacity = batteryManager?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                ?: Int.MIN_VALUE
            if (capacity in 0..100) {
                val isCharging = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    batteryManager?.isCharging == true
                } else {
                    false
                }
                mapOf(
                    "level" to capacity,
                    "charging" to isCharging
                )
            } else {
                null
            }
        } catch (_: Throwable) {
            null
        }
    }

    override fun onDestroy() {
        epdController?.dispose()
        epdController = null
        super.onDestroy()
    }
}
