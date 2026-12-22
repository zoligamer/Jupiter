import 'dart:async';
import 'dart:convert' as conv;
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../API/api_coms.dart' as api;
import '../API/ics_calendar.dart';
import '../Misc/native_system_bridge.dart';
import '../Models/custom_calendar_event.dart';
import '../storage.dart' as storage;

class WidgetDataService {
  static bool _hasInitDeepLink = false;

  /// Beállítja a widget-kattintás figyelőt, és átnavigál a megfelelő fülre
  static void initDeepLinking(void Function(String tab) onNavigate) {
    if (_hasInitDeepLink) return;
    _hasInitDeepLink = true;

    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (uri != null) {
        _handleUri(uri, onNavigate);
      }
    }).catchError((e) {
      debugPrint("Widget initiallyLaunched hiba: $e");
    });

    HomeWidget.widgetClicked.listen((uri) {
      if (uri != null) {
        _handleUri(uri, onNavigate);
      }
    }).onError((e) {
      debugPrint("Widget clicked hiba: $e");
    });
  }

  static void _handleUri(Uri uri, void Function(String tab) onNavigate) {
    final tab = uri.queryParameters['tab'];
    if (tab != null && tab.isNotEmpty) {
      onNavigate(tab);
    }
  }

  static List<api.CalendarEntry> _loadWeekEntriesFromEncryptedCache(int weekOffset, String termId) {
    final weekMap = storage.DataCache.getWeekCalendarCache(weekOffset, termId: termId);
    final list = <api.CalendarEntry>[];
    if (weekMap != null && weekMap['entries'] is List) {
      for (final raw in (weekMap['entries'] as List)) {
        if (raw != null && raw.toString().isNotEmpty) {
          try {
            list.add(api.CalendarEntry('0', '0', 'NULL', 'NULL', false).fillWithExisting(raw.toString()));
          } catch (_) {}
        }
      }
    }
    return list;
  }

  /// Frissíti az összes kezdőképernyő widget adatait a titkosított helyi cache-ből + natív JSON motorhoz
  static Future<void> updateAllWidgets({
    List<api.CalendarEntry>? calendarEntries,
    List<api.PeriodEntry>? periods,
    List<api.Subject>? markbook,
  }) async {
    try {
      final now = DateTime.now();
      final nowMs = now.millisecondsSinceEpoch;
      final activeTerm = storage.DataCache.getSelectedTermId() ?? '';

      // 1. Naptár betöltése (aktuális + következő hét + saját/ICS órák)
      List<api.CalendarEntry> week1Base;
      if (storage.DataCache.getHasICSFile() ?? false) {
        await ICSCalendar.initialize();
        final mon1 = CustomScheduleService.getMondayForWeekOffset(1);
        final end1 = mon1.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        week1Base = ICSCalendar.getCalendarInterval(mon1.millisecondsSinceEpoch, end1.millisecondsSinceEpoch);
      } else if (calendarEntries != null && calendarEntries.isNotEmpty) {
        week1Base = calendarEntries.where((e) => !CustomScheduleService.isCustomCalendarEntry(e)).toList();
      } else {
        week1Base = _loadWeekEntriesFromEncryptedCache(1, activeTerm);
      }

      List<api.CalendarEntry> week2Base;
      if (storage.DataCache.getHasICSFile() ?? false) {
        final mon2 = CustomScheduleService.getMondayForWeekOffset(2);
        final end2 = mon2.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
        week2Base = ICSCalendar.getCalendarInterval(mon2.millisecondsSinceEpoch, end2.millisecondsSinceEpoch);
      } else {
        week2Base = _loadWeekEntriesFromEncryptedCache(2, activeTerm);
      }

      final week1Merged = CustomScheduleService.mergeWithTimetable(week1Base, 1);
      final week2Merged = CustomScheduleService.mergeWithTimetable(week2Base, 2);

      final combinedEntries = <api.CalendarEntry>[...week1Merged, ...week2Merged];
      final seenKeys = <String>{};
      final uniqueUpcoming = <api.CalendarEntry>[];
      final horizonStart = nowMs - const Duration(hours: 6).inMilliseconds;
      final horizonEnd = nowMs + const Duration(days: 10).inMilliseconds;

      for (final e in combinedEntries) {
        if (e.endEpoch >= horizonStart && e.startEpoch <= horizonEnd) {
          final key = '${e.startEpoch}_${e.endEpoch}_${e.title}';
          if (seenKeys.add(key)) {
            uniqueUpcoming.add(e);
          }
        }
      }
      uniqueUpcoming.sort((a, b) => a.startEpoch.compareTo(b.startEpoch));

      // Időszakok betöltése titkosított cache-ből, ha nem adtuk meg
      if (periods == null || periods.isEmpty) {
        final rawPeriods = storage.DataCache.getCachedPeriodsRaw();
        if (rawPeriods != null && rawPeriods.isNotEmpty) {
          try {
            final dec = conv.jsonDecode(rawPeriods);
            if (dec is Map && dec['entries'] is List) {
              periods = (dec['entries'] as List)
                  .where((e) => e != null)
                  .map((e) => api.PeriodEntry('NULL', 0, 0, 0).fillWithExisting(e.toString()))
                  .toList();
            }
          } catch (_) {}
        }
      }

      // Leckekönyv betöltése titkosított cache-ből, ha nem adtuk meg
      if (markbook == null || markbook.isEmpty) {
        final rawMarkbook = storage.DataCache.getCachedMarkbookRaw();
        if (rawMarkbook != null && rawMarkbook.isNotEmpty) {
          try {
            final dec = conv.jsonDecode(rawMarkbook);
            if (dec is Map && dec['entries'] is List) {
              markbook = (dec['entries'] as List)
                  .where((e) => e != null)
                  .map((e) => api.Subject(false, 0, 'NULL', 0, 0, 0).fillWithExisting(e.toString()))
                  .toList();
            }
          } catch (_) {}
        }
      }

      // 2. NATÍV JSON BLOBOK (Duolingo-stílusú helyi, villámgyors Android kiértékelőhöz)
      final calJsonList = uniqueUpcoming.take(60).map((e) => {
            'title': e.title,
            'room': e.location.isNotEmpty ? e.location : 'Nincs terem',
            'startEpoch': e.startEpoch,
            'endEpoch': e.endEpoch,
            'isExam': e.isExam,
            'isCustom': CustomScheduleService.isCustomCalendarEntry(e),
          }).toList();
      await HomeWidget.saveWidgetData<String>('widget_calendar_json', conv.jsonEncode(calJsonList));

      final periodsList = (periods ?? [])
          .where((p) => p.endEpoch > nowMs - const Duration(days: 1).inMilliseconds)
          .toList()
        ..sort((a, b) => a.startEpoch.compareTo(b.startEpoch));
      final periodsJsonList = periodsList.take(25).map((p) => {
            'name': p.name,
            'startEpoch': p.startEpoch,
            'endEpoch': p.endEpoch,
          }).toList();
      await HomeWidget.saveWidgetData<String>('widget_periods_json', conv.jsonEncode(periodsJsonList));

      // Teendők / Kérdőívek JSON
      final cachedTasks = api.TasksRequest.getCachedTasks();
      final cachedTaskCounts = api.TasksRequest.getCachedTaskCounts();
      final legacyTaskCount = await storage.getInt('CachedTasksCount') ?? 0;
      final effectiveTasksCount = cachedTasks.isNotEmpty
          ? cachedTasks.length
          : (cachedTaskCounts?.totalTasks ?? legacyTaskCount);

      final tasksPayload = {
        'count': effectiveTasksCount,
        'items': cachedTasks.take(10).map((t) => {
              'name': t.name,
              'deadlineEpoch': t.deadlineDate?.millisecondsSinceEpoch ?? 0,
            }).toList(),
      };
      await HomeWidget.saveWidgetData<String>('widget_tasks_json', conv.jsonEncode(tasksPayload));

      // 3. KÖVETKEZŐ ÓRA ALAPÉRTELMEZETT SZÁMÍTÁSA
      String classTitle = "Nincs több órád mára! 🎉";
      String classRoom = "";
      String classTime = "--:-- - --:--";
      String classCountdown = "Órarend";

      final todayEntries = uniqueUpcoming.where((e) {
        final start = DateTime.fromMillisecondsSinceEpoch(e.startEpoch);
        return start.year == now.year && start.month == now.month && start.day == now.day;
      }).toList()
        ..sort((a, b) => a.startEpoch.compareTo(b.startEpoch));

      api.CalendarEntry? activeClass;
      api.CalendarEntry? nextClass;
      for (final e in todayEntries) {
        if (nowMs >= e.startEpoch && nowMs < e.endEpoch) {
          activeClass = e;
          break;
        } else if (e.startEpoch > nowMs) {
          nextClass = e;
          break;
        }
      }

      final target = activeClass ?? nextClass;
      if (target != null) {
        classTitle = target.title;
        final rawRoom = target.location.isNotEmpty ? target.location : "Nincs terem";
        classRoom = rawRoom.startsWith("📍") ? rawRoom : "📍 $rawRoom";
        final sTime = DateTime.fromMillisecondsSinceEpoch(target.startEpoch);
        final eTime = DateTime.fromMillisecondsSinceEpoch(target.endEpoch);
        classTime =
            "${sTime.hour.toString().padLeft(2, '0')}:${sTime.minute.toString().padLeft(2, '0')} - ${eTime.hour.toString().padLeft(2, '0')}:${eTime.minute.toString().padLeft(2, '0')}";

        if (activeClass != null) {
          final leftMin = ((activeClass.endEpoch - nowMs) / 60000).ceil();
          classCountdown = "Most zajlik ($leftMin p)";
        } else {
          final untilMin = ((target.startEpoch - nowMs) / 60000).ceil();
          if (untilMin < 60) {
            classCountdown = "$untilMin p múlva";
          } else {
            final hours = untilMin ~/ 60;
            final mins = untilMin % 60;
            classCountdown = "$hours óra $mins p";
          }
        }
      }

      await HomeWidget.saveWidgetData<String>('class_title', classTitle);
      await HomeWidget.saveWidgetData<String>('class_room', classRoom);
      await HomeWidget.saveWidgetData<String>('class_time', classTime);
      await HomeWidget.saveWidgetData<String>('class_countdown', classCountdown);
      await HomeWidget.saveWidgetData<String>('class_time_remaining', classCountdown);

      // 4. PÉNZÜGYEK & GYŰJTŐSZÁMLA
      final balance = storage.DataCache.getAccountBalance();
      final currency = storage.DataCache.getAccountBalanceCurrency();
      final rawAccount = storage.DataCache.getAccountCollectiveBankAccount();

      final formattedBalance = balance != null
          ? "${balance.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ')} $currency"
          : "0 $currency";

      String formattedAccount = "Számlaszám másolása";
      if (rawAccount != null && rawAccount.isNotEmpty) {
        final digits = rawAccount.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.length == 24) {
          formattedAccount = "${digits.substring(0, 8)}-${digits.substring(8, 16)}-${digits.substring(16, 24)}";
        } else if (digits.length == 16) {
          formattedAccount = "${digits.substring(0, 8)}-${digits.substring(8, 16)}";
        } else {
          formattedAccount = rawAccount;
        }
      }

      await HomeWidget.saveWidgetData<String>('finances_balance', formattedBalance);
      await HomeWidget.saveWidgetData<String>('finances_account', formattedAccount);

      // 5. ÜZENETEK
      final unreadCount = storage.DataCache.getUnreadMailCount();
      final previewText = unreadCount > 0
          ? "$unreadCount új olvasatlan Neptun üzenet"
          : "Nincs új olvasatlan üzenet! ✅";
      final senderText = unreadCount > 0 ? "Koppints az olvasáshoz" : "Üzenetközpont";
      final countBadge = unreadCount > 0 ? "$unreadCount új ✉️" : "0 új ✅";

      await HomeWidget.saveWidgetData<int>('messages_count', unreadCount);
      await HomeWidget.saveWidgetData<String>('messages_count_badge', countBadge);
      await HomeWidget.saveWidgetData<String>('messages_preview', previewText);
      await HomeWidget.saveWidgetData<String>('messages_sender', senderText);

      // 6. KREDITEK & TANULMÁNYOK (Összesített mintatanterv + Aktív félév)
      List<api.Subject> effectiveMarkbook = markbook ?? <api.Subject>[];
      if (effectiveMarkbook.isEmpty) {
        final rawMarkbook = storage.DataCache.getCachedMarkbookRaw();
        if (rawMarkbook != null && rawMarkbook.isNotEmpty) {
          try {
            final dec = conv.jsonDecode(rawMarkbook);
            if (dec is Map && dec['entries'] is List) {
              effectiveMarkbook = (dec['entries'] as List)
                  .where((e) => e != null)
                  .map((e) => api.Subject(false, 0, 'NULL', 0, 0, 0).fillWithExisting(e.toString()))
                  .toList();
            }
          } catch (_) {}
        }
      }

      int semesterRegisteredCredits = 0;
      int semesterEarnedCredits = 0;
      int completedSubjects = 0;
      double creditWeightedGradeSum = 0;

      for (var s in effectiveMarkbook) {
        final credit = s.credit;
        final grade = s.grade;
        semesterRegisteredCredits += credit;
        if (grade >= 2) {
          semesterEarnedCredits += credit;
          creditWeightedGradeSum += (grade * credit);
          completedSubjects++;
        }
      }

      final avgStr = completedSubjects > 0 && semesterEarnedCredits > 0
          ? (creditWeightedGradeSum / semesterEarnedCredits).toStringAsFixed(2)
          : "--";
      final scholarshipStr = completedSubjects > 0 && creditWeightedGradeSum > 0
          ? (creditWeightedGradeSum / 30.0).toStringAsFixed(2)
          : "--";

      final creditProgress = api.MarkbookRequest.parseCreditProgressRaw(
        storage.DataCache.getCachedCreditProgressJson(),
      );
      final int overallCompleted = creditProgress?.completedCredit ?? 0;
      final int overallRequired = creditProgress?.requiredCredit ?? 0;
      final String overallPercent = (creditProgress != null && overallRequired > 0)
          ? "${creditProgress.percentage.toStringAsFixed(1)}%"
          : (semesterRegisteredCredits > 0 ? "$semesterEarnedCredits / $semesterRegisteredCredits kr" : "--%");

      final String creditsMainText = overallRequired > 0
          ? "$overallCompleted / $overallRequired kredit"
          : (overallCompleted > 0
              ? "$overallCompleted kredit"
              : "$semesterEarnedCredits / $semesterRegisteredCredits kr");
      final String creditsSemesterLine = semesterRegisteredCredits > 0
          ? "Aktív félév: $semesterEarnedCredits / $semesterRegisteredCredits kr"
          : "Aktív félév: $semesterEarnedCredits kr";

      final creditsPayload = {
        'overallCompleted': overallCompleted,
        'overallRequired': overallRequired,
        'overallPercent': overallPercent,
        'semesterEarned': semesterEarnedCredits,
        'semesterRegistered': semesterRegisteredCredits,
        'avg': avgStr,
        'scholarship': scholarshipStr,
      };
      await HomeWidget.saveWidgetData<String>('widget_credits_json', conv.jsonEncode(creditsPayload));
      await HomeWidget.saveWidgetData<int>('credits_earned', overallCompleted > 0 ? overallCompleted : semesterEarnedCredits);
      await HomeWidget.saveWidgetData<int>('credits_total', overallRequired);
      await HomeWidget.saveWidgetData<int>('credits_semester_earned', semesterEarnedCredits);
      await HomeWidget.saveWidgetData<int>('credits_semester_registered', semesterRegisteredCredits);
      await HomeWidget.saveWidgetData<String>('credits_main', creditsMainText);
      await HomeWidget.saveWidgetData<String>('credits_percent', overallPercent);
      await HomeWidget.saveWidgetData<String>('credits_semester', creditsSemesterLine);
      await HomeWidget.saveWidgetData<String>('credits_average', "Átlag: $avgStr");
      await HomeWidget.saveWidgetData<String>('credits_scholarship', "Ösztöndíj: $scholarshipStr");

      // 7. IDŐSZAKOK
      String periodTitle = "Nincs aktív időszak";
      String periodRemaining = "Időszakok megtekintése";
      String periodBadge = "Infó";

      if (periodsList.isNotEmpty) {
        final relevantPeriods = periodsList.where((p) => p.endEpoch > nowMs).toList();
        api.PeriodEntry? activePeriod;
        api.PeriodEntry? upcomingPeriod;

        for (var p in relevantPeriods) {
          if (nowMs >= p.startEpoch && nowMs <= p.endEpoch) {
            activePeriod = p;
            break;
          } else if (p.startEpoch > nowMs) {
            upcomingPeriod = p;
            break;
          }
        }

        if (activePeriod != null) {
          periodTitle = activePeriod.name;
          final daysLeft = ((activePeriod.endEpoch - nowMs) / (1000 * 60 * 60 * 24)).ceil();
          periodRemaining = daysLeft > 0 ? "Még $daysLeft nap van hátra" : "Ma jár le!";
          periodBadge = "Aktív ⚡";
        } else if (upcomingPeriod != null) {
          periodTitle = upcomingPeriod.name;
          final daysUntil = ((upcomingPeriod.startEpoch - nowMs) / (1000 * 60 * 60 * 24)).ceil();
          periodRemaining = "Indul $daysUntil nap múlva";
          periodBadge = "Hamarosan";
        }
      }

      await HomeWidget.saveWidgetData<String>('period_title', periodTitle);
      await HomeWidget.saveWidgetData<String>('period_remaining', periodRemaining);
      await HomeWidget.saveWidgetData<String>('period_badge', periodBadge);

      // 8. TEENDŐK & KÉRDŐÍVEK
      final fallbackTaskTitle = cachedTasks.isNotEmpty
          ? cachedTasks.first.name
          : (effectiveTasksCount > 0 ? "$effectiveTasksCount kitöltendő kérdőív" : "Minden teendő elvégezve! ✅");
      String fallbackTaskDeadline = "Kérdőívek és feladatok";
      if (cachedTasks.isNotEmpty) {
        final d = cachedTasks.first.remainingDays;
        fallbackTaskDeadline = d > 0 ? "Határidő: még $d nap" : "Hamarosan lejár!";
      }
      final cachedTaskBadge = effectiveTasksCount > 0 ? "$effectiveTasksCount teendő" : "0 teendő";

      await HomeWidget.saveWidgetData<int>('tasks_count', effectiveTasksCount);
      await HomeWidget.saveWidgetData<String>('tasks_count_badge', cachedTaskBadge);
      await HomeWidget.saveWidgetData<String>('tasks_title', fallbackTaskTitle);
      await HomeWidget.saveWidgetData<String>('tasks_deadline', fallbackTaskDeadline);
      await HomeWidget.saveWidgetData<int>('widget_data_updated_at', nowMs);

      // 9. WIDGETEK FRISSÍTÉSÉNEK KIKÜLDÉSE + NATÍV ALARM ÚJRAÜTEMEZÉS
      const providers = [
        'NextClassWidgetProvider',
        'FinancesWidgetProvider',
        'MessagesWidgetProvider',
        'CreditsWidgetProvider',
        'PeriodsWidgetProvider',
        'TasksWidgetProvider',
        'MasterHubWidgetProvider',
      ];

      for (final provider in providers) {
        await HomeWidget.updateWidget(
          name: provider,
          androidName: provider,
        );
      }
      await NativeSystemBridge.forceRefreshNativeWidgets();
    } catch (e) {
      debugPrint("WidgetDataService frissítési hiba: $e");
    }
  }

  /// Kijelentkezéskor törli az összes kezdőképernyő widget adatot és leállítja az alarmokat
  static Future<void> clearAllWidgets() async {
    try {
      await HomeWidget.saveWidgetData<String>('widget_calendar_json', '[]');
      await HomeWidget.saveWidgetData<String>('widget_periods_json', '[]');
      await HomeWidget.saveWidgetData<String>('widget_tasks_json', '{}');
      await HomeWidget.saveWidgetData<String>('widget_credits_json', '{}');

      await HomeWidget.saveWidgetData<String>('class_title', 'Jelentkezz be!');
      await HomeWidget.saveWidgetData<String>('class_room', '');
      await HomeWidget.saveWidgetData<String>('class_time', '--:-- - --:--');
      await HomeWidget.saveWidgetData<String>('class_countdown', 'Órarend');
      await HomeWidget.saveWidgetData<String>('class_time_remaining', 'Órarend');

      await HomeWidget.saveWidgetData<String>('finances_balance', '-- Ft');
      await HomeWidget.saveWidgetData<String>('finances_account', 'Nincs fiók');

      await HomeWidget.saveWidgetData<int>('messages_count', 0);
      await HomeWidget.saveWidgetData<String>('messages_count_badge', '0 új');
      await HomeWidget.saveWidgetData<String>('messages_preview', 'Nincs bejelentkezve');
      await HomeWidget.saveWidgetData<String>('messages_sender', 'Üzenetközpont');

      await HomeWidget.saveWidgetData<int>('credits_earned', 0);
      await HomeWidget.saveWidgetData<int>('credits_total', 0);
      await HomeWidget.saveWidgetData<int>('credits_semester_earned', 0);
      await HomeWidget.saveWidgetData<int>('credits_semester_registered', 0);
      await HomeWidget.saveWidgetData<String>('credits_main', '-- / -- kredit');
      await HomeWidget.saveWidgetData<String>('credits_percent', '--%');
      await HomeWidget.saveWidgetData<String>('credits_semester', 'Aktív félév: 0 kr');
      await HomeWidget.saveWidgetData<String>('credits_average', 'Átlag: --');
      await HomeWidget.saveWidgetData<String>('credits_scholarship', 'Ösztöndíj: --');

      await HomeWidget.saveWidgetData<String>('period_title', 'Nincs aktív időszak');
      await HomeWidget.saveWidgetData<String>('period_remaining', 'Időszakok');
      await HomeWidget.saveWidgetData<String>('period_badge', 'Infó');

      await HomeWidget.saveWidgetData<int>('tasks_count', 0);
      await HomeWidget.saveWidgetData<String>('tasks_count_badge', '0 teendő');
      await HomeWidget.saveWidgetData<String>('tasks_title', 'Nincs aktív feladat');
      await HomeWidget.saveWidgetData<String>('tasks_deadline', 'Teendők');
      await HomeWidget.saveWidgetData<int>('widget_data_updated_at', 0);

      const providers = [
        'NextClassWidgetProvider',
        'FinancesWidgetProvider',
        'MessagesWidgetProvider',
        'CreditsWidgetProvider',
        'PeriodsWidgetProvider',
        'TasksWidgetProvider',
        'MasterHubWidgetProvider',
      ];

      for (final provider in providers) {
        await HomeWidget.updateWidget(
          name: provider,
          androidName: provider,
        );
      }
      await NativeSystemBridge.forceRefreshNativeWidgets();
    } catch (e) {
      debugPrint("WidgetDataService ürítési hiba: $e");
    }
  }
}
