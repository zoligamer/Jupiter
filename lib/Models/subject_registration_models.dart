import 'dart:convert' as conv;
import 'dart:math';
import 'package:flutter/material.dart';
import 'custom_calendar_event.dart';
import '../API/api_coms.dart' as api;
import '../storage.dart' as storage;

enum SubjectClassification {
  suggested, // StudentCurrentTerm == SuggestedTerm
  delayed, // StudentCurrentTerm > SuggestedTerm || hasFailedBefore
  future, // StudentCurrentTerm < SuggestedTerm
  completed, // Már teljesített tárgy
}

enum SubjectFilterCategory {
  all,
  registered,
  suggested,
  delayed,
  future,
  completed,
}

/// Egy kurzus egy adott heti idősávja (egy kurzus hetente több alkalommal is lehet).
class CourseTimeSlot {
  final int day; // 0: Hétfő .. 4: Péntek (5: Szo, 6: Vas)
  final TimeOfDay start;
  final TimeOfDay end;
  final String room;

  const CourseTimeSlot({
    required this.day,
    required this.start,
    required this.end,
    this.room = '',
  });

  bool get isWeekdayGrid => day >= 0 && day <= 4;
  int get startMinutes => start.hour * 60 + start.minute;
  int get endMinutes => end.hour * 60 + end.minute;
  int get durationMinutes => max(15, endMinutes - startMinutes);

  String formatTime() {
    final sh = start.hour.toString().padLeft(2, '0');
    final sm = start.minute.toString().padLeft(2, '0');
    final eh = end.hour.toString().padLeft(2, '0');
    final em = end.minute.toString().padLeft(2, '0');
    return '$sh:$sm - $eh:$em';
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        'startH': start.hour,
        'startM': start.minute,
        'endH': end.hour,
        'endM': end.minute,
        'room': room,
      };

  factory CourseTimeSlot.fromJson(Map<String, dynamic> json) {
    return CourseTimeSlot(
      day: (json['day'] as num?)?.toInt() ?? -1,
      start: TimeOfDay(
        hour: (json['startH'] as num?)?.toInt() ?? 8,
        minute: (json['startM'] as num?)?.toInt() ?? 0,
      ),
      end: TimeOfDay(
        hour: (json['endH'] as num?)?.toInt() ?? 9,
        minute: (json['endM'] as num?)?.toInt() ?? 40,
      ),
      room: json['room']?.toString() ?? '',
    );
  }
}

class CourseInstance {
  final String id;
  final String code;
  final String type; // Elmélet, Labor, Gyakorlat, Testnevelés, Szakdolgozat
  final int day; // 0: Hétfő .. 4: Péntek, -1: Időpont nélküli
  final TimeOfDay? start;
  final TimeOfDay? end;
  final String room;
  final String tutor;
  final String slots;
  final bool isMandatory;
  final bool isAlternate;
  final String groupKey;
  final String language;
  final bool isSigned;
  final bool isOnWaitingList;
  final String? requirementNote;
  final List<CourseTimeSlot> extraSlots;

  const CourseInstance({
    required this.id,
    required this.code,
    required this.type,
    required this.day,
    this.start,
    this.end,
    required this.room,
    required this.tutor,
    required this.slots,
    this.isMandatory = true,
    this.isAlternate = false,
    required this.groupKey,
    this.language = 'Magyar',
    this.isSigned = false,
    this.isOnWaitingList = false,
    this.requirementNote,
    this.extraSlots = const [],
  });

  bool get hasTimetable =>
      (day >= 0 && day <= 4 && start != null && end != null) ||
      extraSlots.any((s) => s.isWeekdayGrid);
  int get startMinutes => start != null ? start!.hour * 60 + start!.minute : 0;
  int get endMinutes => end != null ? end!.hour * 60 + end!.minute : 0;
  int get durationMinutes => endMinutes - startMinutes;

  /// Összes hétfő-pénteki idősáv (fő idősáv + esetleges további alkalmak).
  List<CourseTimeSlot> get effectiveSlots {
    final result = <CourseTimeSlot>[];
    if (day >= 0 && day <= 4 && start != null && end != null) {
      result.add(CourseTimeSlot(day: day, start: start!, end: end!, room: room));
    }
    for (final s in extraSlots) {
      if (s.isWeekdayGrid) result.add(s);
    }
    return result;
  }

