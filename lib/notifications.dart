import 'dart:convert' as conv;
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'API/api_coms.dart' as api;
import 'Pages/main_page.dart';
import 'storage.dart' as storage;

@pragma('vm:entry-point')
Future<void> notificationBackgroundResponseHandler(NotificationResponse response) async {
  await AppNotifications.handleNotificationResponse(response, isBackground: true);
}

class AppNotifications {
  static const String actionMarkAsRead = 'MARK_AS_READ';
  static const String actionSilentConversation = 'SILENT_CONVERSATION';
  static const String _instantChannelId = '1';
  static const String _scheduledChannelId = '0';

  static final FlutterLocalNotificationsPlugin _localnotifs = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Deterministic positive 31-bit notification IDs outside the scheduled counter range (1..99999).
  static int notificationIdForMail(String messageId) {
    final hash = _stableHash(messageId.trim());
    return 100000 + (hash % 900000000);
  }

  static int notificationIdForMailBatch() => 999991;

  static int notificationIdForOfferedGrade(String gradeId) {
    final hash = _stableHash(gradeId.trim());
    return 1000000000 + (hash % 900000000);
  }

  static int notificationIdForOfferedGradeBatch() => 1999999991;

  static int _stableHash(String input) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash & 0x7fffffff;
  }

  static Future<void> initialize({bool requestPermissions = true}) async {
    Counter();
    if (_initialized) return;

    if (Platform.isAndroid) {
      tz.initializeTimeZones();
      try {
        final timeZoneName = await FlutterTimezone.getLocalTimezone();
        final String timeZone = timeZoneName.identifier;
        tz.setLocalLocation(tz.getLocation(timeZone));
      } catch (_) {
        try {
          tz.setLocalLocation(tz.getLocation('Europe/Budapest'));
        } catch (_) {
          tz.setLocalLocation(tz.UTC);
        }
      }

      if (requestPermissions) {
        try {
          await AndroidFlutterLocalNotificationsPlugin().requestExactAlarmsPermission();
        } catch (_) {}
        try {
          await _localnotifs
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission();
        } catch (_) {}
      }
    }

    await _localnotifs.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        linux: LinuxInitializationSettings(
          defaultActionName: 'Dismiss',
        ),
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        handleNotificationResponse(response, isBackground: false);
      },
      onDidReceiveBackgroundNotificationResponse: notificationBackgroundResponseHandler,
    );
    _initialized = true;
  }

  static Future<void> handleNotificationResponse(
    NotificationResponse response, {
    required bool isBackground,
  }) async {
    if (isBackground) {
      WidgetsFlutterBinding.ensureInitialized();
      await storage.DataCache.loadData();
      await storage.DataCache.checkAndRefreshNetwork();
      await initialize(requestPermissions: false);
    }

    final actionId = response.actionId;
    final payloadStr = response.payload;
    if (payloadStr == null || payloadStr.isEmpty) {
      return;
    }

    Map<String, dynamic> payload;
    try {
      final decoded = conv.jsonDecode(payloadStr);
      if (decoded is! Map) return;
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }

    final type = payload['type']?.toString() ?? '';
    if (type != 'mail') {
      if (type == 'offered_grade' && !isBackground) {
        // Default tap handled by app launch / navigation
      }
      return;
    }

    final singleId = payload['messageId']?.toString().trim() ?? '';
    final rawIds = payload['messageIds'];
    final messageIds = <String>[
      if (rawIds is List) ...rawIds.map((e) => e.toString().trim()).where((e) => e.isNotEmpty),
      if (singleId.isNotEmpty && (rawIds is! List || !rawIds.map((e) => e.toString().trim()).contains(singleId)))
        singleId,
    ];
    if (messageIds.isEmpty) return;

    final notifId = response.id ??
        (messageIds.length == 1 ? notificationIdForMail(messageIds.first) : notificationIdForMailBatch());

    if (actionId == actionMarkAsRead) {
      final hasNetwork = storage.DataCache.getHasNetwork();
      if (!hasNetwork) {
        await showNotification(
          'Nem sikerült olvasottnak jelölni',
          'Nincs hálózati kapcsolat. Az üzenet továbbra is olvasatlan maradt.',
          id: notifId,
        );
        return;
      }

      bool allSucceeded = true;
      for (final msgId in messageIds) {
        final ok = await api.MailRequest.setMailRead(msgId);
        if (ok) {
          await storage.DataCache.ensureMailIdsClaimed([msgId]);
          if (!isBackground) {
            HomePageState.applyExternalMailRead(msgId);
          }
        } else {
          allSucceeded = false;
        }
      }

      if (allSucceeded) {
        await cancelNotification(notifId);
      } else {
        await showNotification(
          'Nem sikerült olvasottnak jelölni',
          'A szerver nem erősítette meg a műveletet. Az üzenet olvasatlan maradt.',
          id: notifId,
        );
      }
      return;
    }

    if (actionId == actionSilentConversation) {
      for (final msgId in messageIds) {
        await storage.DataCache.muteMailConversation(msgId);
      }
      await cancelNotification(notifId);
      if (!isBackground) {
        HomePageState.refreshMailsUI();
      }
      return;
    }

    // Default notification tap (open Messages tab without marking read beforehand)
    if (!isBackground) {
      HomePageState.navigateToView(4);
    }
  }

  static final List<NotificationLink> _scheduledNotifLinks = <NotificationLink>[].toList();

  static Future<void> cancelScheduledNotifs() async {
    try {
      await _localnotifs.cancelAllPendingNotifications();
    } catch (_) {
      for (final item in _scheduledNotifLinks) {
        await _localnotifs.cancel(id: item.counter);
      }
    }
    _scheduledNotifLinks.clear();
    Counter.reset();
  }

  static Future<void> cancelScheduledNotifsId(int id) async {
    final matches = _scheduledNotifLinks.where((item) => item.id == id).toList();
    for (var item in matches) {
      await _localnotifs.cancel(id: item.counter);
    }
    _scheduledNotifLinks.removeWhere((item) => item.id == id);
  }

  static Future<void> cancelNotification(int id) async {
    try {
      await _localnotifs.cancel(id: id);
    } catch (_) {}
  }

  static Future<void> cancelMailNotification(String messageId) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return;
    await cancelNotification(notificationIdForMail(trimmed));
  }

  static tz.TZDateTime _convert(int year, int month, int day, int hour, int minute) {
    return tz.TZDateTime(
      tz.local,
      year,
      month,
      day,
      hour,
      minute,
    );
  }

  static Future<void> scheduleNotification(String title, String content, DateTime time, int id) async {
    final tzTime = _convert(time.year, time.month, time.day, time.hour, time.minute);
    final now = tz.TZDateTime.now(tz.local);

    if (tzTime.isBefore(now)) {
      return;
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _scheduledChannelId,
        'Neptun Mobile Időzített',
        channelDescription:
            'Olyan értesítések csatornája, amelyeket időzítetten, azaz a nap folyamán valamikor akar az applikáció megjeleníteni neked.',
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'Neptun Mobile Időzített Értesítés',
        styleInformation: BigTextStyleInformation(content, contentTitle: title),
      ),
      linux: const LinuxNotificationDetails(
        defaultActionName: 'Dismiss',
        urgency: LinuxNotificationUrgency.normal,
      ),
    );
    final counter = Counter.getCount();
    _scheduledNotifLinks.add(NotificationLink(id, counter));
    if (Platform.isAndroid) {
      await _localnotifs.zonedSchedule(
        id: counter,
        title: title,
        body: content,
        scheduledDate: tzTime,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }
  }

  static Future<void> showMailNotification({
    required String title,
    required String desc,
    required List<String> messageIds,
    bool isSingleConversation = true,
  }) async {
    final cleanIds = messageIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final notifId = (isSingleConversation && cleanIds.length == 1)
        ? notificationIdForMail(cleanIds.first)
        : notificationIdForMailBatch();

    final payload = conv.jsonEncode({
      'type': 'mail',
      if (cleanIds.length == 1) 'messageId': cleanIds.first,
      'messageIds': cleanIds,
    });

    final actions = <AndroidNotificationAction>[
      const AndroidNotificationAction(
        actionMarkAsRead,
        'Olvasottnak jelölés',
        showsUserInterface: false,
        cancelNotification: false,
      ),
      if (isSingleConversation && cleanIds.length == 1)
        const AndroidNotificationAction(
          actionSilentConversation,
          'Némítás',
          showsUserInterface: false,
          cancelNotification: true,
        ),
    ];

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _instantChannelId,
        'Neptun Mobile Azonnali',
        channelDescription:
            'Olyan értesítések csatornája, amelyeket azonnal akar az applikáció megjeleníteni neked.',
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'Neptun Mobile Azonnali Értesítés',
        styleInformation: BigTextStyleInformation(desc, contentTitle: title),
        actions: actions,
        onlyAlertOnce: true,
      ),
      linux: const LinuxNotificationDetails(
        defaultActionName: 'Dismiss',
        urgency: LinuxNotificationUrgency.normal,
      ),
    );

    await _localnotifs.show(
      id: notifId,
      title: title,
      body: desc,
      notificationDetails: details,
      payload: payload,
    );
  }

  static Future<void> showNotification(String title, String desc, {int? id}) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _instantChannelId,
        'Neptun Mobile Azonnali',
        channelDescription:
            'Olyan értesítések csatornája, amelyeket azonnal akar az applikáció megjeleníteni neked.',
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'Neptun Mobile Azonnali Értesítés',
        styleInformation: BigTextStyleInformation(desc, contentTitle: title),
      ),
      linux: const LinuxNotificationDetails(
        defaultActionName: 'Dismiss',
        urgency: LinuxNotificationUrgency.normal,
      ),
    );
    await _localnotifs.show(
      id: id ?? Counter.getCount(),
      title: title,
      body: desc,
      notificationDetails: details,
    );
  }
}

class Counter{
  static Counter? _instance;
  Counter(){
    _instance = this;
  }

  int _counter = 0;
  static int getCount(){
    _instance ??= Counter();
    return ++_instance!._counter;
  }

  static void reset(){
    _instance?._counter = 0;
  }
}

class NotificationLink{
  final int id;
  final int counter;
  NotificationLink(this.id, this.counter);
}