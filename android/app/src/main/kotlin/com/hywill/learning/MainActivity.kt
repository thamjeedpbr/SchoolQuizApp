package com.hywill.learning

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // No screenshots and no screen recording: the system shows a black
        // window instead (and a blank card in the recent-apps switcher).
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Which WhatsApp apps are on the phone, and opening a chosen one -
        // `lib/services/whatsapp_apps.dart`. Only the two packages named in
        // AndroidManifest's <queries> can be seen; nothing else is asked about.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hywill/whatsapp").setMethodCallHandler { call, result ->
            when (call.method) {
                "installed" -> result.success(WHATSAPP_PACKAGES.filter { isInstalled(it) })
                "open" -> {
                    val pkg = call.argument<String>("package")
                    val url = call.argument<String>("url")
                    if (pkg == null || url == null || pkg !in WHATSAPP_PACKAGES) {
                        result.success(false)
                    } else {
                        result.success(open(pkg, url))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isInstalled(pkg: String): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(pkg, 0)
        }
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    private fun open(pkg: String, url: String): Boolean = try {
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).setPackage(pkg).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }

    companion object {
        /** WhatsApp, then WhatsApp Business. */
        private val WHATSAPP_PACKAGES = listOf("com.whatsapp", "com.whatsapp.w4b")
    }
}
