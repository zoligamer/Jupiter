import 'package:shared_preferences/shared_preferences.dart';
import '../API/api_coms.dart' as api;
import '../notifications.dart';
import '../storage.dart' as storage;

/// Shared, cross-isolate-safe notification deduplication coordinator.
/// Both BackgroundService (WorkManager isolate) and HomePage (UI isolate)
/// funnel incoming messages and offered grades through this class so each
/// item triggers at most ONE notification.
class NotificationCoordinator {
  static Future<void> notifyIfNewMails(
    List<api.MailEntry> mails, {
    bool initializeNotifications = false,
  }) async {
    if (mails.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final msgPref = prefs.getInt('SETTING_IsNeedMessageNotifications');
    final needMsgNotif = msgPref != null ? msgPref != 0 : (storage.DataCache.getNeedMessageNotifications() ?? true);

    final allIds = mails.map((m) => m.ID.trim()).where((id) => id.isNotEmpty).toList();
    final unreadIds = mails.where((m) => !m.isRead).map((m) => m.ID.trim()).where((id) => id.isNotEmpty).toList();

    // Always claim/update seen IDs so future checks won't re-notify stale unread items
    final newlyClaimedIds = await storage.DataCache.claimNewMailNotificationIds(
      allVisibleIdsNewestFirst: allIds,
      unreadIds: unreadIds,
    );

    if (allIds.isNotEmpty) {
      await storage.saveString('LastKnownTopMailId', allIds.first);
    }

    // Cancel stale notifications for messages that are now read on the server
    for (final m in mails) {
      if (m.isRead && m.ID.trim().isNotEmpty) {
        await AppNotifications.cancelMailNotification(m.ID);
      }
    }

    if (!needMsgNotif || newlyClaimedIds.isEmpty) return;

    final mutedIds = await storage.DataCache.getMutedMailConversationIds();
    final claimedSet = newlyClaimedIds.toSet();
    final newMails = mails
        .where((m) => claimedSet.contains(m.ID.trim()) && !mutedIds.contains(m.ID.trim()))
        .toList();
    if (newMails.isEmpty) return;

    if (initializeNotifications) {
      await AppNotifications.initialize(requestPermissions: false);
    }

    if (newMails.length == 1) {
      final m = newMails.first;
      await AppNotifications.showMailNotification(
        title: 'Új Neptun üzenet',
        desc: '${m.senderName}: ${m.subject}',
        messageIds: [m.ID.trim()],
        isSingleConversation: true,
      );
    } else {
      final m = newMails.first;
      await AppNotifications.showMailNotification(
        title: 'Új Neptun üzenetek (${newMails.length})',
        desc: '${m.senderName}: ${m.subject} és még ${newMails.length - 1} új üzenet',
        messageIds: newMails.map((e) => e.ID.trim()).toList(),
        isSingleConversation: false,
      );
    }
  }

  static Future<void> checkAndNotifyOfferedGrades({
    bool initializeNotifications = false,
    int? hintedSuggestedMarkCount,
  }) async {
    if (!storage.DataCache.getIsModernApi() || (storage.DataCache.getIsDemoAccount() ?? false)) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final prefVal = prefs.getInt('SETTING_IsNeedOfferedGradeNotifications');
    final needNotif = prefVal != null
        ? prefVal != 0
        : (storage.DataCache.getNeedOfferedGradeNotifications() ?? true);

    if (hintedSuggestedMarkCount != null && hintedSuggestedMarkCount <= 0) {
      return;
    }
    final items = await api.OfferedGradesRequest.getOfferedGrades(includeDetails: true);

    if (items == null || items.isEmpty) return;

    final allIds = items.map((e) => e.id.trim()).where((id) => id.isNotEmpty).toList();
    final pendingItems = items.where((e) => e.isPending && e.id.trim().isNotEmpty).toList();
    final pendingIds = pendingItems.map((e) => e.id.trim()).toList();

    final newlyClaimedIds = await storage.DataCache.claimNewOfferedGradeNotificationIds(
      allIds: allIds,
      pendingIds: pendingIds,
    );

    if (!needNotif || newlyClaimedIds.isEmpty) return;

    final claimedSet = newlyClaimedIds.toSet();
    final newPending = pendingItems.where((e) => claimedSet.contains(e.id.trim())).toList();
    if (newPending.isEmpty) return;

    if (initializeNotifications) {
      await AppNotifications.initialize(requestPermissions: false);
    }

    if (newPending.length == 1) {
      final g = newPending.first;
      final markText = g.result.isNotEmpty ? ' (${g.result})' : '';
      final actionHint = api.OfferedGradesRequest.isRejectionContractVerified
          ? 'elfogadható vagy elutasítható.'
          : 'megtekinthető és elfogadható.';
      await AppNotifications.showNotification(
        'Új megajánlott jegy',
        '${g.subjectName}$markText – $actionHint',
        id: AppNotifications.notificationIdForOfferedGrade(g.id),
      );
    } else {
      final g = newPending.first;
      await AppNotifications.showNotification(
        'Új megajánlott jegyek (${newPending.length})',
        '${g.subjectName} (${g.result}) és még ${newPending.length - 1} megajánlott jegy.',
        id: AppNotifications.notificationIdForOfferedGradeBatch(),
      );
    }
  }
}
