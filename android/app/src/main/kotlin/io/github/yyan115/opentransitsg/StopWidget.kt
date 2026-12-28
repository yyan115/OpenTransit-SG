package io.github.yyan115.opentransitsg

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONException
import org.json.JSONObject

/** The next buses of one stop on the home screen. */
class StopWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetManager.updateAppWidget(appWidgetIds, render(context))
    }

    companion object {
        private const val STORE = "widget"
        private const val KEY = "content"

        fun update(context: Context, content: String) {
            context
                .getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY, content)
                .apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, StopWidget::class.java))
            manager.updateAppWidget(ids, render(context))
        }

        private fun saved(context: Context): JSONObject? {
            val text =
                context.getSharedPreferences(STORE, Context.MODE_PRIVATE).getString(KEY, null)
            return try {
                text?.let { JSONObject(it) }
            } catch (error: JSONException) {
                android.util.Log.w(STORE, "unreadable widget content", error)
                null
            }
        }

        private fun render(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.stop_widget)
            val content = saved(context) ?: return views
            val stop = content.optString("stop")
            views.setTextViewText(R.id.widget_title, content.optString("title"))
            views.setTextViewText(R.id.widget_lines, content.optString("lines"))
            views.setTextViewText(R.id.widget_updated, content.optString("updated"))
            views.setOnClickPendingIntent(R.id.widget_root, open(context, stop))
            views.setOnClickPendingIntent(R.id.widget_refresh, refresh(context, stop))
            return views
        }

        private fun open(context: Context, stop: String): PendingIntent =
            PendingIntent.getActivity(
                context,
                stop.hashCode(),
                Intent(context, MainActivity::class.java).putExtra(MainActivity.EXTRA_STOP, stop),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

        private fun refresh(context: Context, stop: String): PendingIntent {
            val request = JSONObject().put("type", "widget").put("stop", stop).toString()
            return PendingIntent.getForegroundService(
                context,
                stop.hashCode(),
                AlertService.intent(context, request),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
