package com.bluetune.bluetune

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.text.TextUtils
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nova/phone_control")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAccessibilityEnabled" -> result.success(isNovaAccessibilityEnabled())
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)); result.success(true)
                    }
                    "getScreenSummary" -> {
                        val service = NovaAccessibilityService.instance
                        if (service == null) result.error("ACCESSIBILITY_DISABLED", "Enable NOVA screen awareness in Android Accessibility settings first.", null)
                        else result.success(service.screenSummary())
                    }
                    "openSystemFeature" -> {
                        val feature = call.argument<String>("feature")
                        val intent = when (feature) {
                            "settings" -> Intent(Settings.ACTION_SETTINGS)
                            "wifi" -> Intent(Settings.ACTION_WIFI_SETTINGS)
                            "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                            "camera" -> Intent("android.media.action.IMAGE_CAPTURE")
                            "browser" -> Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com"))
                            "messages" -> Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_APP_MESSAGING)
                            "phone" -> Intent(Intent.ACTION_DIAL)
                            else -> null
                        }
                        if (intent == null) result.error("UNKNOWN_FEATURE", "That phone feature is not supported.", null)
                        else try { startActivity(intent); result.success(true) }
                        catch (_: Exception) { result.error("NOT_AVAILABLE", "No app is available for that action.", null) }
                    }
                    "openApp" -> {
                        val packageName = call.argument<String>("packageName")
                        if (packageName.isNullOrBlank() || !packageName.matches(Regex("[A-Za-z0-9_.]+"))) result.error("INVALID_PACKAGE", "Invalid app identifier.", null)
                        else {
                            val launch = packageManager.getLaunchIntentForPackage(packageName)
                            if (launch == null) result.error("APP_NOT_FOUND", "That app is not installed or cannot be launched.", null)
                            else { startActivity(launch); result.success(true) }
                        }
                    }
                    "getBatteryLevel" -> {
                        val manager = getSystemService(BATTERY_SERVICE) as BatteryManager
                        result.success(manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY))
                    }
                    else -> result.notImplemented()
                }
            }
    }
    private fun isNovaAccessibilityEnabled(): Boolean {
        val expected = ComponentName(this, NovaAccessibilityService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabled)
        while (splitter.hasNext()) if (splitter.next().equals(expected, ignoreCase = true)) return true
        return false
    }
}
