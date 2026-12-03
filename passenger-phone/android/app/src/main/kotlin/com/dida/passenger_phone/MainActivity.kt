package com.dida.passenger_phone

import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.dida.passenger_phone/phone_pay"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "setToken" -> {
                    val token = call.argument<String>("token")
                    PhonePayApduService.setToken(token)
                    result.success(null)
                }
                "clearToken" -> {
                    PhonePayApduService.setToken(null)
                    result.success(null)
                }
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
    }
}
