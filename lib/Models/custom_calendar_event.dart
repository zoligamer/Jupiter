import 'dart:convert' as conv;
import '../API/api_coms.dart' as api;
import '../storage.dart' as storage;

enum CustomLoopType {
  once,
  weekly,
  evenWeeks,
  oddWeeks,
  biweekly,
}

class CustomEventPreset {
  final String emoji;
  final String labelHu;
  final String labelEn;

  const CustomEventPreset({
    required this.emoji,
    required this.labelHu,
    required this.labelEn,
  });
}

class CustomCalendarEvent {
  static const String customIdPrefix = 'custom_';

  static const List<CustomEventPreset> presets = [
    CustomEventPreset(emoji: '📚', labelHu: 'Előadás', labelEn: 'Lecture'),
    CustomEventPreset(emoji: '✏️', labelHu: 'Gyakorlat', labelEn: 'Practice'),
    CustomEventPreset(emoji: '🧪', labelHu: 'Labor', labelEn: 'Lab'),
    CustomEventPreset(emoji: '💻', labelHu: 'Konzultáció', labelEn: 'Consult'),
    CustomEventPreset(emoji: '🗣️', labelHu: 'Nyelvóra', labelEn: 'Language'),
    CustomEventPreset(emoji: '⚽', labelHu: 'Sport', labelEn: 'Sport'),
    CustomEventPreset(emoji: '🎵', labelHu: 'Szakkör / Klub', labelEn: 'Club'),
    CustomEventPreset(emoji: '📅', labelHu: 'Egyéb', labelEn: 'Other'),
  ];

  final String id;
  final String title;
  final String location;
  final String note;
  final String emojiIcon;
  final String categoryLabel;
  final int weekday; // 1 = Monday .. 7 = Sunday
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final CustomLoopType loopType;
  final int startStudyWeek;
  final int? endStudyWeek;
  final int startWeekMondayEpoch;
  final int? targetDateEpoch;

  const CustomCalendarEvent({
    required this.id,
    required this.title,
    this.location = '',
    this.note = '',
    this.emojiIcon = '📅',
    this.categoryLabel = 'Saját óra',
    required this.weekday,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    this.loopType = CustomLoopType.weekly,
    required this.startStudyWeek,
    this.endStudyWeek,
    required this.startWeekMondayEpoch,
    this.targetDateEpoch,
  });