  bool overlapsSlot(int otherDay, int otherStartMin, int otherEndMin) {
    for (final slot in effectiveSlots) {
      if (slot.day != otherDay) continue;
      if (max(slot.startMinutes, otherStartMin) < min(slot.endMinutes, otherEndMin)) {
        return true;
      }
    }
    return false;
  }

  bool overlapsWith(CourseInstance other) {
    for (final a in effectiveSlots) {
      for (final b in other.effectiveSlots) {
        if (a.day == b.day && max(a.startMinutes, b.startMinutes) < min(a.endMinutes, b.endMinutes)) {
          return true;
        }
      }
    }
    return false;
  }

  bool get isFull {
    final m = RegExp(r'(\d+)\s*(?:fő)?\s*/\s*(\d+)').firstMatch(slots);
    if (m == null) return false;
    final taken = int.tryParse(m.group(1) ?? '');
    final cap = int.tryParse(m.group(2) ?? '');
    if (taken == null || cap == null || cap <= 0) return false;
    return taken >= cap;
  }

  String formatTimeRange() {
    if (!hasTimetable) return 'Időpont nélküli / Konzulensi';
    final sList = effectiveSlots;
    if (sList.length == 1) return sList.first.formatTime();
    const dayShort = ['H', 'K', 'Sze', 'Cs', 'P'];
    return sList
        .map((s) => '${dayShort[s.day.clamp(0, 4)]} ${s.formatTime()}')
        .join(', ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'type': type,
        'day': day,
        'startH': start?.hour,
        'startM': start?.minute,
        'endH': end?.hour,
        'endM': end?.minute,
        'room': room,
        'tutor': tutor,
        'slots': slots,
        'isMandatory': isMandatory,
        'isAlternate': isAlternate,
        'groupKey': groupKey,
        'language': language,
        'isSigned': isSigned,
        'isOnWaitingList': isOnWaitingList,
        'requirementNote': requirementNote,
        'extraSlots': extraSlots.map((e) => e.toJson()).toList(),
      };

  factory CourseInstance.fromJson(Map<String, dynamic> json) {
    final sH = (json['startH'] as num?)?.toInt();
    final sM = (json['startM'] as num?)?.toInt();
    final eH = (json['endH'] as num?)?.toInt();
    final eM = (json['endM'] as num?)?.toInt();
    final rawExtras = json['extraSlots'];
    final extras = (rawExtras is List)
        ? rawExtras.whereType<Map>().map((e) => CourseTimeSlot.fromJson(Map<String, dynamic>.from(e))).toList()
        : <CourseTimeSlot>[];
    return CourseInstance(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Kurzus',
      day: (json['day'] as num?)?.toInt() ?? -1,
      start: (sH != null && sM != null) ? TimeOfDay(hour: sH, minute: sM) : null,
      end: (eH != null && eM != null) ? TimeOfDay(hour: eH, minute: eM) : null,
      room: json['room']?.toString() ?? 'Nincs terem',
      tutor: json['tutor']?.toString() ?? 'Ismeretlen',
      slots: json['slots']?.toString() ?? '--',
      isMandatory: json['isMandatory'] != false,
      isAlternate: json['isAlternate'] == true,
      groupKey: json['groupKey']?.toString() ?? 'default',
      language: json['language']?.toString() ?? 'Magyar',
      isSigned: json['isSigned'] == true,
      isOnWaitingList: json['isOnWaitingList'] == true,
      requirementNote: json['requirementNote']?.toString(),
      extraSlots: extras,
    );
  }
}

class SubjectData {
  final String id;
  final String code;
  final String name;
  final int credits;
  final int semester; // Ajánlott tantervi félév
  final String requirementType;
  final String subjectType; // Kötelező törzsanyag, Kötelezően választható, Szabadon választható
  final bool isRequired;
  final bool isRegistered;
  final bool isCompleted;
  final bool hasFailedBefore;
  final List<String> prerequisites;
  final bool arePrerequisitesMet;
  final List<CourseInstance> courses;
  final String neptunSubjectId;
  final String neptunTermId;
  final String curriculumTemplateId;
  final String curriculumTemplateLineId;
  final String curriculumTemplateName;
  final bool isInProgress;
  final bool isWaiting;
  final int timesTaken;
  final int? grade;
  final String statusLabel;
  final List<String> statusReasons;
  final bool coursesLoaded;
  final bool isExplicitSemester;

