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
import android.view.WindowManager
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
        // 고정 중에는 화면이 자동으로 꺼지지 않게 한다(전원 버튼으로는 끌 수 있음).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "aac/pinning"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    try {
                        startLockTask()
                        setKeepScreenOn(true)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "stop" -> {
                    try {
                        stopLockTask()
                        setKeepScreenOn(false)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "isPinned" -> result.success(isPinned())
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
                // 파일 경로에서 스트림 복사로 저장 — 큰 백업도 메모리에
                // 올리지 않는다.
                "saveFromPath" -> {
                    val name = call.argument<String>("name")
                    val path = call.argument<String>("path")
                    if (name == null || path == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        val saved = saveBackupFromFile(name, java.io.File(path))
                        mainHandler.post { result.success(saved) }
                    }.start()
                }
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

    // 고정 시작 시 시스템 확인 대화상자에서 거부했거나 액티비티가 재생성된
    // 경우에도 실제 고정 상태와 플래그가 어긋나지 않게 복귀 시마다 맞춘다.
    override fun onResume() {
        super.onResume()
        setKeepScreenOn(isPinned())
    }

    private fun isPinned(): Boolean {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
    }

    private fun setKeepScreenOn(keep: Boolean) {
        if (keep) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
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

    // 같은 이름 파일이 있으면 덮어쓰고, 없으면 새로 만든다. 성공 시 파일명.
    // 원본을 통째로 읽지 않고 8KB 버퍼로 스트림 복사한다.
    private fun saveBackupFromFile(name: String, src: java.io.File): String? {
        if (Build.VERSION.SDK_INT < 29) return null
        if (!src.exists()) return null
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
            resolver.openOutputStream(uri, "wt")?.use { out ->
                src.inputStream().use { input -> input.copyTo(out) }
            } ?: return null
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
