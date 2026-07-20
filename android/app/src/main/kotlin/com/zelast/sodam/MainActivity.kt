package com.zelast.sodam

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 진동 피드백: 시스템 "터치 시 진동" 설정과 무관하게 항상 동작하도록
        // Vibrator를 직접 호출한다.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "aac/haptic"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "vibrate" -> {
                    try {
                        val duration = (call.argument<Int>("ms") ?: 20).toLong()
                        val vibrator = if (Build.VERSION.SDK_INT >= 31) {
                            val manager = getSystemService(
                                Context.VIBRATOR_MANAGER_SERVICE
                            ) as VibratorManager
                            manager.defaultVibrator
                        } else {
                            @Suppress("DEPRECATION")
                            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                        }
                        vibrator.vibrate(
                            VibrationEffect.createOneShot(
                                duration,
                                VibrationEffect.DEFAULT_AMPLITUDE
                            )
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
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