  static String loopTypeLabel(CustomLoopType type, {bool isEnglish = false}) {
    switch (type) {
      case CustomLoopType.once:
        return isEnglish ? 'Once' : 'Egyszeri';
      case CustomLoopType.weekly:
        return isEnglish ? 'Every week' : 'Minden héten';
      case CustomLoopType.evenWeeks:
        return isEnglish ? 'Even weeks' : 'Páros heteken';
      case CustomLoopType.oddWeeks:
        return isEnglish ? 'Odd weeks' : 'Páratlan heteken';
      case CustomLoopType.biweekly:
        return isEnglish ? 'Every 2 weeks' : 'Kéthetente';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'location': location,
        'note': note,
        'emojiIcon': emojiIcon,
        'categoryLabel': categoryLabel,
        'weekday': weekday,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'loopType': loopType.name,
        'startStudyWeek': startStudyWeek,
        'endStudyWeek': endStudyWeek,
        'startWeekMondayEpoch': startWeekMondayEpoch,
        'targetDateEpoch': targetDateEpoch,
      };

  factory CustomCalendarEvent.fromJson(Map<String, dynamic> json) {
    final loopName = json['loopType']?.toString() ?? 'weekly';
    final loop = CustomLoopType.values.firstWhere(
      (e) => e.name == loopName,
      orElse: () => CustomLoopType.weekly,
    );
    return CustomCalendarEvent(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Saját óra',
      location: json['location']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      emojiIcon: json['emojiIcon']?.toString().isNotEmpty == true ? json['emojiIcon'].toString() : '📅',
      categoryLabel: json['categoryLabel']?.toString() ?? 'Saját óra',
      weekday: (json['weekday'] as num?)?.toInt().clamp(1, 7) ?? 1,
      startHour: (json['startHour'] as num?)?.toInt().clamp(0, 23) ?? 8,
      startMinute: (json['startMinute'] as num?)?.toInt().clamp(0, 59) ?? 0,
      endHour: (json['endHour'] as num?)?.toInt().clamp(0, 23) ?? 9,
      endMinute: (json['endMinute'] as num?)?.toInt().clamp(0, 59) ?? 30,
      loopType: loop,
      startStudyWeek: (json['startStudyWeek'] as num?)?.toInt() ?? 1,
      endStudyWeek: (json['endStudyWeek'] as num?)?.toInt(),
      startWeekMondayEpoch: (json['startWeekMondayEpoch'] as num?)?.toInt() ?? 0,
      targetDateEpoch: (json['targetDateEpoch'] as num?)?.toInt(),
    );
  }

  bool matchesWeek(DateTime weekMonday, int studyWeekNumber) {
    final cleanMonday = DateTime(weekMonday.year, weekMonday.month, weekMonday.day);

    if (loopType == CustomLoopType.once) {
      if (targetDateEpoch != null && targetDateEpoch! > 0) {
        final targetDate = DateTime.fromMillisecondsSinceEpoch(targetDateEpoch!);
        final cleanTarget = DateTime(targetDate.year, targetDate.month, targetDate.day);
        final diffDays = cleanTarget.difference(cleanMonday).inDays;
        return diffDays >= 0 && diffDays <= 6;
      }
      return studyWeekNumber == startStudyWeek;
    }

    // Compare chronological week bounds
    if (startWeekMondayEpoch > 0) {
      final startMon = DateTime.fromMillisecondsSinceEpoch(startWeekMondayEpoch);
      final cleanStartMon = DateTime(startMon.year, startMon.month, startMon.day);
      final weekDelta = (cleanMonday.difference(cleanStartMon).inHours / (24 * 7)).round();
      if (weekDelta < 0) return false;

      if (endStudyWeek != null && endStudyWeek! >= startStudyWeek) {
        final maxDelta = endStudyWeek! - startStudyWeek;
        if (weekDelta > maxDelta) return false;
      }

      if (loopType == CustomLoopType.biweekly) {
        return weekDelta % 2 == 0;
      }
    } else {
      if (studyWeekNumber < startStudyWeek) return false;
      if (endStudyWeek != null && studyWeekNumber > endStudyWeek!) return false;
      if (loopType == CustomLoopType.biweekly) {
        return (studyWeekNumber - startStudyWeek) % 2 == 0;
      }
    }

    switch (loopType) {
      case CustomLoopType.weekly:
        return true;
      case CustomLoopType.evenWeeks:
        return studyWeekNumber % 2 == 0;
      case CustomLoopType.oddWeeks:
        return studyWeekNumber % 2 == 1;
      case CustomLoopType.biweekly:
      case CustomLoopType.once:
        return true;
    }
  }

  api.CalendarEntry toCalendarEntryForWeek(DateTime weekMonday) {
    final cleanMonday = DateTime(weekMonday.year, weekMonday.month, weekMonday.day);
    final DateTime dayDate;
    if (loopType == CustomLoopType.once && targetDateEpoch != null && targetDateEpoch! > 0) {
      final d = DateTime.fromMillisecondsSinceEpoch(targetDateEpoch!);
      dayDate = DateTime(d.year, d.month, d.day);
    } else {
      dayDate = cleanMonday.add(Duration(days: weekday - 1));
    }

    final startDt = DateTime(dayDate.year, dayDate.month, dayDate.day, startHour, startMinute);
    var endDt = DateTime(dayDate.year, dayDate.month, dayDate.day, endHour, endMinute);
    if (!endDt.isAfter(startDt)) {
      endDt = startDt.add(const Duration(minutes: 45));
    }

    final displayTitle = emojiIcon.trim().isNotEmpty ? '${emojiIcon.trim()} ${title.trim()}' : title.trim();
    final safeCategory = categoryLabel.trim().isNotEmpty ? categoryLabel.trim() : 'Saját óra';

    return api.CalendarEntry.fromModern(
      startEpoch: startDt.millisecondsSinceEpoch,
      endEpoch: endDt.millisecondsSinceEpoch,
      location: location.trim().isNotEmpty ? location.trim() : 'Nincs megadva',
      title: displayTitle,
      eventType: 0,
      subjectCode: 'Saját',
      courseType: '$emojiIcon $safeCategory',
      teacher: note.trim().isNotEmpty ? note.trim() : 'Saját esemény',
      classInstanceId: null,
      taskId: '$customIdPrefix$id',
    );
  }
}

class CustomScheduleService {
  static bool isCustomCalendarEntry(api.CalendarEntry entry) {
    return (entry.taskId ?? '').startsWith(CustomCalendarEvent.customIdPrefix);
  }

