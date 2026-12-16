package __PACKAGE__

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/** Home-screen widget: shows what the app last saved (see lib/widget_sync.dart). */
class GetScoreWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        // Where the Flutter shared_preferences package saves (keys start "flutter.").
        val saved = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.getscore_widget)
            views.setTextViewText(R.id.hw_title, saved.getString("flutter.hw_title", "9etScore"))

            val lines = intArrayOf(R.id.hw_line1, R.id.hw_line2, R.id.hw_line3)
            var any = false
            for ((i, viewId) in lines.withIndex()) {
                val text = saved.getString("flutter.hw_line" + (i + 1), "") ?: ""
                views.setTextViewText(viewId, text)
                views.setViewVisibility(viewId, if (text.isEmpty()) View.GONE else View.VISIBLE)
                if (text.isNotEmpty()) any = true
            }
            val empty = saved.getString("flutter.hw_empty", "") ?: ""
            val message = if (any) "" else (if (empty.isEmpty()) "Open 9etScore to load scores." else empty)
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
