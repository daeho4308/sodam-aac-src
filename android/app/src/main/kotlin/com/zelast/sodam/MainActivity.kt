package com.zelast.sodam

import android.app.ActivityManager
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 화면 고정(앱 고정): 아이가 홈/뒤로 버튼으로 앱을 벗어나지 못하게 한다.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "aac/pinning"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    try {
                        startLockTask()
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "stop" -> {
                    try {
                        stopLockTask()
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "isPinned" -> {
                    val am =
                        getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                    result.success(
                        am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
                    )
                }
                else -> result.notImplemented()
            }
        }
    }
}