  const SubjectData({
    required this.id,
    required this.code,
    required this.name,
    required this.credits,
    required this.semester,
    required this.requirementType,
    required this.subjectType,
    required this.isRequired,
    this.isRegistered = false,
    this.isCompleted = false,
    this.hasFailedBefore = false,
    this.prerequisites = const [],
    this.arePrerequisitesMet = true,
    required this.courses,
    this.neptunSubjectId = '',
    this.neptunTermId = '',
    this.curriculumTemplateId = '',
    this.curriculumTemplateLineId = '',
    this.curriculumTemplateName = '',
    this.isInProgress = false,
    this.isWaiting = false,
    this.timesTaken = 1,
    this.grade,
    this.statusLabel = '',
    this.statusReasons = const [],
    this.coursesLoaded = false,
    this.isExplicitSemester = false,
  });

  SubjectData copyWith({
    List<CourseInstance>? courses,
    bool? coursesLoaded,
  }) {
    return SubjectData(
      id: id,
      code: code,
      name: name,
      credits: credits,
      semester: semester,
      requirementType: requirementType,
      subjectType: subjectType,
      isRequired: isRequired,
      isRegistered: isRegistered,
      isCompleted: isCompleted,
      hasFailedBefore: hasFailedBefore,
      prerequisites: prerequisites,
      arePrerequisitesMet: arePrerequisitesMet,
      courses: courses ?? this.courses,
      neptunSubjectId: neptunSubjectId,
      neptunTermId: neptunTermId,
      curriculumTemplateId: curriculumTemplateId,
      curriculumTemplateLineId: curriculumTemplateLineId,
      curriculumTemplateName: curriculumTemplateName,
      isInProgress: isInProgress,
      isWaiting: isWaiting,
      timesTaken: timesTaken,
      grade: grade,
      statusLabel: statusLabel,
      statusReasons: statusReasons,
      coursesLoaded: coursesLoaded ?? this.coursesLoaded,
      isExplicitSemester: isExplicitSemester,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'credits': credits,
        'semester': semester,
        'requirementType': requirementType,
        'subjectType': subjectType,
        'isRequired': isRequired,
        'isRegistered': isRegistered,
        'isCompleted': isCompleted,
        'hasFailedBefore': hasFailedBefore,
        'prerequisites': prerequisites,
        'arePrerequisitesMet': arePrerequisitesMet,
        'courses': courses.map((c) => c.toJson()).toList(),
        'neptunSubjectId': neptunSubjectId,
        'neptunTermId': neptunTermId,
        'curriculumTemplateId': curriculumTemplateId,
        'curriculumTemplateLineId': curriculumTemplateLineId,
        'curriculumTemplateName': curriculumTemplateName,
        'isInProgress': isInProgress,
        'isWaiting': isWaiting,
        'timesTaken': timesTaken,
        'grade': grade,
        'statusLabel': statusLabel,
        'statusReasons': statusReasons,
        'coursesLoaded': coursesLoaded,
        'isExplicitSemester': isExplicitSemester,
      };

  factory SubjectData.fromJson(Map<String, dynamic> json) {
    final rawCourses = json['courses'];
    final coursesList = (rawCourses is List)
        ? rawCourses
            .whereType<Map>()
            .map((c) => CourseInstance.fromJson(Map<String, dynamic>.from(c)))
            .toList()
        : <CourseInstance>[];
    final rawPrereqs = json['prerequisites'];
    final prereqList = (rawPrereqs is List)
        ? rawPrereqs.map((e) => e.toString()).toList()
        : <String>[];
    final rawReasons = json['statusReasons'];
    final reasonsList = (rawReasons is List)
        ? rawReasons.map((e) => e.toString()).toList()
        : <String>[];
    return SubjectData(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Ismeretlen tárgy',
      credits: (json['credits'] as num?)?.toInt() ?? 0,
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      requirementType: json['requirementType']?.toString() ?? 'Évközi jegy',
      subjectType: json['subjectType']?.toString() ?? 'Kötelező törzsanyag',
      isRequired: json['isRequired'] != false,
      isRegistered: json['isRegistered'] == true,
      isCompleted: json['isCompleted'] == true,
      hasFailedBefore: json['hasFailedBefore'] == true,
      prerequisites: prereqList,
      arePrerequisitesMet: json['arePrerequisitesMet'] != false,
      courses: coursesList,
      neptunSubjectId: json['neptunSubjectId']?.toString() ?? '',
      neptunTermId: json['neptunTermId']?.toString() ?? '',
      curriculumTemplateId: json['curriculumTemplateId']?.toString() ?? '',
      curriculumTemplateLineId: json['curriculumTemplateLineId']?.toString() ?? '',
      curriculumTemplateName: json['curriculumTemplateName']?.toString() ?? '',
      isInProgress: json['isInProgress'] == true,
      isWaiting: json['isWaiting'] == true,
      timesTaken: (json['timesTaken'] as num?)?.toInt() ?? 1,
      grade: (json['grade'] as num?)?.toInt(),
      statusLabel: json['statusLabel']?.toString() ?? '',
      statusReasons: reasonsList,
      coursesLoaded: json['coursesLoaded'] == true,
      isExplicitSemester: json['isExplicitSemester'] == true,
    );
  }
}

/// Az aktív félév és képzési előrehaladás összegzett Neptun pillanatképe.
class ActiveTermSnapshot {
  final String termGuid;
  final String termName;
  final int? numericTermId;
  final String termDataStatus;
  final String financialStatus;
  final int registeredSubjectCount;
  final int registeredCreditSum;
  final int completedTermCredits;
  final int overallCompletedCredits;
  final int overallRequiredCredits;
  final bool isClosed;
  final int syncTimeMs;

