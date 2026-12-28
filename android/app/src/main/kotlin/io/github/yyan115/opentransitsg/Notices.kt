package io.github.yyan115.opentransitsg

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

/** The notifications of the app. */
class Notices(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)

    init {
        channel(WATCHING, R.string.channel_watching, NotificationManager.IMPORTANCE_LOW)
        channel(ALERTS, R.string.channel_alerts, NotificationManager.IMPORTANCE_HIGH)
    }

    private fun channel(id: String, name: Int, importance: Int) {
        manager.createNotificationChannel(
            NotificationChannel(id, context.getString(name), importance),
        )
    }

    fun askPermission(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (context.checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(permission), REQUEST)
        }
    }

    private fun open(): PendingIntent =
        PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )

    /** Shown while an alert runs, with a countdown to the bus when known. */
    fun watching(title: String, text: String, until: Long?): Notification {
        val stop =
            PendingIntent.getService(
                context,
                1,
                Intent(context, AlertService::class.java).setAction(AlertService.ACTION_STOP),
                PendingIntent.FLAG_IMMUTABLE,
            )
        val builder =
            Notification.Builder(context, WATCHING)
                .setSmallIcon(R.drawable.ic_bus)
                .setContentTitle(title)
                .setContentText(text)
                .setContentIntent(open())
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .addAction(
                    Notification.Action.Builder(null, context.getString(R.string.stop), stop)
                        .build(),
                )
        if (until != null) {
            builder.setWhen(until).setUsesChronometer(true).setChronometerCountDown(true)
        }
        return builder.build()
    }

    fun update(notification: Notification) {
        manager.notify(WATCHING_ID, notification)
    }

    fun alert(title: String, text: String) {
        val notification =
            Notification.Builder(context, ALERTS)
                .setSmallIcon(R.drawable.ic_bus)
                .setContentTitle(title)
                .setContentText(text)
                .setContentIntent(open())
                .setAutoCancel(true)
                .build()
        manager.notify(ALERT_ID, notification)
    }

    companion object {
        const val WATCHING = "watching"
        const val ALERTS = "alerts"
        const val WATCHING_ID = 1
        private const val ALERT_ID = 2
        private const val REQUEST = 4102
    }
}
