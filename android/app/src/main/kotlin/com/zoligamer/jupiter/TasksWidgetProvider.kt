package com.zoligamer.jupiter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class TasksWidgetProvider : HomeWidgetProvider() {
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
                val views = RemoteViews(context.packageName, R.layout.widget_tasks).apply {
                    setTextViewText(R.id.widget_tasks_count_badge, evaluated.tasksCountBadge)
                    setTextViewText(R.id.widget_tasks_title, evaluated.tasksTitle)
                    setTextViewText(R.id.widget_tasks_deadline, evaluated.tasksDeadline)

                    val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("jupiter://open?tab=tasks")
                    )
                    setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                }
                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }
}
