package com.eventailer.planivro

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log

internal class TaskReminders(private val context: Context) {
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val state = context.getSharedPreferences("task_reminders", Context.MODE_PRIVATE)

    private fun alarmIntent() = PendingIntent.getBroadcast(
        context, 0, Intent(context, TaskReminderReceiver::class.java).setAction(RING),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun replace(account: String?, times: List<Long>): String {
        val sameAccount = account != null && state.getString("account", null) == account
        val previous = if (sameAccount) times().toSet() else emptySet()
        if (!sameAccount) {
            notifications.cancel(NOTIFICATION_ID)
        }
        val now = System.currentTimeMillis()
        save(account, if (account == null) emptyList() else times.filter { it > now || it in previous })
        return schedule()
    }

    private fun save(account: String?, times: List<Long>) {
        check(state.edit()
            .putString("account", account)
            .putString("times", times.distinct().sorted().joinToString(","))
            .commit())
    }

    private fun times() = state.getString("times", "").orEmpty()
        .split(',').mapNotNull(String::toLongOrNull)

    fun canNotify(): Boolean {
        if (Build.VERSION.SDK_INT >= 26) {
            notifications.createNotificationChannel(NotificationChannel(
                CHANNEL, "Напоминания о задачах", NotificationManager.IMPORTANCE_DEFAULT,
            ))
            if (notifications.getNotificationChannel(CHANNEL).importance ==
                NotificationManager.IMPORTANCE_NONE) return false
        }
        return notifications.areNotificationsEnabled()
    }

    fun needsNotificationPermission() = Build.VERSION.SDK_INT >= 33 &&
        context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
        PackageManager.PERMISSION_GRANTED

    fun canUseExactAlarms() = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

    private fun schedule(): String {
        val wake = alarmIntent()
        val next = times().firstOrNull()
        if (next == null || !canNotify()) {
            alarms.cancel(wake)
            return if (next == null) "ready" else "notificationsDenied"
        }
        if (canUseExactAlarms()) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,
                    maxOf(next, System.currentTimeMillis() + 100), wake)
                return "ready"
            } catch (_: SecurityException) {
                // Android may revoke exact-alarm access between the check and the call.
            }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,
            maxOf(next, System.currentTimeMillis() + 100), wake)
        return "exactTimingUnavailable"
    }

    fun restore() {
        // Restore future reminders only. A reboot or upgrade is not a request
        // to display every reminder missed while the device was unavailable.
        val future = times().filter { it > System.currentTimeMillis() }
        save(state.getString("account", null), future)
        schedule()
    }

    fun reschedule() {
        schedule()
    }

    fun deliver() {
        val all = times()
        val now = System.currentTimeMillis()
        if (all.isNotEmpty() && all.first() <= now) {
            val future = all.filter { it > now }
            save(state.getString("account", null), future)
            if (canNotify()) {
                try {
                    show()
                } catch (_: SecurityException) {
                    // Notification permission can be revoked while the alarm runs.
                }
            }
        }
        schedule()
    }

    @Suppress("DEPRECATION")
    private fun show() {
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, CHANNEL)
        } else {
            Notification.Builder(context)
        }
        notifications.notify(NOTIFICATION_ID, builder
            .setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle("Planivro")
            .setContentText("Есть напоминания о задачах")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }

    companion object {
        const val RING = "com.eventailer.planivro.TASK_REMINDER"
        private const val CHANNEL = "task_reminders"
        private const val NOTIFICATION_ID = 701
    }
}

class TaskReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminders = TaskReminders(context)
        try {
            when (intent.action) {
                TaskReminders.RING -> reminders.deliver()
                Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED -> reminders.restore()
                AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> reminders.reschedule()
            }
        } catch (error: RuntimeException) {
            Log.w("PlanivroReminders", "Could not complete reminder operation: ${error.javaClass.simpleName}")
        }
    }
}
