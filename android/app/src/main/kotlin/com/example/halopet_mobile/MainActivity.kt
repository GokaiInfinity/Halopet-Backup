package com.example.halopet_mobile

import android.content.Context
import android.os.Build
import android.view.Surface
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.halopet_mobile/camera_utils"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getDisplayInfo") {
                val rotationConst = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    display?.rotation ?: Surface.ROTATION_0
                } else {
                    @Suppress("DEPRECATION")
                    (getSystemService(Context.WINDOW_SERVICE) as WindowManager)
                        .defaultDisplay
                        .rotation
                }
                val displayRotationDegrees = when (rotationConst) {
                    Surface.ROTATION_90 -> 90
                    Surface.ROTATION_180 -> 180
                    Surface.ROTATION_270 -> 270
                    else -> 0
                }
                result.success(
                    mapOf(
                        "displayRotation" to displayRotationDegrees,
                        "sdkInt" to Build.VERSION.SDK_INT
                    )
                )
            } else {
                result.notImplemented()
            }
        }
    }
}
