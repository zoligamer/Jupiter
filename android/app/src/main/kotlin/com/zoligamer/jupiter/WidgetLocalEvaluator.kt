package com.zoligamer.jupiter

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.ceil

data class EvaluatedWidgetState(
    val isLoggedOut: Boolean,
    val classTitle: String,
    val classRoom: String,
    val classTime: String,
    val classCountdown: String,
    val useChronometer: Boolean,
    val chronometerBaseElapsedMs: Long,
    val chronometerFormat: String,
    val nextTransitionEpochMs: Long,
    val periodTitle: String,
    val periodRemaining: String,
    val periodBadge: String,
    val tasksCount: Int,
    val tasksCountBadge: String,
    val tasksTitle: String,
    val tasksDeadline: String,
    val creditsMain: String,
    val creditsPercent: String,
    val creditsSemester: String,
    val creditsAverage: String,
    val creditsScholarship: String,
    val creditsHubDisplay: String
)

object WidgetLocalEvaluator {

    private val timeFormat = SimpleDateFormat("HH:mm", Locale.getDefault())
    private val hungarianDays = arrayOf(
        "",
        "Vasárnap",
        "Hétfő",
        "Kedd",
        "Szerda",
        "Csütörtök",
        "Péntek",
        "Szombat"
    )

    fun readNumberLong(prefs: SharedPreferences, key: String, fallback: Long = 0L): Long {
        val raw = prefs.all[key]
        return (raw as? Number)?.toLong() ?: fallback
    }

    fun readNumberInt(prefs: SharedPreferences, key: String, fallback: Int = 0): Int {
        val raw = prefs.all[key]
        return (raw as? Number)?.toInt() ?: fallback
    }

