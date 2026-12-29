package ai.zcode.zcode_remote

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

/// Home screen widget showing the latest task summary synced from Flutter.
class ZcodeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = context.getSharedPreferences("zcode_widget_state", Context.MODE_PRIVATE)
        val summary = prefs.getString("summary", "No active tasks") ?: "No active tasks"
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_tasks)
            views.setTextViewText(R.id.widget_summary, summary)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        const val ACTION_UPDATE = "ai.zcode.zcode_remote.WIDGET_UPDATE"
    }
}