  static String? extractCustomEventId(api.CalendarEntry entry) {
    final tid = entry.taskId ?? '';
    if (!tid.startsWith(CustomCalendarEvent.customIdPrefix)) return null;
    return tid.substring(CustomCalendarEvent.customIdPrefix.length);
  }

  static DateTime getMondayForWeekOffset(int weekOffset) {
    final now = DateTime.now();
    final mondayThisWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    return mondayThisWeek.add(Duration(days: (weekOffset - 1) * 7));
  }

  static DateTime _closestMondayTo(DateTime time) {
    if (time.weekday == DateTime.monday) return time;
    return time.add(Duration(days: 8 - time.weekday));
  }

  static int calcStudyWeekForOffset(int weekOffset) {
    final epochSemester = storage.DataCache.getFirstWeekEpoch() ?? 0;
    final now = DateTime.now();
    final determiner = epochSemester > 0
        ? DateTime.fromMillisecondsSinceEpoch(epochSemester)
        : _closestMondayTo(DateTime(
            now.year - (now.millisecondsSinceEpoch > DateTime(now.year, 9, 1).millisecondsSinceEpoch ? 0 : 1),
            9,
            1,
          ));
    final yearlessNow = DateTime(1, now.month, now.day);
    final sepOne = DateTime(yearlessNow.year - 1, determiner.month, determiner.day);
    final timePassSinceSepOne = Duration(milliseconds: yearlessNow.millisecondsSinceEpoch - sepOne.millisecondsSinceEpoch);
    final weeksPassed = timePassSinceSepOne.inDays / 7;
    final userOffset = storage.DataCache.getUserWeekOffset() ?? 0;
    final rawWeek = (weeksPassed.floor() + weekOffset + userOffset);
    if (rawWeek <= 0) {
      return ((rawWeek % 52) + 52);
    }
    return ((rawWeek - 1) % 52) + 1;
  }

  static List<CustomCalendarEvent> getAllEvents() {
    final raw = storage.DataCache.getCachedCustomEventsRaw();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = conv.jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => CustomCalendarEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAllEvents(List<CustomCalendarEvent> events) async {
    final jsonStr = conv.jsonEncode(events.map((e) => e.toJson()).toList());
    await storage.DataCache.setCachedCustomEventsRaw(jsonStr);
  }

  static Future<void> addOrUpdateEvent(CustomCalendarEvent event) async {
    final list = getAllEvents();
    final idx = list.indexWhere((e) => e.id == event.id);
    if (idx >= 0) {
      list[idx] = event;
    } else {
      list.add(event);
    }
    await saveAllEvents(list);
  }

  static Future<void> deleteEvent(String eventId) async {
    final list = getAllEvents()..removeWhere((e) => e.id == eventId);
    await saveAllEvents(list);
  }

  static CustomCalendarEvent? findById(String eventId) {
    final list = getAllEvents();
    for (final e in list) {
      if (e.id == eventId) return e;
    }
    return null;
  }

  static List<api.CalendarEntry> getGeneratedEntriesForWeekOffset(int weekOffset) {
    final events = getAllEvents();
    if (events.isEmpty) return [];
    final weekMonday = getMondayForWeekOffset(weekOffset);
    final studyWeek = calcStudyWeekForOffset(weekOffset);
    final generated = <api.CalendarEntry>[];
    for (final ev in events) {
      if (ev.matchesWeek(weekMonday, studyWeek)) {
        generated.add(ev.toCalendarEntryForWeek(weekMonday));
      }
    }
    return generated;
  }

  static List<api.CalendarEntry> mergeWithTimetable(List<api.CalendarEntry> baseEntries, int weekOffset) {
    final nonCustom = baseEntries.where((e) => !isCustomCalendarEntry(e)).toList();
    final customEntries = getGeneratedEntriesForWeekOffset(weekOffset);
    final merged = <api.CalendarEntry>[...nonCustom, ...customEntries];
    merged.sort((a, b) => a.startEpoch.compareTo(b.startEpoch));
    return merged;
  }
}
