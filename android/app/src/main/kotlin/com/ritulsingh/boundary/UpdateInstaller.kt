package com.ritulsingh.boundary

import android.app.Activity
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.pm.PackageInstaller.SessionParams
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/**
 * Installs a downloaded version of this app over itself. Android checks that
 * it is signed with the same key, and closes the app when it is done.
 *
 * Answers "cancelled" or "failed". After a success there is nobody left to
 * answer to.
 */
class UpdateInstaller(private val activity: Activity) {
    private var inFront = false
    private val packages = activity.packageManager.packageInstaller
    private val action = "${activity.packageName}.INSTALL_STATUS"
    private var pending: MethodChannel.Result? = null
    private var current = -1

    /** Waits for the user to come back from the permission screen. */
    private var waiting: String? = null

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = onStatus(intent)
    }

    init {
        val filter = IntentFilter(action)
        if (Build.VERSION.SDK_INT >= 33) {
            activity.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            activity.registerReceiver(receiver, filter)
        }
    }

    fun install(path: String, result: MethodChannel.Result) {
        answer("cancelled")
        current = -1
        pending = result
        if (isAllowed()) {
            start(path)
            return
        }
        try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}"),
                )
            )
            waiting = path
        } catch (e: ActivityNotFoundException) {
            start(path) // Android then explains it in its own window.
        }
    }

    fun onResume() {
        inFront = true
        val path = waiting ?: return
        waiting = null
        if (isAllowed()) start(path) else answer("cancelled")
    }

    fun onPause() {
        inFront = false
    }

    private fun isAllowed() =
        Build.VERSION.SDK_INT < 26 || activity.packageManager.canRequestPackageInstalls()

    private fun start(path: String) {
        thread {
            try {
                // Left over from an attempt that was never finished.
                for (old in packages.mySessions) {
                    runCatching { packages.abandonSession(old.sessionId) }
                }
                val file = File(path)
                val params = SessionParams(SessionParams.MODE_FULL_INSTALL)
                params.setAppPackageName(activity.packageName)
                params.setSize(file.length())
                if (Build.VERSION.SDK_INT >= 31) {
                    params.setRequireUserAction(SessionParams.USER_ACTION_NOT_REQUIRED)
                }
                val id = packages.createSession(params)
                packages.openSession(id).use { session ->
                    session.openWrite("app", 0, file.length()).use { out ->
                        file.inputStream().use { it.copyTo(out) }
                        session.fsync(out)
                    }
                    activity.runOnUiThread { current = id }
                    session.commit(statusIntent(id))
                }
            } catch (e: Exception) {
                activity.runOnUiThread { answer("failed") }
            }
        }
    }

    fun close() {
        activity.unregisterReceiver(receiver)
        pending = null
    }

    private fun statusIntent(id: Int): android.content.IntentSender {
        val intent = Intent(action).setPackage(activity.packageName)
        // Android fills in the status, so the intent has to be mutable.
        val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or mutable
        return PendingIntent.getBroadcast(activity, id, intent, flags).intentSender
    }

    private fun onStatus(intent: Intent) {
        val id = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)
        if (id != current) return
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val ask = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                if (inFront && ask != null) {
                    activity.startActivity(ask)
                } else {
                    runCatching { packages.abandonSession(id) }
                    answer("cancelled")
                }
            }
            PackageInstaller.STATUS_SUCCESS -> {}
            PackageInstaller.STATUS_FAILURE_ABORTED -> answer("cancelled")
            else -> answer("failed")
        }
    }

    private fun answer(value: String) {
        pending?.success(value)
        pending = null
    }
}