  const ActiveTermSnapshot({
    this.termGuid = '',
    this.termName = '',
    this.numericTermId,
    this.termDataStatus = '',
    this.financialStatus = '',
    this.registeredSubjectCount = 0,
    this.registeredCreditSum = 0,
    this.completedTermCredits = 0,
    this.overallCompletedCredits = 0,
    this.overallRequiredCredits = 0,
    this.isClosed = false,
    this.syncTimeMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'termGuid': termGuid,
        'termName': termName,
        'numericTermId': numericTermId,
        'termDataStatus': termDataStatus,
        'financialStatus': financialStatus,
        'registeredSubjectCount': registeredSubjectCount,
        'registeredCreditSum': registeredCreditSum,
        'completedTermCredits': completedTermCredits,
        'overallCompletedCredits': overallCompletedCredits,
        'overallRequiredCredits': overallRequiredCredits,
        'isClosed': isClosed,
        'syncTimeMs': syncTimeMs,
      };

  factory ActiveTermSnapshot.fromJson(Map<String, dynamic> json) {
    return ActiveTermSnapshot(
      termGuid: json['termGuid']?.toString() ?? '',
      termName: json['termName']?.toString() ?? '',
      numericTermId: (json['numericTermId'] as num?)?.toInt(),
      termDataStatus: json['termDataStatus']?.toString() ?? '',
      financialStatus: json['financialStatus']?.toString() ?? '',
      registeredSubjectCount: (json['registeredSubjectCount'] as num?)?.toInt() ?? 0,
      registeredCreditSum: (json['registeredCreditSum'] as num?)?.toInt() ?? 0,
      completedTermCredits: (json['completedTermCredits'] as num?)?.toInt() ?? 0,
      overallCompletedCredits: (json['overallCompletedCredits'] as num?)?.toInt() ?? 0,
      overallRequiredCredits: (json['overallRequiredCredits'] as num?)?.toInt() ?? 0,
      isClosed: json['isClosed'] == true,
      syncTimeMs: (json['syncTimeMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class PlannerCustomGhostBlock {
  final String id;
  final String title;
  final String room;
  final int day; // 0..4
  final int startMinutes;
  final int endMinutes;
  final CustomLoopType loopType;

  const PlannerCustomGhostBlock({
    required this.id,
    required this.title,
    required this.room,
    required this.day,
    required this.startMinutes,
    required this.endMinutes,
    required this.loopType,
  });

  String formatTimeRange() {
    final sh = (startMinutes ~/ 60).toString().padLeft(2, '0');
    final sm = (startMinutes % 60).toString().padLeft(2, '0');
    final eh = (endMinutes ~/ 60).toString().padLeft(2, '0');
    final em = (endMinutes % 60).toString().padLeft(2, '0');
    return '$sh:$sm - $eh:$em';
  }

  static List<PlannerCustomGhostBlock> loadFromCustomSchedule() {
    final events = CustomScheduleService.getAllEvents();
    final blocks = <PlannerCustomGhostBlock>[];
    for (final ev in events) {
      final dayIdx = ev.weekday - 1;
      if (dayIdx < 0 || dayIdx > 4) continue; // Mon-Fri grid
      final sMin = ev.startHour * 60 + ev.startMinute;
      var eMin = ev.endHour * 60 + ev.endMinute;
      if (eMin <= sMin) eMin = sMin + 45;
      blocks.add(PlannerCustomGhostBlock(
        id: ev.id,
        title: ev.emojiIcon.trim().isNotEmpty ? '${ev.emojiIcon.trim()} ${ev.title}' : ev.title,
        room: ev.location.trim().isNotEmpty ? ev.location.trim() : 'Saját óra',
        day: dayIdx,
        startMinutes: sMin,
        endMinutes: eMin,
        loopType: ev.loopType,
      ));
    }
    return blocks;
  }

  bool overlapsCourse(CourseInstance c) {
    if (!c.hasTimetable) return false;
    return c.overlapsSlot(day, startMinutes, endMinutes);
  }
}

class PlannerDraftPlan {
  String id;
  String name;
  Set<String> selectedCourseIds;
  Map<String, String> subjectStatusOverrides;
  int updatedAtMs;

  PlannerDraftPlan({
    required this.id,
    required this.name,
    required this.selectedCourseIds,
    Map<String, String>? subjectStatusOverrides,
    required this.updatedAtMs,
  }) : subjectStatusOverrides = subjectStatusOverrides ?? <String, String>{};

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'selectedCourseIds': selectedCourseIds.toList(),
        'subjectStatusOverrides': subjectStatusOverrides,
        'updatedAtMs': updatedAtMs,
      };

  factory PlannerDraftPlan.fromJson(Map<String, dynamic> json) {
    final rawIds = json['selectedCourseIds'];
    final ids = (rawIds is List) ? rawIds.map((e) => e.toString()).toSet() : <String>{};
    final rawOv = json['subjectStatusOverrides'];
    final overrides = <String, String>{};
    if (rawOv is Map) {
      rawOv.forEach((k, v) {
        if (v != null) overrides[k.toString()] = v.toString();
      });
    }
    return PlannerDraftPlan(
      id: json['id']?.toString() ?? 'plan_a',
      name: json['name']?.toString() ?? 'Terv A',
      selectedCourseIds: ids,
      subjectStatusOverrides: overrides,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class PlannerDraftState {
  final List<PlannerDraftPlan> plans;
  final String activePlanId;
  final int? customCurrentSemester;
  final int? customCreditGoal;

  const PlannerDraftState({
    required this.plans,
    required this.activePlanId,
    this.customCurrentSemester,
    this.customCreditGoal,
  });
}

class PlannerDraftStore {
  static String _scopeKey({String? termId}) {
    final inst = (storage.DataCache.getInstituteUrl() ?? 'default').trim().toLowerCase();
    final user = (storage.DataCache.getUsername() ?? 'anon').trim().toUpperCase();
    final term = (termId ?? storage.DataCache.getSelectedTermId() ?? 'current').trim();
    return '$inst|$user|$term';
  }

  static PlannerDraftState loadState({Set<String>? defaultSelection, String? termId}) {
    final scope = _scopeKey(termId: termId);
    final raw = storage.DataCache.getCachedRegPlannerDraftsRaw();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = conv.jsonDecode(raw);
        if (decoded is Map && decoded[scope] is Map) {
          final bucket = Map<String, dynamic>.from(decoded[scope] as Map);
          final rawPlans = bucket['plans'];
          if (rawPlans is List && rawPlans.isNotEmpty) {
            final parsed = rawPlans
                .whereType<Map>()
                .map((p) => PlannerDraftPlan.fromJson(Map<String, dynamic>.from(p)))
                .toList();
            if (parsed.isNotEmpty) {
              final activeId = bucket['activePlanId']?.toString() ?? parsed.first.id;
              return PlannerDraftState(
                plans: parsed,
                activePlanId: parsed.any((p) => p.id == activeId) ? activeId : parsed.first.id,
                customCurrentSemester: (bucket['customCurrentSemester'] as num?)?.toInt(),
                customCreditGoal: (bucket['customCreditGoal'] as num?)?.toInt(),
              );
            }
          }
        }
      } catch (_) {}
    }

    final initialPlan = PlannerDraftPlan(
      id: 'plan_a',
      name: 'Terv A',
      selectedCourseIds: defaultSelection != null ? Set<String>.from(defaultSelection) : <String>{},
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    return PlannerDraftState(plans: [initialPlan], activePlanId: 'plan_a');
  }

  static Future<void> saveState(
    List<PlannerDraftPlan> plans,
    String activePlanId, {
    String? termId,
    int? customCurrentSemester,
    int? customCreditGoal,
  }) async {
    final scope = _scopeKey(termId: termId);
    final rootMap = <String, dynamic>{};
    final raw = storage.DataCache.getCachedRegPlannerDraftsRaw();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = conv.jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            rootMap[k.toString()] = v;
          });
        }
      } catch (_) {}
    }

    rootMap[scope] = {
      'activePlanId': activePlanId,
      'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
      if (customCurrentSemester != null) 'customCurrentSemester': customCurrentSemester,
      if (customCreditGoal != null) 'customCreditGoal': customCreditGoal,
      'plans': plans.map((p) => p.toJson()).toList(),
    };

    if (rootMap.length > 24) {
      final sorted = rootMap.entries.toList()
        ..sort((a, b) {
          final ta = (a.value is Map) ? ((a.value['updatedAtMs'] as num?)?.toInt() ?? 0) : 0;
          final tb = (b.value is Map) ? ((b.value['updatedAtMs'] as num?)?.toInt() ?? 0) : 0;
          return tb.compareTo(ta);
        });
      rootMap
        ..clear()
        ..addEntries(sorted.take(20));
    }

    await storage.DataCache.setCachedRegPlannerDraftsRaw(conv.jsonEncode(rootMap));
  }

  /// Kiválasztott egyetemi tervezői kurzusok exportálása helyi egyéni órákként (előnézet az Órarendbe).
  static Future<int> exportCoursesToCustomSchedule(List<SubjectData> subjects, Set<String> selectedIds) async {
    final weekMonday = CustomScheduleService.getMondayForWeekOffset(1);
    final studyWeek = CustomScheduleService.calcStudyWeekForOffset(1);
    final existing = CustomScheduleService.getAllEvents();
    existing.removeWhere((e) => e.id.startsWith('planner_'));

    int addedCount = 0;
    for (final s in subjects) {
      for (final c in s.courses) {
        if (!selectedIds.contains(c.id) || !c.hasTimetable) continue;
        final slots = c.effectiveSlots;
        for (int i = 0; i < slots.length; i++) {
          final slot = slots[i];
          existing.add(CustomCalendarEvent(
            id: i == 0 ? 'planner_${c.id}' : 'planner_${c.id}_$i',
            title: '${s.name} (${c.type})',
            location: slot.room.isNotEmpty ? slot.room : c.room,
            note: '${c.tutor} • Tervező előnézet',
            emojiIcon: '🎯',
            categoryLabel: 'Tervezett',
            weekday: slot.day + 1,
            startHour: slot.start.hour,
            startMinute: slot.start.minute,
            endHour: slot.end.hour,
            endMinute: slot.end.minute,
            loopType: CustomLoopType.weekly,
            startStudyWeek: studyWeek,
            startWeekMondayEpoch: weekMonday.millisecondsSinceEpoch,
          ));
          addedCount++;
        }
      }
    }
    await CustomScheduleService.saveAllEvents(existing);
    return addedCount;
  }
}

class PlannerSolverPreferences {
  final bool avoidFriday;
  final bool avoidEarlyMorning; // < 09:00
  final bool minimizeGaps;
  final bool skipFullCourses;
  final bool respectCustomEvents;

