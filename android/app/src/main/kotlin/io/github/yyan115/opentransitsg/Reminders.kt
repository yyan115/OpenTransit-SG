package io.github.yyan115.opentransitsg

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** A one time reminder, such as before the last bus. */
object Reminders {
    private const val WINDOW_MILLIS = 120_000L
    private const val REQUEST = 4103

    fun schedule(context: Context, arguments: Map<*, *>) {
        val at = (arguments["at"] as? Number)?.toLong() ?: return
        val intent =
            Intent(context, ReminderReceiver::class.java)
                .putExtra("title", arguments["title"] as? String)
                .putExtra("text", arguments["text"] as? String)
        val pending =
            PendingIntent.getBroadcast(
                context,
                REQUEST,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        context
            .getSystemService(AlarmManager::class.java)
            .setWindow(AlarmManager.RTC_WAKEUP, at, WINDOW_MILLIS, pending)
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra("title") ?: return
        Notices(context).alert(title, intent.getStringExtra("text").orEmpty())
    }
}
