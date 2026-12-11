package com.bijbelstudie.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/**
 * "Tekst van de dag" on the home screen.
 *
 * The app draws the card itself (lib/features/widget, VerseWidgetCard: the
 * daily photo, the dark layers, the reference and the verse in Lora) and saves
 * two finished pictures - `verse_small` and `verse_medium`. This provider only
 * shows the one that fits the widget's current size and opens today's chapter
 * on tap. Before the app has synced once, a plain placeholder is shown.
 */
class VerseWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context, appWidgetManager, id, widgetData))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val data = es.antonborri.home_widget.HomeWidgetPlugin.getData(context)
        appWidgetManager.updateAppWidget(appWidgetId, build(context, appWidgetManager, appWidgetId, data))
    }

    private fun build(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        data: SharedPreferences,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.verse_widget)
        // Wider than tall: the medium picture; roughly square: the small one.
        val options = manager.getAppWidgetOptions(id)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val key = if (width > height * 1.4) "verse_medium" else "verse_small"

        val path = data.getString(key, null)
        val bitmap = path?.let { if (File(it).exists()) BitmapFactory.decodeFile(it) else null }
        if (bitmap != null) {
            views.setImageViewBitmap(R.id.verse_image, bitmap)
            views.setViewVisibility(R.id.verse_image, View.VISIBLE)
            views.setViewVisibility(R.id.verse_placeholder, View.GONE)
        } else {
            views.setViewVisibility(R.id.verse_image, View.GONE)
            views.setViewVisibility(R.id.verse_placeholder, View.VISIBLE)
        }

        val link = data.getString("verse_link", null)?.let { Uri.parse(it) }
        views.setOnClickPendingIntent(
            R.id.verse_root,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, link),
        )
        return views
    }
}
