package com.eventailer.planivro

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class ReminderChannel(private val activity: MainActivity) {
    private val reminders = TaskReminders(activity)
    private var pending: MethodChannel.Result? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "replace" -> result.success(reminders.replace(
                    call.argument<String>("accountId"),
                    call.argument<List<Number>>("times").orEmpty().map { it.toLong() },
                ))
                "permission" -> permission(result)
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("reminders_unavailable", "Не удалось изменить напоминания", null)
        }
    }

    private fun permission(result: MethodChannel.Result) {
        when {
            pending != null -> result.success(null)
            reminders.needsNotificationPermission() &&
                !activity.getPreferences(0).getBoolean("notifications_requested", false) -> {
                activity.getPreferences(0).edit().putBoolean("notifications_requested", true).apply()
                pending = result
                try {
                    activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
                } catch (error: RuntimeException) {
                    pending = null
                    throw error
                }
            }
            !reminders.canNotify() -> {
                activity.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName))
                result.success(null)
            }
            !reminders.canUseExactAlarms() -> {
                activity.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                    .setData(Uri.parse("package:${activity.packageName}")))
                result.success(null)
            }
            else -> {
                activity.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName))
                result.success(null)
            }
        }
    }

    fun permissionResult(requestCode: Int) {
        if (requestCode != REQUEST) return
        val result = pending
        pending = null
        result?.success(null)
    }

    fun close() {
        pending?.success(null)
        pending = null
    }

    companion object {
        private const val REQUEST = 701
    }
}