  const PlannerSolverPreferences({
    this.avoidFriday = false,
    this.avoidEarlyMorning = false,
    this.minimizeGaps = true,
    this.skipFullCourses = true,
    this.respectCustomEvents = true,
  });
}

class PlannerGeneratedSolution {
  final Set<String> selectedCourseIds;
  final List<CourseInstance> courses;
  final int totalCredits;
  final List<int> freeWeekdays;
  final int totalGapMinutes;
  final int earliestStartMinutes;
  final int score;

  const PlannerGeneratedSolution({
    required this.selectedCourseIds,
    required this.courses,
    required this.totalCredits,
    required this.freeWeekdays,
    required this.totalGapMinutes,
    required this.earliestStartMinutes,
    required this.score,
  });
}

class _GroupOptionBucket {
  final SubjectData subject;
  final String groupKey;
  final List<CourseInstance> options;

  const _GroupOptionBucket({
    required this.subject,
    required this.groupKey,
    required this.options,
  });
}

class SubjectPlannerSolver {
  static const int _maxNodes = 25000;
  static const int _maxRawSolutions = 80;

  static List<PlannerGeneratedSolution> solve({
    required List<SubjectData> targetSubjects,
    required List<PlannerCustomGhostBlock> customBlocks,
    required PlannerSolverPreferences prefs,
    int maxResults = 5,
  }) {
    if (targetSubjects.isEmpty) return [];

    // Különválasztjuk a kötelező kurzuscsoportokat tárgyanként (groupKey)
    final buckets = <_GroupOptionBucket>[];
    int totalCredits = 0;

    for (final s in targetSubjects) {
      if (s.courses.isEmpty) continue;
      totalCredits += s.credits;

      // Vizsgakurzust ne vegyük kötelezőnek, ha van normál kurzus is a tárgyhoz
      final nonExamCourses = s.courses
          .where((c) => !c.type.toLowerCase().contains('vizsgakurzus'))
          .toList();
      final sourceCourses = nonExamCourses.isNotEmpty ? nonExamCourses : s.courses;

      final grouped = <String, List<CourseInstance>>{};
      for (final c in sourceCourses) {
        if (prefs.skipFullCourses && c.isFull) continue;
        if (prefs.respectCustomEvents && customBlocks.any((b) => b.overlapsCourse(c))) {
          continue;
        }
        grouped.putIfAbsent(c.groupKey, () => []).add(c);
      }

      // Ha egy tárgy csoportjának minden kurzusa tiltásra került (pl. tele van vagy egyéni órával ütközik),
      // nem tudunk érvényes teljes megoldást adni ezzel a korláttal.
      final origGroupCount = sourceCourses.map((c) => c.groupKey).toSet().length;
      if (grouped.length < origGroupCount) {
        return [];
      }

      grouped.forEach((groupKey, list) {
        list.sort((a, b) => _singleCoursePenalty(a, prefs).compareTo(_singleCoursePenalty(b, prefs)));
        buckets.add(_GroupOptionBucket(subject: s, groupKey: groupKey, options: list));
      });
    }

    if (buckets.isEmpty) return [];
    // Fail-fast: kevesebb opciós csoportokkal kezdünk
    buckets.sort((a, b) => a.options.length.compareTo(b.options.length));

    final chosen = <CourseInstance>[];
    final solutions = <PlannerGeneratedSolution>[];
    int visitedNodes = 0;

    bool collidesWithChosen(CourseInstance candidate) {
      if (!candidate.hasTimetable) return false;
      for (final existing in chosen) {
        if (candidate.overlapsWith(existing)) {
          return true;
        }
      }
      return false;
    }

    void backtrack(int idx) {
      if (visitedNodes >= _maxNodes || solutions.length >= _maxRawSolutions) return;
      visitedNodes++;

      if (idx == buckets.length) {
        solutions.add(_evaluateSolution(chosen, totalCredits, customBlocks, prefs));
        return;
      }

      final bucket = buckets[idx];
      for (final opt in bucket.options) {
        if (collidesWithChosen(opt)) continue;
        chosen.add(opt);
        backtrack(idx + 1);
        chosen.removeLast();
        if (visitedNodes >= _maxNodes || solutions.length >= _maxRawSolutions) return;
      }
    }

    backtrack(0);
    if (solutions.isEmpty) return [];

    solutions.sort((a, b) => a.score.compareTo(b.score));

    // Változatos megoldások kiválasztása
    final diverse = <PlannerGeneratedSolution>[];
    final seenSignatures = <String>{};
    for (final sol in solutions) {
      final sig = (sol.selectedCourseIds.toList()..sort()).join(',');
      if (seenSignatures.add(sig)) {
        diverse.add(sol);
        if (diverse.length >= maxResults) break;
      }
    }
    return diverse;
  }

