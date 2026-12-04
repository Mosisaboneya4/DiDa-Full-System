package com.dida.driver_phone

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val nfcChannelName = "com.dida.driver_phone/nfc"
    private val feedbackChannelName = "com.dida.driver_phone/feedback"
    private val keepAliveChannelName = "com.dida.driver_phone/keepalive"

    private var soundPool: SoundPool? = null
    private var successSoundId = 0
    private var failureSoundId = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (soundPool == null) setupSoundPool()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nfcChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "openNfcSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_NFC_SETTINGS))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("settings_error", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, feedbackChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "playSuccess" -> {
                    playSound(successSoundId)
                    result.success(null)
                }
                "playFailure" -> {
                    playSound(failureSoundId)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, keepAliveChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    try {
                        startKeepAliveService()
                        requestNotificationPermissionIfNeeded()
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("keepalive_error", error.message, null)
                    }
                }
                "stop" -> {
                    try {
                        stopService(Intent(this, DriverKeepAliveService::class.java))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("keepalive_error", error.message, null)
                    }
                }
                "setScreenAwake" -> {
                    val awake = call.argument<Boolean>("awake") ?: false
                    runOnUiThread {
                        if (awake) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun setupSoundPool() {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val pool = SoundPool.Builder()
            .setMaxStreams(2)
            .setAudioAttributes(attributes)
            .build()

        successSoundId = pool.load(this, R.raw.payment_success, 1)
        failureSoundId = pool.load(this, R.raw.payment_failure, 1)
        soundPool = pool
    }

    private fun playSound(soundId: Int) {
        if (soundId == 0) return
        soundPool?.play(soundId, 1f, 1f, 1, 0, 1f)
    }

    private fun startKeepAliveService() {
        val intent = Intent(this, DriverKeepAliveService::class.java).apply {
            putExtra(
                DriverKeepAliveService.EXTRA_SHARE_LOCATION,
                hasLocationPermission()
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun hasLocationPermission(): Boolean {
        return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4101)
        }
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        super.onDestroy()
    }
}
