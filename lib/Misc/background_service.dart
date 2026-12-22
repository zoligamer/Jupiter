import 'dart:convert' as conv;
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import '../storage.dart' as storage;
import '../API/api_coms.dart' as api;
import 'notification_coordinator.dart';
import '../Widgets/widget_data_service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      if (taskName == BackgroundService.messageCheckTaskName ||
          taskName == 'iOSBackgroundTask' ||
          taskName == Workmanager.iOSBackgroundTask) {
        await BackgroundService.performBackgroundMessageCheck();
      }
    } catch (_) {}
    return Future.value(true);
  });
}

class BackgroundService {
  static const String messageCheckTaskName = 'jupiter_periodic_message_check';
  static const String uniqueWorkName = 'jupiter_message_checker_unique';

  static Future<void> initialize() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await Workmanager().initialize(
        callbackDispatcher,
      );
    } catch (_) {}
  }

  static Future<void> registerPeriodicCheck({int? intervalMinutes, bool? wifiOnly}) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final interval = intervalMinutes ?? (await storage.getInt('SETTING_BackgroundSyncInterval')) ?? 15;
    final isWifi = wifiOnly ?? ((await storage.getInt('SETTING_BackgroundSyncWifiOnly')) == 1);
    try {
      await Workmanager().registerPeriodicTask(
        uniqueWorkName,
        messageCheckTaskName,
        frequency: Duration(minutes: interval < 15 ? 15 : interval),
        constraints: Constraints(
          networkType: isWifi ? NetworkType.unmetered : NetworkType.connected,
          requiresBatteryNotLow: false,
          requiresCharging: false,
          requiresDeviceIdle: false,
          requiresStorageNotLow: false,
        ),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } catch (_) {}
  }

  static Future<void> cancelPeriodicCheck() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await Workmanager().cancelByUniqueName(uniqueWorkName);
    } catch (_) {}
  }

  static bool _isCacheStale(String? rawJson, Duration maxAge) {
    if (rawJson == null || rawJson.isEmpty) return true;
    try {
      final dec = conv.jsonDecode(rawJson);
      if (dec is Map && dec['cacheTimeMs'] is num) {
        final ts = (dec['cacheTimeMs'] as num).toInt();
        return (DateTime.now().millisecondsSinceEpoch - ts) > maxAge.inMilliseconds;
      }
    } catch (_) {}
    return true;
  }

  static Future<void> performBackgroundMessageCheck() async {
    WidgetsFlutterBinding.ensureInitialized();
    await storage.DataCache.loadData();
    await storage.DataCache.checkAndRefreshNetwork();

    final hasLogin = storage.DataCache.getHasLogin() ?? false;
    final needNotifications = storage.DataCache.getNeedMessageNotifications() ?? true;
    final needOfferedNotifs = storage.DataCache.getNeedOfferedGradeNotifications() ?? true;
    final needWidgetSync = storage.DataCache.getWidgetBackgroundSyncEnabled();

    if (!hasLogin || (!needNotifications && !needOfferedNotifs && !needWidgetSync)) {
      return;
    }

    // Adatforgalom-kímélő mód vagy offline esetén csak helyi adatokból frissítjük a widgeteket
    if (!storage.DataCache.isAutoNetworkAllowed()) {
      if (needWidgetSync) {
        await WidgetDataService.updateAllWidgets();
      }
      return;
    }

    try {
      await api.Generic.getSafeAccessToken();
      final activeTerm = storage.DataCache.getSelectedTermId() ?? '';
      final isIcs = storage.DataCache.getHasICSFile() ?? false;

      // 1. Üzenetek szinkronizálása + egyszeri értesítés + titkosított cache
      final mails = await api.MailRequest.getMails(1);
      if (mails != null && mails.isNotEmpty) {
        await NotificationCoordinator.notifyIfNewMails(
          mails,
          initializeNotifications: true,
        );

        final nums = await api.MailRequest.getUnreadMessagesAndAllMessages();
        final localUnread = mails.where((m) => !m.isRead).length;
        final unreadCount = (nums.isNotEmpty && nums[0] > 0) ? nums[0] : localUnread;
        final totalCount = (nums.length > 1 && nums[1] > 0) ? nums[1] : mails.length;
        storage.DataCache.setUnreadMailCount(unreadCount);
        await storage.DataCache.setCachedMailsRaw(conv.jsonEncode({
          'unread': unreadCount,
          'total': totalCount,
          'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
          'entries': mails.map((e) => e.toString()).toList(),
        }));
      }

      if (needWidgetSync && !isIcs) {
        final username = storage.DataCache.getUsername();
        final password = storage.DataCache.getPassword();

        // 2. Naptár hét 1 (és 2) frissítése a háttérben a widgetekhez
        if (username != null && password != null && password.isNotEmpty) {
          try {
            final cal1Json = await api.CalendarRequest.makeCalendarRequest(
              api.CalendarRequest.getCalendarOneWeekJSON(username, password, 1),
            );
            final cal1 = api.CalendarRequest.getCalendarEntriesFromJSON(cal1Json);
            if (cal1.isNotEmpty) {
              await storage.DataCache.setWeekCalendarCache(
                1,
                activeTerm,
                cal1.map((e) => e.toString()).toList(),
              );
            }
            final week2Cache = storage.DataCache.getWeekCalendarCache(2, termId: activeTerm);
            final week2AgeMs = week2Cache != null && week2Cache['cacheTimeMs'] is num
                ? DateTime.now().millisecondsSinceEpoch - (week2Cache['cacheTimeMs'] as num).toInt()
                : const Duration(hours: 2).inMilliseconds;
            if (week2Cache == null || week2AgeMs > const Duration(minutes: 45).inMilliseconds) {
              final cal2Json = await api.CalendarRequest.makeCalendarRequest(
                api.CalendarRequest.getCalendarOneWeekJSON(username, password, 2),
              );
              final cal2 = api.CalendarRequest.getCalendarEntriesFromJSON(cal2Json);
              if (cal2.isNotEmpty) {
                await storage.DataCache.setWeekCalendarCache(
                  2,
                  activeTerm,
                  cal2.map((e) => e.toString()).toList(),
                );
              }
            }
          } catch (_) {}
        }

        // 3. Pénzügyi egyenleg & tranzakciók (ha > 30 perc régi)
        if (_isCacheStale(storage.DataCache.getCachedPaymentsRaw(), const Duration(minutes: 30))) {
          try {
            final payments = await api.CashinRequest.getAllCashins();
            await api.CashinRequest.getCollectiveInvoiceBalance();
            if (payments != null && payments.isNotEmpty) {
              await storage.DataCache.setCachedPaymentsRaw(conv.jsonEncode({
                'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
                'entries': payments.map((e) => e.toString()).toList(),
              }));
            }
          } catch (_) {}
        }

        // 4. Időszakok (ha > 45 perc régi)
        if (_isCacheStale(storage.DataCache.getCachedPeriodsRaw(), const Duration(minutes: 45))) {
          try {
            final periods = await api.PeriodsRequest.getPeriods(termId: activeTerm.isNotEmpty ? activeTerm : null);
            if (periods != null && periods.isNotEmpty) {
              await storage.DataCache.setCachedPeriodsRaw(conv.jsonEncode({
                'termId': activeTerm,
                'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
                'entries': periods.map((e) => e.toString()).toList(),
              }));
            }
          } catch (_) {}
        }

        // 5. Leckekönyv (ha > 60 perc régi)
        if (_isCacheStale(storage.DataCache.getCachedMarkbookRaw(), const Duration(minutes: 60))) {
          try {
            final subjects = await api.MarkbookRequest.getMarkbookSubjects(termId: activeTerm.isNotEmpty ? activeTerm : null);
            if (subjects != null && subjects.isNotEmpty) {
              await storage.DataCache.setCachedMarkbookRaw(conv.jsonEncode({
                'termId': activeTerm,
                'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
                'entries': subjects.map((e) => e.toString()).toList(),
              }));
            }
            await api.MarkbookRequest.getCreditProgress();
          } catch (_) {}
        }

        // 6. Teendők, kérdőívek & megajánlott jegyek szinkron
        try {
          final taskCounts = await api.TasksRequest.getTaskCounts();
          await api.TasksRequest.getTasks();
          await NotificationCoordinator.checkAndNotifyOfferedGrades(
            initializeNotifications: true,
            hintedSuggestedMarkCount: taskCounts?.numberOfSuggestedMark,
          );
        } catch (_) {}
      }

      if (needWidgetSync) {
        await WidgetDataService.updateAllWidgets();
      }
    } catch (_) {}
  }
}
