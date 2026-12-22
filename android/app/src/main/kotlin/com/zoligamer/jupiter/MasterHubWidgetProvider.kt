package com.zoligamer.jupiter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class MasterHubWidgetProvider : HomeWidgetProvider() {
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
            val unreadCount = WidgetLocalEvaluator.readNumberInt(widgetData, "messages_count", 0)
            val taskCount = evaluated.tasksCount

            val primaryHeadline = when {
                evaluated.isLoggedOut -> "Jelentkezz be!"
                evaluated.classRoom.isNotEmpty() -> evaluated.classRoom
                else -> evaluated.classTitle
            }

            appWidgetIds.forEach { widgetId ->
                val views = RemoteViews(context.packageName, R.layout.widget_master_hub).apply {
                    setTextViewText(R.id.hub_class_room, primaryHeadline)
                    setTextViewText(R.id.hub_class_time, "⏱️ ${evaluated.classTime}")
                    WidgetLocalEvaluator.applyCountdownView(
                        this,
                        R.id.hub_class_badge,
                        R.id.hub_class_chronometer,
                        evaluated
                    )

                    val messagesDisplay = if (unreadCount > 0) "✉️ ● $unreadCount" else "✉️ ✓"
                    setTextViewText(R.id.hub_messages_text, messagesDisplay)

                    setTextViewText(R.id.hub_credits_text, evaluated.creditsHubDisplay)

                    val tasksDisplay = if (taskCount > 0) "📋 ● $taskCount" else "📋 ✓"
                    setTextViewText(R.id.hub_tasks_text, tasksDisplay)

                    setOnClickPendingIntent(
                        R.id.hub_class_section,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("jupiter://open?tab=timetable"))
                    )
                    setOnClickPendingIntent(
                        R.id.hub_messages_box,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("jupiter://open?tab=messages"))
                    )
                    setOnClickPendingIntent(
                        R.id.hub_credits_box,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("jupiter://open?tab=markbook"))
                    )
                    setOnClickPendingIntent(
                        R.id.hub_tasks_box,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("jupiter://open?tab=tasks"))
                    )
                    setOnClickPendingIntent(
                        R.id.widget_root,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("jupiter://open?tab=timetable"))
                    )
                }

                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }
}
