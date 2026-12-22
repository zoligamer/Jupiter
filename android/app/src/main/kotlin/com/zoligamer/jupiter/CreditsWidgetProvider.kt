package com.zoligamer.jupiter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class CreditsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds, widgetData)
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
                val views = RemoteViews(context.packageName, R.layout.widget_credits).apply {
                    setTextViewText(R.id.widget_credits_main, evaluated.creditsMain)
                    setTextViewText(R.id.widget_credits_percent, evaluated.creditsPercent)
                    setTextViewText(R.id.widget_credits_semester, evaluated.creditsSemester)
                    setTextViewText(R.id.widget_credits_average, evaluated.creditsAverage)
                    setTextViewText(R.id.widget_credits_scholarship, evaluated.creditsScholarship)

                    val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("jupiter://open?tab=markbook")
                    )
                    setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                }
                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }
}