  static int _singleCoursePenalty(CourseInstance c, PlannerSolverPreferences prefs) {
    int p = 0;
    for (final s in c.effectiveSlots) {
      if (prefs.avoidFriday && s.day == 4) p += 100;
      if (prefs.avoidEarlyMorning && s.startMinutes < 9 * 60) p += 60;
    }
    return p;
  }

  static PlannerGeneratedSolution _evaluateSolution(
    List<CourseInstance> chosen,
    int totalCredits,
    List<PlannerCustomGhostBlock> customBlocks,
    PlannerSolverPreferences prefs,
  ) {
    int score = 0;
    final usedDays = <int>{};
    final dayIntervals = <int, List<({int start, int end})>>{};
    int earliest = 24 * 60;

    for (final c in chosen) {
      for (final s in c.effectiveSlots) {
        usedDays.add(s.day);
        earliest = min(earliest, s.startMinutes);
        dayIntervals.putIfAbsent(s.day, () => []).add((start: s.startMinutes, end: s.endMinutes));
        if (prefs.avoidFriday && s.day == 4) score += 500;
        if (prefs.avoidEarlyMorning && s.startMinutes < 9 * 60) score += 250;
      }
    }

    int gapMinutes = 0;
    dayIntervals.forEach((day, list) {
      if (list.length <= 1) return;
      list.sort((a, b) => a.start.compareTo(b.start));
      for (int i = 1; i < list.length; i++) {
        final gap = list[i].start - list[i - 1].end;
        if (gap > 0) gapMinutes += gap;
      }
    });

    if (prefs.minimizeGaps) {
      score += gapMinutes;
    }

    // Szabad hétköznapok bónusza
    final freeDays = <int>[];
    for (int d = 0; d < 5; d++) {
      final hasCustom = prefs.respectCustomEvents && customBlocks.any((b) => b.day == d);
      if (!usedDays.contains(d) && !hasCustom) {
        freeDays.add(d);
      }
    }
    score -= freeDays.length * 120;

    return PlannerGeneratedSolution(
      selectedCourseIds: chosen.map((c) => c.id).toSet(),
      courses: List<CourseInstance>.from(chosen),
      totalCredits: totalCredits,
      freeWeekdays: freeDays,
      totalGapMinutes: gapMinutes,
      earliestStartMinutes: earliest >= 24 * 60 ? 8 * 60 : earliest,
      score: score,
    );
  }
}

/// Segítő a Neptun féléves tantárgylistából és heti naptárból származó élő adatok összefésüléséhez
class PlannerLiveMergeHelper {
  static int detectCurrentSemester(api.CreditProgressModel? progress, int maxSem) {
    if (progress == null || progress.requiredCredit <= 0) return 3;
    final upper = max(1, maxSem);
    final raw = (progress.completedCredit / 30.0).floor() + 1;
    return raw.clamp(1, upper).toInt();
  }
}
