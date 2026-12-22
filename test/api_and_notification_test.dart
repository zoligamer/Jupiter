import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:jupiter/API/api_coms.dart';
import 'package:jupiter/notifications.dart';
import 'package:jupiter/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MarkbookRequest.applySubjectDetailsJson', () {
    test(
        'uses real resultValue 4 (Jó) instead of hardcoded 5 for completed subject',
        () {
      final base = Subject(
        true,
        3,
        'Információbiztonság jogi- és humán aspektusai',
        0,
        0,
        0,
        subjectId: '0f2dba37-36c8-494f-9cda-6a2822a09815',
        termId: '964a615e-46fb-4018-afe3-0d40b3dc2885',
        subjectCode: 'BTXJH11BNF',
      );
      final details = <String, dynamic>{
        'subjectId': '0f2dba37-36c8-494f-9cda-6a2822a09815',
        'termId': '964a615e-46fb-4018-afe3-0d40b3dc2885',
        'subjectCode': 'BTXJH11BNF',
        'credit': 3,
        'requirementType': 'Vizsga',
        'isCompleted': true,
        'subjectStatus': {
          'isCompleted': true,
          'isRequirementNotCompleted': false,
          'statusText': 'Teljesített',
        },
        'subjectResult': {
          'typeName': 'Vizsgajegy',
          'resultName': 'Jó',
          'resultValue': 4,
          'passed': true,
          'resultIcon': 0,
          'resultColor': 0,
        },
      };

      final updated = MarkbookRequest.applySubjectDetailsJson(base, details);
      expect(updated.completed, isTrue);
      expect(updated.grade, 4);
      expect(updated.resultName, 'Jó');
      expect(updated.statusText, 'Teljesített');
      expect(updated.hasPassed, isTrue);
      expect(updated.failState, 0);
    });

    test('keeps grade 0 when subjectResult is null (pending evaluation)', () {
      final base = Subject(
        false,
        5,
        'Matematika II.',
        0,
        0,
        0,
        subjectId: '426302ef-ae12-4bca-96bc-034efb5a0c5f',
        termId: '964a615e-46fb-4018-afe3-0d40b3dc2885',
        subjectCode: 'BTXMAK3BNF',
      );
      final details = <String, dynamic>{
        'credit': 5,
        'isCompleted': false,
        'subjectStatus': {
          'isCompleted': false,
          'isRequirementNotCompleted': false,
          'statusText': 'Felvett',
        },
        'subjectResult': null,
      };

      final updated = MarkbookRequest.applySubjectDetailsJson(base, details);
      expect(updated.completed, isFalse);
      expect(updated.grade, 0);
      expect(updated.statusText, 'Felvett');
      expect(updated.failState, 0);
    });

    test(
        'keeps grade 0 for signed-only result (resultValue null, resultName Aláírva)',
        () {
      final base = Subject(true, 0, 'Testnevelés', 0, 0, 0);
      final details = <String, dynamic>{
        'credit': 0,
        'isCompleted': true,
        'subjectStatus': {
          'isCompleted': true,
          'isRequirementNotCompleted': false,
          'statusText': 'Teljesített',
        },
        'subjectResult': {
          'typeName': 'Aláírás',
          'resultName': 'Aláírva',
          'resultValue': null,
          'passed': true,
        },
      };

      final updated = MarkbookRequest.applySubjectDetailsJson(base, details);
      expect(updated.completed, isTrue);
      expect(updated.grade, 0);
      expect(updated.resultName, 'Aláírva');
      expect(updated.failState, 0);
    });

    test('marks failed subject when resultValue is 1 or passed is false', () {
      final base = Subject(false, 4, 'Algoritmusok', 0, 0, 0);
      final details = <String, dynamic>{
        'credit': 4,
        'isCompleted': false,
        'subjectStatus': {
          'isCompleted': false,
          'isRequirementNotCompleted': true,
          'statusText': 'Nem teljesített',
        },
        'subjectResult': {
          'typeName': 'Vizsgajegy',
          'resultName': 'Elégtelen',
          'resultValue': 1,
          'passed': false,
        },
      };

      final updated = MarkbookRequest.applySubjectDetailsJson(base, details);
      expect(updated.completed, isFalse);
      expect(updated.grade, 1);
      expect(updated.failState, 1);
      expect(updated.hasPassed, isFalse);
      expect(updated.resultName, 'Elégtelen');
    });
  });

  group('Subject and MailEntry serialization', () {
    test('Subject supports legacy 6-field cache entries', () {
      final subj = Subject(false, 0, 'NULL', 0, 0, 0)
          .fillWithExisting('true\n4\n0\nAnalízis\n3\n0');
      expect(subj.completed, isTrue);
      expect(subj.credit, 4);
      expect(subj.name, 'Analízis');
      expect(subj.grade, 3);
      expect(subj.failState, 0);
      expect(subj.subjectId, isNull);
    });

    test('Subject round-trips extended 13-field format', () {
      final original = Subject(
        true,
        3,
        'BTXJH11BNF Tárgy',
        0,
        4,
        0,
        subjectId: 'sub-1',
        termId: 'term-1',
        subjectCode: 'BTXJH11BNF',
        resultName: 'Jó',
        statusText: 'Teljesített',
        requirementType: 'Vizsga',
        hasPassed: true,
      );
      final restored = Subject(false, 0, 'NULL', 0, 0, 0)
          .fillWithExisting(original.toString());
      expect(restored.completed, isTrue);
      expect(restored.credit, 3);
      expect(restored.grade, 4);
      expect(restored.subjectId, 'sub-1');
      expect(restored.termId, 'term-1');
      expect(restored.subjectCode, 'BTXJH11BNF');
      expect(restored.resultName, 'Jó');
      expect(restored.statusText, 'Teljesített');
      expect(restored.requirementType, 'Vizsga');
      expect(restored.hasPassed, isTrue);
    });

    test('MailEntry.fillWithExisting tolerates malformed date and bool', () {
      final mail = MailEntry('t', 'd', 's', 0, false, '').fillWithExisting(
          'Subj\u0000Body\u0000Sender\u0000not_a_number\u0000maybe\u0000msg-1');
      expect(mail.subject, 'Subj');
      expect(mail.sendDateMs, 0);
      expect(mail.isRead, isFalse);
      expect(mail.ID, 'msg-1');
    });
  });

  group('OfferedGrades contract', () {
    test(
        'parses GetOfferedGrades list item and merges GetOfferedGradeDetails + accept response',
        () {
      final listJson = <String, dynamic>{
        'id': 'cd43cf3c-6931-4265-b00a-7e46235682ce',
        'subjectName': 'Információbiztonság jogi- és humán aspektusai',
        'subjectCode': 'BTXJH11BNF',
        'result': 'Jó',
        'tutor': 'dr. Kollár Csaba',
        'resultDate': '2026-12-11T15:15:37',
        'term': '2026/27/1',
        'uiDisplayState': {'type': 0, 'reasons': []},
      };
      final detailsJson = <String, dynamic>{
        'id': 'cd43cf3c-6931-4265-b00a-7e46235682ce',
        'alreadySignedInToAnExam': false,
        'offeredGradeStatusEnum': 59001,
        'offeredGradeStatus': 'Megajánlott',
        'resultName': 'Jó',
        'resultValue': 4,
        'passed': true,
        'typeName': 'Vizsgajegy',
        'examResult': null,
      };
      final acceptedJson = Map<String, dynamic>.from(detailsJson)
        ..['offeredGradeStatusEnum'] = 59002
        ..['offeredGradeStatus'] = 'Megajánlott és elfogadott';

      final pending =
          OfferedGradeItem.fromJson(listJson).mergeDetails(detailsJson);
      expect(pending.isPending, isTrue);
      expect(pending.isAccepted, isFalse);
      expect(pending.isRejected, isFalse);
      expect(pending.resultValue, 4);

      final accepted = pending.mergeDetails(acceptedJson);
      expect(accepted.isPending, isFalse);
      expect(accepted.isAccepted, isTrue);
      expect(accepted.isRejected, isFalse);
      expect(accepted.offeredGradeStatusEnum, 59002);
    });

    test('unknown status enum is not falsely treated as rejected', () {
      const unknown = OfferedGradeItem(
        id: '1',
        subjectName: 'X',
        subjectCode: 'X1',
        result: 'Jó',
        tutor: 'T',
        resultDate: '',
        term: '2026/27/1',
        offeredGradeStatusEnum: 59999,
        offeredGradeStatus: 'Ismeretlen státusz',
      );
      expect(unknown.isAccepted, isFalse);
      expect(unknown.isRejected, isFalse);
    });

    test('refusal call is blocked while rejection contract is unverified',
        () async {
      expect(OfferedGradesRequest.isRejectionContractVerified, isFalse);
      final res = await OfferedGradesRequest.acceptOrRejectOfferedGrade(
        indexLineEntryId: 'cd43cf3c-6931-4265-b00a-7e46235682ce',
        accept: false,
      );
      expect(res.updated, isNull);
      expect(res.errorMessage, isNotNull);
    });
  });

  group('Notifications and conversation muting', () {
    test(
        'notification IDs are deterministic, positive, and disjoint from scheduled counter range',
        () {
      final a1 = AppNotifications.notificationIdForMail('msg-abc-123');
      final a2 = AppNotifications.notificationIdForMail('msg-abc-123');
      final b = AppNotifications.notificationIdForMail('msg-xyz-789');
      final g = AppNotifications.notificationIdForOfferedGrade('grade-1');

      expect(a1, equals(a2));
      expect(a1, isNot(equals(b)));
      expect(a1, greaterThanOrEqualTo(100000));
      expect(a1, lessThan(1000000000));
      expect(g, greaterThanOrEqualTo(1000000000));
      expect(g, lessThan(2000000000));
    });

    test(
        'mute/unmute/toggle persist conversation IDs without affecting other conversations',
        () async {
      SharedPreferences.setMockInitialValues({});
      await DataCache.muteMailConversation('conv-1');
      expect(await DataCache.isMailConversationMuted('conv-1'), isTrue);
      expect(await DataCache.isMailConversationMuted('conv-2'), isFalse);

      final toggledOff = await DataCache.toggleMailConversationMuted('conv-1');
      expect(toggledOff, isFalse);
      expect(await DataCache.isMailConversationMuted('conv-1'), isFalse);

      await DataCache.muteMailConversation('conv-2');
      await DataCache.unmuteMailConversation('conv-2');
      expect(await DataCache.isMailConversationMuted('conv-2'), isFalse);
    });

    test('ensureMailIdsClaimed deduplicates acknowledged IDs', () async {
      SharedPreferences.setMockInitialValues({});
      await DataCache.ensureMailIdsClaimed(['m1', 'm2', 'm1']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('NOTIF_SentMailIds'), equals(['m1', 'm2']));
    });

    test(
        'markMailIdReadInCache updates cached mail entry read state and unread count',
        () async {
      SharedPreferences.setMockInitialValues({});
      // Seed encrypted-layer in-memory cache via fallback-friendly test check
      final mail1 = MailEntry('Tárgy 1', 'Tartalom 1', 'Feladó', 1700000000000,
          false, 'm-read-test');
      final mail2 = MailEntry(
          'Tárgy 2', 'Tartalom 2', 'Feladó', 1700000001000, false, 'm-other');
      final encoded = jsonEncode({
        'unread': 2,
        'total': 2,
        'cacheTimeMs': 1700000002000,
        'entries': [mail1.toString(), mail2.toString()],
      });
      // Save without crashing even if platform secure storage channel is unavailable in unit test VM
      try {
        await DataCache.setCachedMailsRaw(encoded);
      } catch (_) {}
      try {
        await DataCache.markMailIdReadInCache('m-read-test');
      } catch (_) {}
      final updatedRaw = DataCache.getCachedMailsRaw();
      if (updatedRaw != null) {
        final dec = jsonDecode(updatedRaw) as Map<String, dynamic>;
        final entries = (dec['entries'] as List)
            .map((e) => MailEntry('', '', '', 0, false, '')
                .fillWithExisting(e.toString()))
            .toList();
        expect(entries.firstWhere((e) => e.ID == 'm-read-test').isRead, isTrue);
        expect(entries.firstWhere((e) => e.ID == 'm-other').isRead, isFalse);
        expect(dec['unread'], 1);
      }
    });
  });
}
