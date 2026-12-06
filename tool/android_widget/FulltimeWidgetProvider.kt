package __PACKAGE__

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Home-screen widget: shows what the app last saved (see lib/widget_sync.dart). */
class FulltimeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.fulltime_widget)
            views.setTextViewText(R.id.hw_title, widgetData.getString("hw_title", "Fulltime"))

            val lines = intArrayOf(R.id.hw_line1, R.id.hw_line2, R.id.hw_line3)
            var any = false
            for ((i, viewId) in lines.withIndex()) {
                val text = widgetData.getString("hw_line" + (i + 1), "") ?: ""
                views.setTextViewText(viewId, text)
                views.setViewVisibility(viewId, if (text.isEmpty()) View.GONE else View.VISIBLE)
                if (text.isNotEmpty()) any = true
            }
            val empty = widgetData.getString("hw_empty", "") ?: ""
            val message = if (any) "" else (if (empty.isEmpty()) "Open Fulltime to load scores." else empty)
            views.setTextViewText(R.id.hw_empty, message)
            views.setViewVisibility(R.id.hw_empty, if (message.isEmpty()) View.GONE else View.VISIBLE)

            // Tap anywhere on the widget to open the app.
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                val pending = PendingIntent.getActivity(
                    context, 0, launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.hw_root, pending)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
