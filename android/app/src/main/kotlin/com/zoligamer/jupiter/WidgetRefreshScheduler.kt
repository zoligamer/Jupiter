package com.zoligamer.jupiter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.PowerManager
import org.json.JSONArray
import java.util.Calendar

object WidgetRefreshScheduler {

    const val ACTION_REFRESH_WIDGETS = "com.zoligamer.jupiter.ACTION_REFRESH_WIDGETS"
    private const val REQUEST_CODE_TRANSITION = 4102

    private fun buildPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, WidgetRefreshReceiver::class.java).apply {
            action = ACTION_REFRESH_WIDGETS
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(context, REQUEST_CODE_TRANSITION, intent, flags)
    }

    private fun hasAnyPlacedWidgets(context: Context): Boolean {
        val mgr = AppWidgetManager.getInstance(context)
        val providers = listOf(
            NextClassWidgetProvider::class.java,
            MasterHubWidgetProvider::class.java,
            PeriodsWidgetProvider::class.java,
            TasksWidgetProvider::class.java,
            CreditsWidgetProvider::class.java,
            FinancesWidgetProvider::class.java,
            MessagesWidgetProvider::class.java
        )
        return providers.any { mgr.getAppWidgetIds(ComponentName(context, it)).isNotEmpty() }
    }

    fun scheduleNextTransitions(context: Context, prefs: SharedPreferences) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val pi = buildPendingIntent(context)

        val updatedAt = WidgetLocalEvaluator.readNumberLong(prefs, "widget_data_updated_at", -1L)
        val rawTitle = prefs.getString("class_title", null)
        val isLoggedOut = (updatedAt == 0L) || (rawTitle == "Jelentkezz be!")

        if (isLoggedOut || !hasAnyPlacedWidgets(context)) {
            alarmManager.cancel(pi)
            return
        }

        val nowMs = System.currentTimeMillis()
        val candidates = ArrayList<Long>()

        // 1. Éjféli dátumváltás (napok / órarend / időszakok újraszámítása)
        val midnight = Calendar.getInstance().apply {
            timeInMillis = nowMs
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        candidates.add(midnight)

        // 2. Óra kezdési / befejezési és mérföldkő határértékek
        val calJson = prefs.getString("widget_calendar_json", null)
        if (!calJson.isNullOrBlank()) {
            try {
                val arr = JSONArray(calJson)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val startEpoch = obj.optLong("startEpoch", 0L)
                    val endEpoch = obj.optLong("endEpoch", 0L)
                    if (startEpoch > nowMs) {
                        candidates.add(startEpoch + 1_000L)
                        val threeHoursBefore = startEpoch - 3L * 60L * 60L * 1000L
                        if (threeHoursBefore > nowMs) candidates.add(threeHoursBefore)
                        val oneHourBefore = startEpoch - 60L * 60L * 1000L
                        if (oneHourBefore > nowMs) candidates.add(oneHourBefore)
                        val fifteenMinBefore = startEpoch - 15L * 60L * 1000L
                        if (fifteenMinBefore > nowMs) candidates.add(fifteenMinBefore)
                    }
                    if (endEpoch > nowMs) {
                        candidates.add(endEpoch + 1_000L)
                    }
                }
            } catch (_: Throwable) {}
        }

        // 3. Ha a képernyő éppen be van kapcsolva, tartsunk frissen legfeljebb 60 mp-es lépéssel is
        val powerMgr = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val isInteractive = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
            powerMgr?.isInteractive ?: false
        } else {
            @Suppress("DEPRECATION")
            powerMgr?.isScreenOn ?: false
        }
        if (isInteractive) {
            candidates.add(nowMs + 60_000L)
        }

        val triggerAtMs = candidates.filter { it > nowMs + 1_500L }.minOrNull()
            ?: (nowMs + 30L * 60L * 1000L)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        } catch (_: Throwable) {}
    }
}