    fun evaluate(context: Context, prefs: SharedPreferences): EvaluatedWidgetState {
        val nowMs = System.currentTimeMillis()
        val updatedAt = readNumberLong(prefs, "widget_data_updated_at", -1L)
        val rawTitle = prefs.getString("class_title", null)
        val isLoggedOut = (updatedAt == 0L) || (rawTitle == "Jelentkezz be!")

        if (isLoggedOut) {
            return EvaluatedWidgetState(
                isLoggedOut = true,
                classTitle = "Jelentkezz be!",
                classRoom = "",
                classTime = "--:-- - --:--",
                classCountdown = "Órarend",
                useChronometer = false,
                chronometerBaseElapsedMs = 0L,
                chronometerFormat = "%s",
                nextTransitionEpochMs = 0L,
                periodTitle = "Nincs aktív időszak",
                periodRemaining = "Időszakok",
                periodBadge = "Infó",
                tasksCount = 0,
                tasksCountBadge = "0 teendő",
                tasksTitle = "Nincs aktív feladat",
                tasksDeadline = "Teendők",
                creditsMain = "-- / -- kredit",
                creditsPercent = "--%",
                creditsSemester = "Aktív félév: -- kr",
                creditsAverage = "Átlag: --",
                creditsScholarship = "Ösztöndíj: --",
                creditsHubDisplay = "🎓 -- kr"
            )
        }

        // --- 1. ÓRAREND ÉRTÉKELÉS HELYI JSON-BÓL ---
        var classTitle = prefs.getString("class_title", "Nincs több órád mára! 🎉") ?: "Nincs több órád mára! 🎉"
        var classRoom = prefs.getString("class_room", "") ?: ""
        var classTime = prefs.getString("class_time", "--:-- - --:--") ?: "--:-- - --:--"
        var classCountdown = prefs.getString("class_countdown", null)
            ?: prefs.getString("class_time_remaining", "Órarend")
            ?: "Órarend"
        var useChronometer = false
        var chronoBase = 0L
        var chronoFmt = "%s"
        var nextTransitionMs = 0L

        val calJson = prefs.getString("widget_calendar_json", null)
        if (!calJson.isNullOrBlank()) {
            try {
                val arr = JSONArray(calJson)
                if (arr.length() > 0) {
                    val calStart = Calendar.getInstance().apply {
                        timeInMillis = nowMs
                        set(Calendar.HOUR_OF_DAY, 0)
                        set(Calendar.MINUTE, 0)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    val todayStartMs = calStart.timeInMillis
                    calStart.add(Calendar.DAY_OF_YEAR, 1)
                    val tomorrowStartMs = calStart.timeInMillis
                    calStart.add(Calendar.DAY_OF_YEAR, 1)
                    val dayAfterTomorrowMs = calStart.timeInMillis

                    var activeObj: JSONObject? = null
                    var nextTodayObj: JSONObject? = null
                    var nextFutureObj: JSONObject? = null

                    val events = ArrayList<JSONObject>(arr.length())
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        events.add(obj)
                    }
                    events.sortBy { it.optLong("startEpoch", 0L) }

                    for (obj in events) {
                        val s = obj.optLong("startEpoch", 0L)
                        val e = obj.optLong("endEpoch", 0L)
                        if (s <= 0L || e <= 0L) continue

                        if (nowMs in s until e) {
                            activeObj = obj
                            break
                        } else if (s > nowMs && s < tomorrowStartMs) {
                            if (nextTodayObj == null) {
                                nextTodayObj = obj
                            }
                        } else if (s >= tomorrowStartMs) {
                            if (nextFutureObj == null) {
                                nextFutureObj = obj
                            }
                        }
                    }

                    val target = activeObj ?: nextTodayObj
                    if (target != null) {
                        val startEpoch = target.optLong("startEpoch", 0L)
                        val endEpoch = target.optLong("endEpoch", 0L)
                        val title = target.optString("title", "Óra")
                        val rawRoom = target.optString("room", "Nincs terem")
                        classTitle = title
                        classRoom = if (rawRoom.startsWith("📍")) rawRoom else "📍 $rawRoom"
                        classTime = "${timeFormat.format(Date(startEpoch))} - ${timeFormat.format(Date(endEpoch))}"

                        if (activeObj != null) {
                            val remainMs = endEpoch - nowMs
                            val leftMin = ceil(remainMs / 60000.0).toInt().coerceAtLeast(1)
                            classCountdown = "Most zajlik ($leftMin p)"
                            useChronometer = true
                            chronoBase = SystemClock.elapsedRealtime() + remainMs
                            chronoFmt = "🟢 %s"
                            nextTransitionMs = endEpoch
                        } else {
                            val untilMs = startEpoch - nowMs
                            val untilMin = ceil(untilMs / 60000.0).toInt().coerceAtLeast(1)
                            if (untilMin < 60) {
                                classCountdown = "$untilMin p múlva"
                            } else {
                                val h = untilMin / 60
                                val m = untilMin % 60
                                classCountdown = "$h óra $m p"
                            }
                            if (untilMs <= 3L * 60L * 60L * 1000L) {
                                useChronometer = true
                                chronoBase = SystemClock.elapsedRealtime() + untilMs
                                chronoFmt = "⏳ %s"
                                nextTransitionMs = startEpoch
                            } else {
                                nextTransitionMs = startEpoch - 3L * 60L * 60L * 1000L
                            }
                        }
                    } else if (nextFutureObj != null) {
                        val startEpoch = nextFutureObj.optLong("startEpoch", 0L)
                        val nextTitle = nextFutureObj.optString("title", "Következő óra")
                        val dayCal = Calendar.getInstance().apply { timeInMillis = startEpoch }
                        val dayLabel = if (startEpoch < dayAfterTomorrowMs) {
                            "Holnap"
                        } else {
                            hungarianDays[dayCal.get(Calendar.DAY_OF_WEEK).coerceIn(1, 7)]
                        }
                        val hhmm = timeFormat.format(Date(startEpoch))
                        classTitle = "Nincs több órád mára! 🎉"
                        classRoom = "Következő: $nextTitle"
                        classTime = "$dayLabel • $hhmm"
                        classCountdown = "$dayLabel $hhmm"
                        nextTransitionMs = tomorrowStartMs + 5_000L
                    } else {
                        classTitle = "Nincs több órád mára! 🎉"
                        classRoom = ""
                        classTime = "--:-- - --:--"
                        classCountdown = "Szabad 🎉"
                        nextTransitionMs = tomorrowStartMs + 5_000L
                    }
                }
            } catch (_: Throwable) {}
        }

        // --- 2. IDŐSZAKOK ÉRTÉKELÉS HELYI JSON-BÓL ---
        var periodTitle = prefs.getString("period_title", "Nincs aktív időszak") ?: "Nincs aktív időszak"
        var periodRemaining = prefs.getString("period_remaining", "Időszakok megtekintése") ?: "Időszakok megtekintése"
        var periodBadge = prefs.getString("period_badge", "Infó") ?: "Infó"

        val periodsJson = prefs.getString("widget_periods_json", null)
        if (!periodsJson.isNullOrBlank()) {
            try {
                val arr = JSONArray(periodsJson)
                if (arr.length() > 0) {
                    val relevant = ArrayList<JSONObject>()
                    for (i in 0 until arr.length()) {
                        val p = arr.optJSONObject(i) ?: continue
                        if (p.optLong("endEpoch", 0L) > nowMs) {
                            relevant.add(p)
                        }
                    }
                    relevant.sortBy { it.optLong("startEpoch", 0L) }

                    var activeP: JSONObject? = null
                    var upcomingP: JSONObject? = null
                    for (p in relevant) {
                        val s = p.optLong("startEpoch", 0L)
                        val e = p.optLong("endEpoch", 0L)
                        if (nowMs in s..e) {
                            activeP = p
                            break
                        } else if (s > nowMs) {
                            upcomingP = p
                            break
                        }
                    }

                    if (activeP != null) {
                        periodTitle = activeP.optString("name", periodTitle)
                        val daysLeft = ceil((activeP.optLong("endEpoch", nowMs) - nowMs) / 86_400_000.0).toInt()
                        periodRemaining = if (daysLeft > 0) "Még $daysLeft nap van hátra" else "Ma jár le!"
                        periodBadge = "Aktív ⚡"
                    } else if (upcomingP != null) {
                        periodTitle = upcomingP.optString("name", periodTitle)
                        val daysUntil = ceil((upcomingP.optLong("startEpoch", nowMs) - nowMs) / 86_400_000.0).toInt()
                        periodRemaining = "Indul $daysUntil nap múlva"
                        periodBadge = "Hamarosan"
                    } else {
                        periodTitle = "Nincs aktív időszak"
                        periodRemaining = "Időszakok megtekintése"
                        periodBadge = "Infó"
                    }
                }
            } catch (_: Throwable) {}
        }

        // --- 3. TEENDŐK ÉRTÉKELÉS HELYI JSON-BÓL ---
        var tasksCount = readNumberInt(prefs, "tasks_count", 0)
        var tasksCountBadge = prefs.getString("tasks_count_badge", if (tasksCount > 0) "$tasksCount teendő" else "0 teendő")
            ?: "0 teendő"
        var tasksTitle = prefs.getString("tasks_title", "Minden teendő elvégezve! ✅") ?: "Minden teendő elvégezve! ✅"
        var tasksDeadline = prefs.getString("tasks_deadline", "Kérdőívek és feladatok") ?: "Kérdőívek és feladatok"

        val tasksJson = prefs.getString("widget_tasks_json", null)
        if (!tasksJson.isNullOrBlank()) {
            try {
                val obj = JSONObject(tasksJson)
                if (obj.has("count")) {
                    tasksCount = obj.optInt("count", tasksCount)
                    tasksCountBadge = if (tasksCount > 0) "$tasksCount teendő" else "0 teendő"
                }
                val items = obj.optJSONArray("items")
                if (items != null && items.length() > 0) {
                    val top = items.optJSONObject(0)
                    if (top != null) {
                        tasksTitle = top.optString("name", tasksTitle)
                        val dlEpoch = top.optLong("deadlineEpoch", 0L)
                        if (dlEpoch > 0L) {
                            val days = ceil((dlEpoch - nowMs) / 86_400_000.0).toInt()
                            tasksDeadline = if (days > 0) "Határidő: még $days nap" else "Hamarosan lejár!"
                        }
                    }
                } else if (tasksCount == 0) {
                    tasksTitle = "Minden teendő elvégezve! ✅"
                    tasksDeadline = "Kérdőívek és feladatok"
                }
            } catch (_: Throwable) {}
        }

        // --- 4. KREDITEK ÉRTÉKELÉS HELYI JSON-BÓL ---
        var creditsOverallCompleted = readNumberInt(prefs, "credits_earned", 0)
        var creditsOverallRequired = readNumberInt(prefs, "credits_total", 0)
        var creditsSemesterEarned = readNumberInt(prefs, "credits_semester_earned", 0)
        var creditsSemesterRegistered = readNumberInt(prefs, "credits_semester_registered", 0)
        var creditsMain = prefs.getString(
            "credits_main",
            if (creditsOverallRequired > 0) "$creditsOverallCompleted / $creditsOverallRequired kredit" else "-- / -- kredit"
        ) ?: "-- / -- kredit"
        var creditsPercent = prefs.getString("credits_percent", "--%") ?: "--%"
        var creditsSemester = prefs.getString(
            "credits_semester",
            if (creditsSemesterRegistered > 0) "Aktív félév: $creditsSemesterEarned / $creditsSemesterRegistered kr" else "Aktív félév: $creditsSemesterEarned kr"
        ) ?: "Aktív félév: 0 kr"
        var creditsAverage = prefs.getString("credits_average", "Átlag: --") ?: "Átlag: --"
        var creditsScholarship = prefs.getString("credits_scholarship", "Ösztöndíj: --") ?: "Ösztöndíj: --"

        val creditsJson = prefs.getString("widget_credits_json", null)
        if (!creditsJson.isNullOrBlank()) {
            try {
                val cObj = JSONObject(creditsJson)
                creditsOverallCompleted = cObj.optInt("overallCompleted", creditsOverallCompleted)
                creditsOverallRequired = cObj.optInt("overallRequired", creditsOverallRequired)
                creditsSemesterEarned = cObj.optInt("semesterEarned", creditsSemesterEarned)
                creditsSemesterRegistered = cObj.optInt("semesterRegistered", creditsSemesterRegistered)
                val pctStr = cObj.optString("overallPercent", "")
                val avgStr = cObj.optString("avg", "--")
                val scholStr = cObj.optString("scholarship", "--")

                if (creditsOverallRequired > 0) {
                    creditsMain = "$creditsOverallCompleted / $creditsOverallRequired kredit"
                } else if (creditsOverallCompleted > 0) {
                    creditsMain = "$creditsOverallCompleted kredit"
                } else if (creditsSemesterRegistered > 0 || creditsSemesterEarned > 0) {
                    creditsMain = "$creditsSemesterEarned / $creditsSemesterRegistered kr"
                }

                if (pctStr.isNotEmpty()) {
                    creditsPercent = pctStr
                }
                creditsSemester = if (creditsSemesterRegistered > 0) {
                    "Aktív félév: $creditsSemesterEarned / $creditsSemesterRegistered kr"
                } else {
                    "Aktív félév: $creditsSemesterEarned kr"
                }
                creditsAverage = "Átlag: $avgStr"
                creditsScholarship = "Ösztöndíj: $scholStr"
            } catch (_: Throwable) {}
        }

        val creditsHubDisplay = when {
            creditsOverallRequired > 0 -> "🎓 $creditsOverallCompleted/$creditsOverallRequired"
            creditsOverallCompleted > 0 -> "🎓 $creditsOverallCompleted kr"
            creditsSemesterEarned > 0 -> "🎓 $creditsSemesterEarned kr"
            else -> "🎓 -- kr"
        }

        return EvaluatedWidgetState(
            isLoggedOut = false,
            classTitle = classTitle,
            classRoom = classRoom,
            classTime = classTime,
            classCountdown = classCountdown,
            useChronometer = useChronometer,
            chronometerBaseElapsedMs = chronoBase,
            chronometerFormat = chronoFmt,
            nextTransitionEpochMs = nextTransitionMs,
            periodTitle = periodTitle,
            periodRemaining = periodRemaining,
            periodBadge = periodBadge,
            tasksCount = tasksCount,
            tasksCountBadge = tasksCountBadge,
            tasksTitle = tasksTitle,
            tasksDeadline = tasksDeadline,
            creditsMain = creditsMain,
            creditsPercent = creditsPercent,
            creditsSemester = creditsSemester,
            creditsAverage = creditsAverage,
            creditsScholarship = creditsScholarship,
            creditsHubDisplay = creditsHubDisplay
        )
    }

