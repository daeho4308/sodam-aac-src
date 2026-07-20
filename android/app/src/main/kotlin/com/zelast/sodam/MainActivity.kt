package com.zelast.sodam

import android.app.ActivityManager
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // 자동 백업이 저장되는 공용 문서 폴더. 앱을 삭제해도 파일이 남는다.
    private val backupRelativePath = "Documents/소담AAC/"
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
        // 자동 백업: MediaStore로 공용 Documents/소담AAC/에 zip을 읽고 쓴다.
        // 권한 없이 동작하고(자기 소유 파일), API 29 미만은 미지원(null 반환).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "aac/backup"
        ).setMethodCallHandler { call, result ->
            val mainHandler = Handler(Looper.getMainLooper())
            when (call.method) {
                "save" -> {
                    val name = call.argument<String>("name")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (name == null || bytes == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        val saved = saveBackup(name, bytes)
                        mainHandler.post { result.success(saved) }
                    }.start()
                }
                "list" -> Thread {
                    val names = listBackups()
                    mainHandler.post { result.success(names) }
                }.start()
                "delete" -> {
                    val name = call.argument<String>("name")
                    if (name == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        val ok = deleteBackup(name)
                        mainHandler.post { result.success(ok) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    // 같은 이름 파일이 있으면 덮어쓰고, 없으면 새로 만든다. 성공 시 파일명.
    private fun saveBackup(name: String, bytes: ByteArray): String? {
        if (Build.VERSION.SDK_INT < 29) return null
        return try {
            val resolver = contentResolver
            val collection =
                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            var uri: Uri? = findBackup(name)
            if (uri == null) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/zip")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, backupRelativePath)
                }
                uri = resolver.insert(collection, values) ?: return null
            }
            resolver.openOutputStream(uri, "wt")?.use { it.write(bytes) }
                ?: return null
            name
        } catch (e: Exception) {
            null
        }
    }

    private fun findBackup(name: String): Uri? {
        if (Build.VERSION.SDK_INT < 29) return null
        val collection =
            MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        contentResolver.query(
            collection,
            arrayOf(MediaStore.MediaColumns._ID),
            "${MediaStore.MediaColumns.RELATIVE_PATH}=? AND " +
                "${MediaStore.MediaColumns.DISPLAY_NAME}=?",
            arrayOf(backupRelativePath, name),
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                return ContentUris.withAppendedId(collection, cursor.getLong(0))
            }
        }
        return null
    }

    private fun listBackups(): List<String> {
        if (Build.VERSION.SDK_INT < 29) return emptyList()
        val names = mutableListOf<String>()
        try {
            val collection =
                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            contentResolver.query(
                collection,
                arrayOf(MediaStore.MediaColumns.DISPLAY_NAME),
                "${MediaStore.MediaColumns.RELATIVE_PATH}=?",
                arrayOf(backupRelativePath),
                null
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    cursor.getString(0)?.let { names.add(it) }
                }
            }
        } catch (e: Exception) {
        }
        return names
    }

    // 자기(현재 설치)가 만든 파일만 지울 수 있다. 재설치 전 파일은 남는다.
    private fun deleteBackup(name: String): Boolean {
        return try {
            val uri = findBackup(name) ?: return false
            contentResolver.delete(uri, null, null) > 0
        } catch (e: Exception) {
            false
        }
    }
}
