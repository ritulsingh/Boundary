package com.ritulsingh.boundary

import android.net.ConnectivityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var installer: UpdateInstaller? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val installer = UpdateInstaller(this).also { this.installer = it }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boundary/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isMetered" -> result.success(
                        getSystemService(ConnectivityManager::class.java).isActiveNetworkMetered
                    )
                    "install" -> installer.install(call.arguments as String, result)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        installer?.onResume()
    }

    override fun onPause() {
        installer?.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        installer?.close()
        installer = null
        super.onDestroy()
    }
}
