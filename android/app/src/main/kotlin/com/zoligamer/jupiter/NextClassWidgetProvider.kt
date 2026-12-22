package com.zoligamer.jupiter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class NextClassWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds, widgetData)
        WidgetRefreshScheduler.scheduleNextTransitions(context, widgetData)
    }

    companion object {
        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray,
            widgetData: SharedPreferences
        ) {
            val evaluated = WidgetLocalEvaluator.evaluate(context, widgetData)
            appWidgetIds.forEach { widgetId ->
                val views = RemoteViews(context.packageName, R.layout.widget_next_class).apply {
                    setTextViewText(R.id.widget_class_title, evaluated.classTitle)
                    setTextViewText(
                        R.id.widget_class_room,
                        if (evaluated.classRoom.isNotEmpty()) evaluated.classRoom else "Szabad"
                    )
                    setTextViewText(R.id.widget_class_time, evaluated.classTime)
                    WidgetLocalEvaluator.applyCountdownView(
                        this,
                        R.id.widget_class_countdown,
                        R.id.widget_class_chronometer,
                        evaluated
                    )

                    val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("jupiter://open?tab=timetable")
                    )
                    setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                }
                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }
}