    fun applyCountdownView(
        views: RemoteViews,
        textId: Int,
        chronoId: Int,
        state: EvaluatedWidgetState
    ) {
        if (state.useChronometer && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setViewVisibility(textId, View.GONE)
            views.setViewVisibility(chronoId, View.VISIBLE)
            views.setChronometer(chronoId, state.chronometerBaseElapsedMs, state.chronometerFormat, true)
            views.setChronometerCountDown(chronoId, true)
        } else {
            views.setViewVisibility(chronoId, View.GONE)
            views.setViewVisibility(textId, View.VISIBLE)
            views.setTextViewText(textId, state.classCountdown)
        }
    }

    fun refreshAllWidgetsNow(context: Context, prefsOverride: SharedPreferences? = null) {
        val prefs = prefsOverride ?: HomeWidgetPlugin.getData(context)
        val mgr = AppWidgetManager.getInstance(context)

        val nextClassIds = mgr.getAppWidgetIds(ComponentName(context, NextClassWidgetProvider::class.java))
        if (nextClassIds.isNotEmpty()) {
            NextClassWidgetProvider.updateWidgets(context, mgr, nextClassIds, prefs)
        }

        val hubIds = mgr.getAppWidgetIds(ComponentName(context, MasterHubWidgetProvider::class.java))
        if (hubIds.isNotEmpty()) {
            MasterHubWidgetProvider.updateWidgets(context, mgr, hubIds, prefs)
        }

        val periodIds = mgr.getAppWidgetIds(ComponentName(context, PeriodsWidgetProvider::class.java))
        if (periodIds.isNotEmpty()) {
            PeriodsWidgetProvider.updateWidgets(context, mgr, periodIds, prefs)
        }

        val taskIds = mgr.getAppWidgetIds(ComponentName(context, TasksWidgetProvider::class.java))
        if (taskIds.isNotEmpty()) {
            TasksWidgetProvider.updateWidgets(context, mgr, taskIds, prefs)
        }

        val creditIds = mgr.getAppWidgetIds(ComponentName(context, CreditsWidgetProvider::class.java))
        if (creditIds.isNotEmpty()) {
            CreditsWidgetProvider.updateWidgets(context, mgr, creditIds, prefs)
        }

        val financeIds = mgr.getAppWidgetIds(ComponentName(context, FinancesWidgetProvider::class.java))
        if (financeIds.isNotEmpty()) {
            FinancesWidgetProvider.updateWidgets(context, mgr, financeIds, prefs)
        }

        val msgIds = mgr.getAppWidgetIds(ComponentName(context, MessagesWidgetProvider::class.java))
        if (msgIds.isNotEmpty()) {
            MessagesWidgetProvider.updateWidgets(context, mgr, msgIds, prefs)
        }

        WidgetRefreshScheduler.scheduleNextTransitions(context, prefs)
    }
}
