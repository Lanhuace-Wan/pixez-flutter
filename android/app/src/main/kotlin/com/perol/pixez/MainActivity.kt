package com.perol.pixez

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
                            "manufacturer" to Build.MANUFACTURER,
                            "model" to Build.MODEL
                        )
                    )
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

    override fun onDestroy() {
        epdController?.dispose()
        epdController = null
        super.onDestroy()
    }
}
