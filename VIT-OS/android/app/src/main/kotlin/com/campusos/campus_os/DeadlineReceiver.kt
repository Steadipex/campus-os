package com.campusos.campus_os

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class DeadlineReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            scheduleSaved(context)
            return
        }
        val id = intent.getIntExtra("id", -1)
        val saved = preferences(context)
        val scheduledAt = saved.getLong(id.toString(), 0)
        if (scheduledAt == 0L || scheduledAt != intent.getLongExtra("at", -1)) return
        saved.edit().remove(id.toString()).apply()

        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val openApp = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Task deadlines", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        manager.notify(id, builder
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("CampusOS task deadline")
            .setContentText("A saved task is due. Open CampusOS to review it.")
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(openApp)
            .setAutoCancel(true)
            .build())
    }

    companion object {
        private const val CHANNEL = "task_deadlines"

        private fun preferences(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)

        private fun alarm(context: Context, id: Int, at: Long): PendingIntent =
            PendingIntent.getBroadcast(
                context, id, Intent(context, DeadlineReceiver::class.java)
                    .putExtra("id", id).putExtra("at", at),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        fun replace(context: Context, entries: List<*>) {
            val prefs = preferences(context)
            val manager = context.getSystemService(AlarmManager::class.java)
            val notifications = context.getSystemService(NotificationManager::class.java)
            val replacement = entries.mapNotNull { value ->
                val entry = value as? Map<*, *> ?: return@mapNotNull null
                val id = (entry["id"] as? Number)?.toInt() ?: return@mapNotNull null
                val at = (entry["at"] as? Number)?.toLong() ?: return@mapNotNull null
                id to at
            }.toMap()
            for ((key, value) in prefs.all) {
                val id = key.toInt()
                if (replacement[id] == value) continue
                val pending = alarm(context, id, 0)
                manager.cancel(pending)
                pending.cancel()
            }
            if (replacement.isEmpty()) notifications.cancelAll()
            val edit = prefs.edit().clear()
            for ((id, at) in replacement) edit.putLong(id.toString(), at)
            edit.apply()
            scheduleSaved(context)
        }

        private fun scheduleSaved(context: Context) {
            val manager = context.getSystemService(AlarmManager::class.java)
            for ((key, value) in preferences(context).all) {
                val at = value as Long
                if (at <= System.currentTimeMillis()) continue
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context, key.toInt(), at))
            }
        }
    }
}
