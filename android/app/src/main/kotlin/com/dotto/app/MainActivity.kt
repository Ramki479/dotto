package com.dotto.app

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "dotto/rotation"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getRotation" -> {
                    try {
                        @Suppress("DEPRECATION")
                        val rotation = windowManager.defaultDisplay.rotation
                        result.success(rotation)
                    } catch (e: Exception) {
                        result.success(1)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
