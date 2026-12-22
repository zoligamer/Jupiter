import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../API/api_coms.dart' as api;
import '../Models/subject_registration_models.dart';
import '../Pages/main_page.dart';
import '../Widgets/subject_solver_sheet.dart';
import '../colors.dart';
import '../haptics.dart';
import '../storage.dart' as storage;

export '../Models/subject_registration_models.dart'
    show CourseInstance, SubjectData, SubjectClassification, SubjectFilterCategory;

class _CourseLayoutItem {
  final CourseInstance? course;
  final SubjectData? subject;
  final CourseTimeSlot? slot;
  final PlannerCustomGhostBlock? customGhost;
  int columnIndex = 0;
  int totalColumns = 1;

  _CourseLayoutItem.course(this.course, this.subject, this.slot) : customGhost = null;
  _CourseLayoutItem.custom(this.customGhost)
      : course = null,
        subject = null,
        slot = null;

  bool get isCustom => customGhost != null;
  int get startMinutes => customGhost != null ? customGhost!.startMinutes : slot!.startMinutes;
  int get endMinutes => customGhost != null ? customGhost!.endMinutes : slot!.endMinutes;
  int get durationMinutes => endMinutes - startMinutes;
}

class SubjectRegistrationPage extends StatefulWidget {
  const SubjectRegistrationPage({super.key});

  @override
  State<SubjectRegistrationPage> createState() => _SubjectRegistrationPageState();
}

class _SubjectRegistrationPageState extends State<SubjectRegistrationPage> {
  static const int _startHour = 6;
  static const int _endHour = 22;
  static const double _hourHeight = 56.0;

  int _studentCurrentSemester = 1;
  int? _customCurrentSemester;
  int? _customCreditGoal;
  int _maxCatalogSemester = 1;

  // Nézetváltók
  bool _isListView = true;
  bool _isWeekView = true;
  bool _isExclusiveFullscreen = false;
  bool _showCustomSchedule = true;
  bool _isLoadingLive = false;
  bool _isLiveNeptunMode = false;
  String _dataSourceLabel = 'Kattints a betöltéshez';
  ActiveTermSnapshot? _activeTermSnapshot;

  int _selectedDayIndex = 0;
  int? _filterSemester; // null = Összes félév
  SubjectFilterCategory _filterCategory = SubjectFilterCategory.all;
  String _searchQuery = '';
  String _selectedSubjectType = 'Összes';

  List<PlannerDraftPlan> _plans = [];
  String _activePlanId = 'plan_a';
  final Set<String> _expandedSubjectIds = {};
  final Set<String> _loadingCourseSubjectIds = {};

  List<SubjectData> _subjects = [];
  List<PlannerCustomGhostBlock> _customGhostBlocks = [];

  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _headerHorizontalController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  int get _effectiveCurrentSemester =>
      (_customCurrentSemester ?? _studentCurrentSemester).clamp(1, _maxCurriculumSemester);

  PlannerDraftPlan get _activePlan {
    for (final p in _plans) {
      if (p.id == _activePlanId) return p;
    }
    return _plans.first;
  }

  Set<String> get _selectedCourseIds => _activePlan.selectedCourseIds;

  @override
  void initState() {
    super.initState();
    _customGhostBlocks = PlannerCustomGhostBlock.loadFromCustomSchedule();
    _plans = [
      PlannerDraftPlan(
        id: 'plan_a',
        name: 'Terv A',
        selectedCourseIds: <String>{},
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    _loadInitialCatalogOnModuleOpen();
    _horizontalScrollController.addListener(_syncHeaderHorizontalScroll);
  }

  void _syncHeaderHorizontalScroll() {
    if (_headerHorizontalController.hasClients &&
        _headerHorizontalController.offset != _horizontalScrollController.offset) {
      _headerHorizontalController.jumpTo(_horizontalScrollController.offset);
    }
  }

  @override
  void dispose() {
    if (_isExclusiveFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _horizontalScrollController.removeListener(_syncHeaderHorizontalScroll);
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    _headerHorizontalController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// A modul megnyitásakor először helyi gyorsítótárból tölt (nincs felesleges háttér-frissítés),
  /// és csak akkor kérdez le hálózatról, ha még nincs helyi adat vagy a user szinkronizálást nyom.
  Future<void> _loadInitialCatalogOnModuleOpen() async {
    _restoreSavedPlans();
    final cachedCat = api.SubjectRegistrationRequest.getCachedCatalog();
    if (cachedCat != null && cachedCat.rawSubjects.isNotEmpty) {
      setState(() {
        _applyCatalogResult(cachedCat);
      });
      await _persistPlans();
      return;
    }

    // Ha még nincs helyi tárgy-katalógus és online élő fiók van, töltsük be első kattintásra
    final isDemo = storage.DataCache.getIsDemoAccount() ?? false;
    final isIcs = storage.DataCache.getHasICSFile() ?? false;
    if (!isDemo && !isIcs && mounted) {
      await storage.DataCache.checkAndRefreshNetwork();
      if (storage.DataCache.getHasNetwork() && !storage.DataCache.getDataSavingMode() && mounted) {
        await _refreshFromNeptun(manual: false);
      }
    }
  }

  static const Set<String> _legacyDemoCourseIds = {
    'c-201',
    'c-202',
    'c-202b',
    'c-301',
    'c-302',
    'c-302b',
    'c-ed-1',
    'c-ed-1b',
    'c-ed-2',
    'c-ed-2b',
    'c-szd-elm',
    'c-szd-t1',
    'c-szd-t2',
    'c-jarmu-1',
    'c-jarmu-2',
  };

  void _applyCatalogResult(api.SubjectRegistrationCatalogResult result) {
    final parsed = result.rawSubjects.map((m) => SubjectData.fromJson(m)).toList();
    if (parsed.isEmpty) return;

    parsed.sort((a, b) => b.credits.compareTo(a.credits));
    _subjects = parsed;
    _studentCurrentSemester = result.estimatedCurrentSemester;
    _maxCatalogSemester = max(result.maxCurriculumSemester, _studentCurrentSemester);
    _isLiveNeptunMode = result.isLiveNeptunData;
    _dataSourceLabel = result.sourceLabel;
    _activeTermSnapshot = result.activeTermMeta.isNotEmpty
        ? ActiveTermSnapshot.fromJson(result.activeTermMeta)
        : null;

    // Korábbi hibás demó ID-k eltávolítása a tervekből
    final validCourseIds = <String>{};
    for (final s in _subjects) {
      for (final c in s.courses) {
        validCourseIds.add(c.id);
      }
    }
    for (final p in _plans) {
      p.selectedCourseIds.removeWhere((id) => _legacyDemoCourseIds.contains(id));
      if (validCourseIds.isNotEmpty) {
        p.selectedCourseIds.removeWhere((id) => !validCourseIds.contains(id));
      }
    }

    // Ha az aktív terv üres, töltsük fel a valós Neptunban felvett kurzusokkal
    if (_plans.isNotEmpty && _activePlan.selectedCourseIds.isEmpty) {
      _populatePlanWithRegisteredCourses(_activePlan);
    }
  }

  void _populatePlanWithRegisteredCourses(PlannerDraftPlan plan) {
    plan.selectedCourseIds.clear();
    for (final s in _subjects) {
      if (!s.isRegistered || s.courses.isEmpty) continue;
      final signed = s.courses.where((c) => c.isSigned).toList();
      if (signed.isNotEmpty) {
        for (final c in signed) {
          plan.selectedCourseIds.add(c.id);
        }
      } else {
        final seenGroups = <String>{};
        for (final c in s.courses) {
          if (seenGroups.add(c.groupKey)) {
            plan.selectedCourseIds.add(c.id);
          }
        }
      }
    }
  }

  void _restoreSavedPlans() {
    final restored = PlannerDraftStore.loadState();
    for (final p in restored.plans) {
      p.selectedCourseIds.removeWhere((id) => _legacyDemoCourseIds.contains(id));
    }
    setState(() {
      _plans = restored.plans;
      _activePlanId = restored.activePlanId;
      _customCurrentSemester = restored.customCurrentSemester;
      _customCreditGoal = restored.customCreditGoal;
    });
  }

  Future<void> _persistPlans() async {
    _activePlan.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
    await PlannerDraftStore.saveState(
      _plans,
      _activePlanId,
      customCurrentSemester: _customCurrentSemester,
      customCreditGoal: _customCreditGoal,
    );
  }

  Future<void> _refreshFromNeptun({bool manual = true}) async {
    if (_isLoadingLive) return;
    if (storage.DataCache.getIsDemoAccount() ?? false) {
      if (manual) {
        Fluttertoast.showToast(msg: 'Demo fiókban nem érhető el valós Neptun tantárgy-katalógus.');
      }
      return;
    }
    if (storage.DataCache.getHasICSFile() ?? false) {
      if (manual) {
        Fluttertoast.showToast(msg: 'ICS naptár módban csak helyi órák állnak rendelkezésre.');
      }
      return;
    }

    await storage.DataCache.checkAndRefreshNetwork();
    if (!storage.DataCache.getHasNetwork()) {
      if (manual) {
        Fluttertoast.showToast(msg: 'Offline mód – helyi mentett adatok láthatók.');
      }
      return;
    }

    if (mounted) setState(() => _isLoadingLive = true);
    try {
      final res = await api.SubjectRegistrationRequest.fetchPlannerCatalog(manual: manual);
      if (!mounted) return;
      if (res != null && res.rawSubjects.isNotEmpty) {
        setState(() {
          _applyCatalogResult(res);
          _customGhostBlocks = PlannerCustomGhostBlock.loadFromCustomSchedule();
        });
        await _persistPlans();
        if (manual) {
          final regCnt = _activeTermSnapshot?.registeredSubjectCount ??
              _subjects.where((s) => s.isRegistered).length;
          Fluttertoast.showToast(
            msg: 'Szinkronizálva: ${_subjects.length} tárgy ($regCnt aktív felvett)',
          );
        }
      } else if (manual) {
        Fluttertoast.showToast(msg: 'Nem sikerült betölteni a tantárgylistát a Neptunból.');
      }
    } finally {
      if (mounted) setState(() => _isLoadingLive = false);
    }
  }

  Future<void> _loadCoursesForSubjectOnClick(SubjectData subject, {bool force = false}) async {
    if (!force && subject.coursesLoaded) return;
    if (subject.neptunSubjectId.isEmpty) return;
    if (_loadingCourseSubjectIds.contains(subject.id)) return;
    if (storage.DataCache.getIsDemoAccount() ?? false) return;
    if (storage.DataCache.getHasICSFile() ?? false) return;

    await storage.DataCache.checkAndRefreshNetwork();
    if (!storage.DataCache.getHasNetwork()) return;

    if (mounted) setState(() => _loadingCourseSubjectIds.add(subject.id));
    try {
      final rawCourses = await api.SubjectRegistrationRequest.fetchSubjectCoursesRaw(
        subjectCode: subject.code,
        neptunSubjectId: subject.neptunSubjectId,
        termGuid: subject.neptunTermId.isNotEmpty
            ? subject.neptunTermId
            : (_activeTermSnapshot?.termGuid ?? ''),
        curriculumTemplateId: subject.curriculumTemplateId,
        curriculumTemplateLineId: subject.curriculumTemplateLineId,
      );
      if (!mounted || rawCourses == null) return;
      await api.SubjectRegistrationRequest.persistSubjectCoursesToCache(subject.id, rawCourses);
      _applyHydratedCoursesToSubject(subject, rawCourses);
      await _persistPlans();
    } finally {
      if (mounted) setState(() => _loadingCourseSubjectIds.remove(subject.id));
    }
  }

  void _applyHydratedCoursesToSubject(SubjectData subject, List<Map<String, dynamic>> rawCourses) {
    final parsed = rawCourses.map((m) => CourseInstance.fromJson(m)).toList();
    // Megőrizzük a korábbi kiválasztott vagy Neptunban felvett kurzusok ID-ját kód alapján is
    final prevSignedCodes = subject.courses
        .where((c) => c.isSigned)
        .map((c) => c.code.toUpperCase())
        .toSet();
    final prevSelectedCodesByPlan = <String, Set<String>>{};
    for (final p in _plans) {
      final codes = <String>{};
      for (final oldC in subject.courses) {
        if (p.selectedCourseIds.contains(oldC.id)) {
          codes.add(oldC.code.toUpperCase());
        }
      }
      prevSelectedCodesByPlan[p.id] = codes;
    }

    final mergedParsed = parsed.map((c) {
      final codeUpper = c.code.toUpperCase();
      final keepSigned = c.isSigned || prevSignedCodes.contains(codeUpper);
      return CourseInstance(
        id: c.id,
        code: c.code,
        type: c.type,
        day: c.day,
        start: c.start,
        end: c.end,
        room: c.room,
        tutor: c.tutor,
        slots: c.slots,
        isMandatory: c.isMandatory,
        isAlternate: !keepSigned && c.isAlternate,
        groupKey: c.groupKey,
        language: c.language,
        isSigned: keepSigned,
        isOnWaitingList: c.isOnWaitingList,
        requirementNote: c.requirementNote,
        extraSlots: c.extraSlots,
      );
    }).toList();

    for (final p in _plans) {
      final codes = prevSelectedCodesByPlan[p.id] ?? {};
      for (final oldC in subject.courses) {
        p.selectedCourseIds.remove(oldC.id);
      }
      for (final newC in mergedParsed) {
        if (codes.contains(newC.code.toUpperCase()) || (p.id == _activePlanId && codes.isEmpty && newC.isSigned)) {
          p.selectedCourseIds.add(newC.id);
        }
      }
    }

    final idx = _subjects.indexWhere((s) => s.id == subject.id);
    if (idx >= 0) {
      setState(() {
        _subjects[idx] = subject.copyWith(
          courses: mergedParsed.isNotEmpty ? mergedParsed : subject.courses,
          coursesLoaded: true,
        );
      });
    }
  }

  Future<List<SubjectData>> _loadMissingCoursesBatch(List<SubjectData> targets) async {
    await storage.DataCache.checkAndRefreshNetwork();
    if (!storage.DataCache.getHasNetwork()) return _subjects;
    const chunkSize = 4;
    for (int i = 0; i < targets.length; i += chunkSize) {
      final chunk = targets.skip(i).take(chunkSize).toList();
      await Future.wait(chunk.map((subj) => _loadCoursesForSubjectOnClick(subj)));
    }
    return _subjects;
  }

  void _toggleExclusiveFullscreen() {
    AppHaptics.mediumImpact();
    setState(() {
      _isExclusiveFullscreen = !_isExclusiveFullscreen;
    });
    if (_isExclusiveFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      Fluttertoast.showToast(
        msg: "⛶ Exkluzív teljes képernyő aktív (érintsd meg a sávokhoz)",
        toastLength: Toast.LENGTH_SHORT,
      );
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  String? _statusOverrideFor(SubjectData s) {
    final k = s.code.trim().toUpperCase();
    return _activePlan.subjectStatusOverrides[k] ?? _activePlan.subjectStatusOverrides[s.id];
  }

  Future<void> _setSubjectOverride(SubjectData s, String? value) async {
    final k = s.code.trim().toUpperCase();
    setState(() {
      if (value == null || value.isEmpty) {
        _activePlan.subjectStatusOverrides.remove(k);
        _activePlan.subjectStatusOverrides.remove(s.id);
      } else {
        _activePlan.subjectStatusOverrides[k] = value;
      }
    });
    await _persistPlans();
  }

  int? _effectiveGrade(SubjectData s) {
    final ov = _statusOverrideFor(s);
    if (ov != null) {
      if (ov.startsWith('grade_')) {
        return int.tryParse(ov.substring(6));
      }
      if (ov == 'failed') return 1;
      if (ov == 'completed' || ov == 'dropped') return null;
    }
    return s.grade;
  }

  bool _effectiveCompleted(SubjectData s) {
    final ov = _statusOverrideFor(s);
    if (ov != null) {
      if (ov == 'completed') return true;
      if (ov.startsWith('grade_')) {
        final g = int.tryParse(ov.substring(6)) ?? 0;
        return g >= 2;
      }
      if (ov == 'failed' || ov == 'dropped' || ov == 'active') return false;
    }
    return s.isCompleted;
  }

  bool _effectiveFailed(SubjectData s) {
    final ov = _statusOverrideFor(s);
    if (ov != null) {
      if (ov == 'failed' || ov == 'grade_1') return true;
      if (ov == 'completed' || ov == 'active') return false;
      if (ov.startsWith('grade_')) {
        final g = int.tryParse(ov.substring(6)) ?? 0;
        return g == 1;
      }
    }
    return s.hasFailedBefore;
  }

  bool _effectiveDropped(SubjectData s) => _statusOverrideFor(s) == 'dropped';

  String _effectiveStatusLabel(SubjectData s) {
    final ov = _statusOverrideFor(s);
    if (ov != null) {
      switch (ov) {
        case 'completed':
          return 'Teljesített (felülvizsgált)';
        case 'grade_5':
          return 'Jeles (5) • tervezett';
        case 'grade_4':
          return 'Jó (4) • tervezett';
        case 'grade_3':
          return 'Közepes (3) • tervezett';
        case 'grade_2':
          return 'Elégséges (2) • tervezett';
        case 'grade_1':
        case 'failed':
          return 'Elégtelen (1) • újrafelvétel';
        case 'dropped':
          return 'Leadás / Kihagyás';
        case 'active':
          return 'Folyamatban (felülvizsgált)';
      }
    }
    if (s.statusLabel.isNotEmpty) return s.statusLabel;
    if (s.grade != null && s.grade! > 0) return 'Jegy: ${s.grade}';
    if (s.isCompleted) return 'Teljesített';
    if (s.hasFailedBefore) return s.timesTaken > 1 ? 'Újrafelvétel (${s.timesTaken}.)' : 'Korábban elmaradt / bukott';
    if (s.isRegistered) return s.timesTaken > 1 ? 'Aktív (${s.timesTaken}. felvétel)' : 'Aktív (Felvéve)';
    return 'Felvehető';
  }

  SubjectClassification _classifySubject(SubjectData s) {
    if (_effectiveCompleted(s)) {
      return SubjectClassification.completed;
    }
    if (_effectiveFailed(s) ||
        (s.semester > 0 && s.semester < _effectiveCurrentSemester && s.isRequired)) {
      return SubjectClassification.delayed;
    }
    if (s.semester == _effectiveCurrentSemester) {
      return SubjectClassification.suggested;
    }
    return SubjectClassification.future;
  }

  int get _maxCurriculumSemester {
    int maxSem = _maxCatalogSemester;
    for (final s in _subjects) {
      if (s.semester > maxSem) maxSem = s.semester;
    }
    return max(1, maxSem);
  }

  List<SubjectData> _getDelayedMandatorySubjects() {
    return _subjects.where((s) => _classifySubject(s) == SubjectClassification.delayed).toList();
  }

  List<SubjectData> _getFilteredSubjects() {
    return _subjects.where((s) {
      final classification = _classifySubject(s);
      if (_filterCategory == SubjectFilterCategory.registered && !s.isRegistered) {
        return false;
      }
      if (_filterCategory == SubjectFilterCategory.suggested && classification != SubjectClassification.suggested) {
        return false;
      }
      if (_filterCategory == SubjectFilterCategory.delayed && classification != SubjectClassification.delayed) {
        return false;
      }
      if (_filterCategory == SubjectFilterCategory.future && classification != SubjectClassification.future) {
        return false;
      }
      if (_filterCategory == SubjectFilterCategory.completed && classification != SubjectClassification.completed) {
        return false;
      }
      if (_filterSemester != null && s.semester != _filterSemester) {
        return false;
      }
      if (_selectedSubjectType == 'Mintatantervi' && s.subjectType == 'Szabadon választható') {
        return false;
      }
      if (_selectedSubjectType == 'Szabadon választható' && s.subjectType != 'Szabadon választható') {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = s.name.toLowerCase().contains(q);
        final matchCode = s.code.toLowerCase().contains(q);
        if (!matchName && !matchCode) return false;
      }
      return true;
    }).toList();
  }

  ({Set<String> courseCourseIds, Set<String> courseCustomIds}) _getCollisionReport() {
    final courseCourseIds = <String>{};
    final courseCustomIds = <String>{};
    final allSelected = <CourseInstance>[];

    for (final s in _subjects) {
      for (final c in s.courses) {
        if (_selectedCourseIds.contains(c.id) && c.hasTimetable) {
          allSelected.add(c);
        }
      }
    }

    for (int i = 0; i < allSelected.length; i++) {
      final a = allSelected[i];
      if (_showCustomSchedule) {
        for (final ghost in _customGhostBlocks) {
          if (ghost.overlapsCourse(a)) {
            courseCustomIds.add(a.id);
          }
        }
      }
      for (int j = i + 1; j < allSelected.length; j++) {
        final b = allSelected[j];
        if (a.overlapsWith(b)) {
          courseCourseIds.add(a.id);
          courseCourseIds.add(b.id);
        }
      }
    }
    return (courseCourseIds: courseCourseIds, courseCustomIds: courseCustomIds);
  }

  void _toggleCourse(CourseInstance course, SubjectData subject) {
    AppHaptics.lightImpact();
    setState(() {
      if (_selectedCourseIds.contains(course.id)) {
        _selectedCourseIds.remove(course.id);
      } else {
        for (final c in subject.courses) {
          if (c.groupKey == course.groupKey && c.id != course.id) {
            _selectedCourseIds.remove(c.id);
          }
        }
        _selectedCourseIds.add(course.id);
      }
    });
    unawaited(_persistPlans());
  }

  Future<void> _toggleEntireSubject(SubjectData subject) async {
    AppHaptics.mediumImpact();
    var current = subject;
    if (current.courses.isEmpty && !current.coursesLoaded && current.neptunSubjectId.isNotEmpty) {
      await _loadCoursesForSubjectOnClick(current);
      if (!mounted) return;
      current = _subjects.firstWhere((s) => s.id == subject.id, orElse: () => current);
    }
    final anySelected = current.courses.any((c) => _selectedCourseIds.contains(c.id));
    setState(() {
      if (anySelected) {
        for (final c in current.courses) {
          _selectedCourseIds.remove(c.id);
        }
        Fluttertoast.showToast(msg: '${current.name} eltávolítva a tervezőből');
      } else if (current.courses.isNotEmpty) {
        final nonExam = current.courses
            .where((c) => !c.type.toLowerCase().contains('vizsgakurzus'))
            .toList();
        final pool = nonExam.isNotEmpty ? nonExam : current.courses;
        final seenGroups = <String>{};
        // Előnyben részesítjük a Neptunban felvett kurzust csoportonként
        for (final c in pool) {
          if (c.isSigned && seenGroups.add(c.groupKey)) {
            _selectedCourseIds.add(c.id);
          }
        }
        for (final c in pool) {
          if (seenGroups.add(c.groupKey)) {
            _selectedCourseIds.add(c.id);
          }
        }
        Fluttertoast.showToast(msg: '${current.name} kurzusai hozzáadva a tervezőhöz');
      } else {
        Fluttertoast.showToast(msg: 'Ehhez a tárgyhoz nem érhető el kurzusadat.');
      }
    });
    unawaited(_persistPlans());
  }

  Future<void> _resetActivePlanToLiveNeptun() async {
    AppHaptics.mediumImpact();
    setState(() {
      _populatePlanWithRegisteredCourses(_activePlan);
    });
    await _persistPlans();
    Fluttertoast.showToast(msg: 'Aktív Neptun felvett kurzusok betöltve (${_activePlan.name})');
  }

  void _switchPlan(String planId) {
    AppHaptics.lightImpact();
    setState(() => _activePlanId = planId);
    unawaited(_persistPlans());
  }

  Future<void> _createNewPlan({Set<String>? seedCourseIds, bool duplicateCurrent = false}) async {
    if (_plans.length >= 6) {
      Fluttertoast.showToast(msg: 'Legfeljebb 6 tervverzió tárolható egyszerre.');
      return;
    }
    const letters = ['A', 'B', 'C', 'D', 'E', 'F'];
    String candidateName = 'Terv ${letters[min(_plans.length, letters.length - 1)]}';
    int suffix = _plans.length + 1;
    while (_plans.any((p) => p.name == candidateName)) {
      candidateName = 'Terv #$suffix';
      suffix++;
    }
    final newPlan = PlannerDraftPlan(
      id: 'plan_${DateTime.now().millisecondsSinceEpoch}',
      name: candidateName,
      selectedCourseIds: seedCourseIds != null
          ? Set<String>.from(seedCourseIds)
          : (duplicateCurrent ? Set<String>.from(_selectedCourseIds) : <String>{}),
      subjectStatusOverrides: duplicateCurrent
          ? Map<String, String>.from(_activePlan.subjectStatusOverrides)
          : <String, String>{},
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _plans.add(newPlan);
      _activePlanId = newPlan.id;
    });
    await _persistPlans();
    Fluttertoast.showToast(msg: '${newPlan.name} létrehozva');
  }

  Future<void> _manageActivePlanDialog() async {
    final theme = AppColors.getTheme();
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: theme.rootBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.edit_rounded, color: theme.primary),
              title: Text('Terv átnevezése (${_activePlan.name})', style: TextStyle(color: theme.textColor)),
              onTap: () {
                Navigator.pop(ctx);
                _renameActivePlanDialog();
              },
            ),
            ListTile(
              leading: Icon(Icons.restore_rounded, color: theme.currentClassGreen),
              title: Text('Visszaállítás élő Neptun felvett tárgyakra', style: TextStyle(color: theme.textColor)),
              onTap: () async {
                Navigator.pop(ctx);
                await _resetActivePlanToLiveNeptun();
              },
            ),
            ListTile(
              leading: Icon(Icons.copy_rounded, color: theme.primary),
              title: Text('Másolat készítése új tervként', style: TextStyle(color: theme.textColor)),
              onTap: () async {
                Navigator.pop(ctx);
                await _createNewPlan(duplicateCurrent: true);
              },
            ),
            if (_plans.length > 1)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: theme.errorRed),
                title: Text('Aktív terv törlése', style: TextStyle(color: theme.errorRed)),
                onTap: () async {
                  Navigator.pop(ctx);
                  setState(() {
                    final removeId = _activePlanId;
                    _plans.removeWhere((p) => p.id == removeId);
                    _activePlanId = _plans.first.id;
                  });
                  await _persistPlans();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _renameActivePlanDialog() async {
    final controller = TextEditingController(text: _activePlan.name);
    final theme = AppColors.getTheme();
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.rootBackground,
        title: Text('Terv elnevezése', style: TextStyle(color: theme.textColor, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          maxLength: 20,
          autofocus: true,
          style: TextStyle(color: theme.textColor),
          decoration: InputDecoration(
            hintText: 'pl. B terv (Szabad péntek)',
            filled: true,
            fillColor: theme.textColor.withValues(alpha: 0.05),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Mégse')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Mentés'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName != null && newName.isNotEmpty) {
      setState(() => _activePlan.name = newName);
      await _persistPlans();
    }
  }

  Future<void> _openAutoSolver() async {
    AppHaptics.mediumImpact();
    _customGhostBlocks = PlannerCustomGhostBlock.loadFromCustomSchedule();
    final res = await showSubjectPlannerSolverSheet(
      context,
      allSubjects: _subjects,
      currentSelectedCourseIds: _selectedCourseIds,
      customBlocks: _customGhostBlocks,
      onLoadMissingCourses: _loadMissingCoursesBatch,
    );
    if (res == null || !mounted) return;
    if (res.saveAsNewPlan) {
      await _createNewPlan(seedCourseIds: res.selectedCourseIds);
      setState(() => _isListView = false);
    } else {
      setState(() {
        _activePlan.selectedCourseIds = Set<String>.from(res.selectedCourseIds);
        _isListView = false;
      });
      await _persistPlans();
      Fluttertoast.showToast(msg: 'Ideális kombináció betöltve az aktív tervbe!');
    }
  }

  void _showInteractiveSimulationDisclaimer() {
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: theme.rootBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.textColor.withValues(alpha: 0.15), width: 1.2),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F47D0).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF0F47D0), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tárgyfelvétel & Előrehaladás',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? Colors.white : theme.textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _dataSourceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.textColor.withValues(alpha: 0.08)),
                ),
                child: Text(
                  '• Kizárólag akkor tölt be, amikor megnyitod vagy frissíted a modult (nincs felesleges háttér-forgalom).\n• Az összes felvett tárgyad, aktív féléves státuszod/jegyed és az elmaradt kötelező tárgyaid megjelennek felülvizsgálatra.\n• Készíthetsz több tervverziót (Terv A / B), és ütközésmentes órarendet generálhatsz.',
                  style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 12.2, height: 1.38),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, size: 18, color: theme.currentClassGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Biztonságos helyi tervezés: a terveid és szimulált eredményeid titkosítva tárolódnak, nem módosítják élesben a Neptunt.',
                      style: TextStyle(color: theme.textColor.withValues(alpha: 0.75), fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F47D0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Rendben', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, AppPalette theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: theme.textColor.withValues(alpha: 0.6)),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                color: theme.textColor.withValues(alpha: 0.65),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: isDark ? Colors.white : theme.textColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCourseDetailsDialog(CourseInstance course, SubjectData subject) {
    AppHaptics.mediumImpact();
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final isSelected = _selectedCourseIds.contains(course.id);
    final classification = _classifySubject(subject);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: theme.rootBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.textColor.withValues(alpha: 0.15), width: 1.2),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F47D0).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.school_rounded, color: Color(0xFF0F47D0), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.code,
                      style: TextStyle(
                        color: isDark ? Colors.white : theme.textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      subject.name,
                      style: TextStyle(color: theme.textColor.withValues(alpha: 0.65), fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (classification == SubjectClassification.delayed) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.errorRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.errorRed.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: theme.errorRed, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            subject.hasFailedBefore
                                ? '🚨 BUKOTT TÁRGY: Újrafelvétel szükséges!'
                                : '🚨 CSÚSZÁS: ${subject.semester}. félévi elmaradt kötelező tárgy!',
                            style: TextStyle(color: theme.errorRed, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                _buildDetailRow(Icons.category_rounded, 'Típus', course.type, theme, isDark),
                _buildDetailRow(Icons.person_outline_rounded, 'Oktató', course.tutor, theme, isDark),
                _buildDetailRow(Icons.location_on_outlined, 'Terem / Hely', course.room, theme, isDark),
                _buildDetailRow(Icons.access_time_rounded, 'Időpont', course.formatTimeRange(), theme, isDark),
                _buildDetailRow(Icons.groups_outlined, 'Létszám', course.slots, theme, isDark),
                _buildDetailRow(Icons.translate_rounded, 'Nyelv', course.language, theme, isDark),
                _buildDetailRow(Icons.hub_outlined, 'Csoport', course.groupKey, theme, isDark),
                _buildDetailRow(Icons.star_outline_rounded, 'Kredit', '${subject.credits} kredit', theme, isDark),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Bezárás', style: TextStyle(color: theme.textColor.withValues(alpha: 0.7))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isSelected ? theme.errorRed : const Color(0xFF0F47D0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _toggleCourse(course, subject);
              },
              child: Text(
                isSelected ? 'Kivétel a tervezőből' : 'Hozzáadás a tervezőhöz',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSubjectDetailsDialog(SubjectData subject) {
    AppHaptics.mediumImpact();
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();

    showDialog(
      context: context,
      builder: (ctx) {
        final effectiveStatus = _effectiveStatusLabel(subject);
        return AlertDialog(
          backgroundColor: theme.rootBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.textColor.withValues(alpha: 0.15), width: 1.2),
          ),
          title: Text(
            subject.name,
            style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow(Icons.qr_code_rounded, 'Kód', subject.code, theme, isDark),
                _buildDetailRow(Icons.calendar_month_rounded, 'Ajánlott félév', '${subject.semester}. félév', theme, isDark),
                _buildDetailRow(Icons.star_outline_rounded, 'Kredit érték', '${subject.credits} kredit', theme, isDark),
                _buildDetailRow(Icons.assignment_outlined, 'Tantervi típus', subject.subjectType, theme, isDark),
                _buildDetailRow(Icons.grade_outlined, 'Követelmény', subject.requirementType, theme, isDark),
                _buildDetailRow(Icons.verified_outlined, 'Állapot / Eredmény', effectiveStatus, theme, isDark),
                _buildDetailRow(Icons.repeat_rounded, 'Felvételek száma', '${subject.timesTaken}. alkalom', theme, isDark),
                _buildDetailRow(Icons.class_outlined, 'Kurzusok száma', '${subject.courses.length} db', theme, isDark),
                if (subject.curriculumTemplateName.isNotEmpty)
                  _buildDetailRow(Icons.account_tree_outlined, 'Mintatanterv', subject.curriculumTemplateName, theme, isDark),
                if (subject.statusReasons.isNotEmpty)
                  _buildDetailRow(Icons.info_outline_rounded, 'Neptun indoklás', subject.statusReasons.join(', '), theme, isDark),
                if (subject.prerequisites.isNotEmpty)
                  _buildDetailRow(Icons.layers_rounded, 'Előkövetelmény', subject.prerequisites.join(', '), theme, isDark),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showSubjectStatusEditDialog(subject);
              },
              child: Text('Státusz szerkesztése', style: TextStyle(color: theme.primary, fontWeight: FontWeight.bold)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Bezárás', style: TextStyle(color: theme.textColor.withValues(alpha: 0.7), fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showSubjectStatusEditDialog(SubjectData subject) async {
    AppHaptics.lightImpact();
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final currentOv = _statusOverrideFor(subject) ?? '';

    const options = <({String code, String label, String desc})>[
      (code: '', label: '🔄 Eredeti Neptun állapot', desc: 'Valós szinkronizált állapot visszaállítása'),
      (code: 'active', label: '📝 Aktív / Folyamatban', desc: 'Felvett tárgyként kezelés a félévben'),
      (code: 'completed', label: '✅ Teljesített (jegy nélkül)', desc: 'Megszerzett kreditként számolva'),
      (code: 'grade_5', label: '🌟 Jeles (5)', desc: 'Várható / elért jeles osztályzat'),
      (code: 'grade_4', label: '👍 Jó (4)', desc: 'Várható / elért jó osztályzat'),
      (code: 'grade_3', label: '👌 Közepes (3)', desc: 'Várható / elért közepes osztályzat'),
      (code: 'grade_2', label: '✔️ Elégséges (2)', desc: 'Várható / elért elégséges osztályzat'),
      (code: 'failed', label: '🚨 Elégtelen / Megtagadva', desc: 'Elmaradt / újrafelvételes tárgyként jelölés'),
      (code: 'dropped', label: '⏸️ Leadás / Kihagyás', desc: 'Nem kerül bele a tervezett kreditbe'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: theme.rootBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.78),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Helyi státusz / eredmény felülvizsgálat (${subject.credits} kr)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: theme.textColor.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.textColor.withValues(alpha: 0.08)),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final opt in options)
                      ListTile(
                        dense: true,
                        selected: currentOv == opt.code,
                        selectedTileColor: theme.primary.withValues(alpha: 0.10),
                        title: Text(
                          opt.label,
                          style: TextStyle(
                            color: isDark ? Colors.white : theme.textColor,
                            fontWeight: currentOv == opt.code ? FontWeight.bold : FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          opt.desc,
                          style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 11.5),
                        ),
                        trailing: currentOv == opt.code ? Icon(Icons.check_rounded, color: theme.primary) : null,
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _setSubjectOverride(subject, opt.code.isEmpty ? null : opt.code);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showActiveTermReviewSheet() async {
    AppHaptics.mediumImpact();
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final activeSubjects = _subjects.where((s) => s.isRegistered).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: theme.rootBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (sCtx, setSheetState) {
          int simRegisteredCredits = 0;
          int simCompletedCredits = 0;
          int weightedGradeSum = 0;
          int gradedCreditSum = 0;
          int delayedCount = 0;

          for (final s in _subjects) {
            if (_classifySubject(s) == SubjectClassification.delayed) {
              delayedCount++;
            }
          }
          for (final s in activeSubjects) {
            final dropped = _effectiveDropped(s);
            if (!dropped) simRegisteredCredits += s.credits;
            if (_effectiveCompleted(s) && !dropped) {
              simCompletedCredits += s.credits;
            }
            final g = _effectiveGrade(s);
            if (g != null && g > 0 && !dropped && s.credits > 0) {
              weightedGradeSum += g * s.credits;
              gradedCreditSum += s.credits;
            }
          }
          final projectedAvg = gradedCreditSum > 0 ? (weightedGradeSum / gradedCreditSum) : 0.0;
          final snap = _activeTermSnapshot;

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 4),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.textColor.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 10, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: theme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.fact_check_rounded, color: theme.primary, size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aktív félév eredmények & státusz',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark ? Colors.white : theme.textColor,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${snap?.termName.isNotEmpty == true ? snap!.termName : 'Aktív félév'} • ${snap?.termDataStatus.isNotEmpty == true ? snap!.termDataStatus : 'Aktív'}${snap?.financialStatus.isNotEmpty == true ? ' • ${snap!.financialStatus}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: theme.textColor.withValues(alpha: 0.62), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        if (_activePlan.subjectStatusOverrides.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              setState(() => _activePlan.subjectStatusOverrides.clear());
                              await _persistPlans();
                              setSheetState(() {});
                            },
                            child: Text('Visszaállít', style: TextStyle(color: theme.errorRed, fontSize: 11.5)),
                          ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, color: theme.textColor.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _buildMiniStatPill(
                            'Felvett tárgyak',
                            '${activeSubjects.length} db ($simRegisteredCredits kr)',
                            theme.primary,
                            isDark,
                            theme,
                          ),
                          _buildMiniStatPill(
                            'Teljesített (félév)',
                            '$simCompletedCredits kr',
                            theme.currentClassGreen,
                            isDark,
                            theme,
                          ),
                          if (gradedCreditSum > 0)
                            _buildMiniStatPill(
                              'Várható átlag',
                              projectedAvg.toStringAsFixed(2),
                              Colors.amber.shade700,
                              isDark,
                              theme,
                            ),
                          _buildMiniStatPill(
                            'Elmaradt kötelező',
                            '$delayedCount db',
                            delayedCount > 0 ? theme.errorRed : theme.currentClassGreen,
                            isDark,
                            theme,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: theme.textColor.withValues(alpha: 0.08)),
                  Expanded(
                    child: activeSubjects.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Nincs aktív félévre felvett tantárgy a gyorsítótárban.\nNyomd meg a szinkronizálás gombot a Neptun adatok lekéréséhez.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 13),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
                            itemCount: activeSubjects.length,
                            itemBuilder: (_, idx) {
                              final subj = activeSubjects[idx];
                              final statusText = _effectiveStatusLabel(subj);
                              final isDone = _effectiveCompleted(subj);
                              final isFail = _effectiveFailed(subj);
                              final isDrop = _effectiveDropped(subj);
                              final ov = _statusOverrideFor(subj);
                              final accent = isDrop
                                  ? Colors.grey
                                  : (isFail ? theme.errorRed : (isDone ? theme.currentClassGreen : theme.primary));

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: theme.textColor.withValues(alpha: isDark ? 0.05 : 0.03),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: ov != null
                                        ? accent.withValues(alpha: 0.55)
                                        : theme.textColor.withValues(alpha: 0.08),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                subj.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: isDark ? Colors.white : theme.textColor,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              Text(
                                                '${subj.code} • ${subj.credits} kr • ${subj.requirementType}${subj.timesTaken > 1 ? ' • ${subj.timesTaken}. felvétel' : ''}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            statusText,
                                            style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          for (final chip in const [
                                            (code: '', label: 'Neptun'),
                                            (code: 'grade_5', label: '5'),
                                            (code: 'grade_4', label: '4'),
                                            (code: 'grade_3', label: '3'),
                                            (code: 'grade_2', label: '2'),
                                            (code: 'failed', label: 'Bukás (1)'),
                                            (code: 'dropped', label: 'Leadás'),
                                          ])
                                            Padding(
                                              padding: const EdgeInsets.only(right: 5),
                                              child: ChoiceChip(
                                                visualDensity: VisualDensity.compact,
                                                label: Text(
                                                  chip.label,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: (ov ?? '') == chip.code ? FontWeight.bold : FontWeight.w500,
                                                    color: (ov ?? '') == chip.code ? Colors.white : theme.textColor,
                                                  ),
                                                ),
                                                selected: (ov ?? '') == chip.code,
                                                selectedColor: chip.code == 'failed'
                                                    ? theme.errorRed
                                                    : (chip.code == 'dropped' ? Colors.grey : theme.primary),
                                                backgroundColor: theme.textColor.withValues(alpha: 0.05),
                                                onSelected: (_) async {
                                                  AppHaptics.lightImpact();
                                                  await _setSubjectOverride(subj, chip.code.isEmpty ? null : chip.code);
                                                  setSheetState(() {});
                                                },
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showEditSemesterDialog() async {
    AppHaptics.lightImpact();
    final theme = AppColors.getTheme();
    final maxSem = max(8, _maxCurriculumSemester);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.rootBackground,
        title: Text('Aktuális tantervi félév beállítása', style: TextStyle(color: theme.textColor, fontSize: 15, fontWeight: FontWeight.bold)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              label: Text('Automatikus ($_studentCurrentSemester. félév)'),
              onPressed: () async {
                Navigator.pop(ctx);
                setState(() => _customCurrentSemester = null);
                await _persistPlans();
              },
            ),
            for (int i = 1; i <= maxSem; i++)
              ChoiceChip(
                label: Text('$i. félév'),
                selected: _effectiveCurrentSemester == i && _customCurrentSemester != null,
                onSelected: (_) async {
                  Navigator.pop(ctx);
                  setState(() => _customCurrentSemester = i);
                  await _persistPlans();
                },
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bezárás')),
        ],
      ),
    );
  }

  void _showPrerequisitesDialog(SubjectData subject) {
    AppHaptics.mediumImpact();
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = AppColors.getTheme();
        final isDark = AppColors.isDarktheme();
        return AlertDialog(
          backgroundColor: theme.rootBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.textColor.withValues(alpha: 0.15), width: 1.2),
          ),
          title: Text(
            'Előkövetelmények • ${subject.name}',
            style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subject.prerequisites.isEmpty)
                Text(
                  'Ennek a tantárgynak nincsen előkövetelménye.',
                  style: TextStyle(color: theme.textColor.withValues(alpha: 0.8), fontSize: 13),
                )
              else
                for (final prereq in subject.prerequisites)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(
                          subject.arePrerequisitesMet ? Icons.check_circle_rounded : Icons.cancel_rounded,
                          color: subject.arePrerequisitesMet ? theme.currentClassGreen : theme.errorRed,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(prereq, style: TextStyle(color: theme.textColor, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Bezárás', style: TextStyle(color: theme.primary, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCommitDialog() async {
    AppHaptics.mediumImpact();
    final report = _getCollisionReport();
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final unmetPrereqs = _subjects
        .where((s) => !s.arePrerequisitesMet && s.courses.any((c) => _selectedCourseIds.contains(c.id)))
        .toList();
    bool exportPreviewToTimetable = false;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: theme.rootBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: theme.textColor.withValues(alpha: 0.15), width: 1.2),
              ),
              title: Row(
                children: [
                  Icon(Icons.save_as_rounded, color: theme.currentClassGreen),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Terv rögzítése (${_activePlan.name})',
                      style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (report.courseCourseIds.isNotEmpty)
                    _buildWarningBox(
                      theme,
                      '${report.courseCourseIds.length} kurzus ütközik egymással az órarendben!',
                    ),
                  if (report.courseCustomIds.isNotEmpty)
                    _buildWarningBox(
                      theme,
                      '${report.courseCustomIds.length} kurzus ütközik a saját felvett óráiddal!',
                    ),
                  if (unmetPrereqs.isNotEmpty)
                    _buildWarningBox(
                      theme,
                      '${unmetPrereqs.length} kijelölt tárgynál hiányzó előkövetelmény szerepel!',
                    ),
                  Text(
                    'A kiválasztott ${_selectedCourseIds.length} kurzus titkosítva mentésre került a "${_activePlan.name}" tervbe.',
                    style: TextStyle(color: theme.textColor.withValues(alpha: 0.82), fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: exportPreviewToTimetable,
                    activeColor: theme.primary,
                    onChanged: (v) => setDialogState(() => exportPreviewToTimetable = v == true),
                    title: Text(
                      'Előnézet kirakása a Fő Órarendbe (🎯 Saját órák közé)',
                      style: TextStyle(color: theme.textColor, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Bezárás', style: TextStyle(color: theme.textColor.withValues(alpha: 0.7))),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.currentClassGreen,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    await _persistPlans();
                    if (exportPreviewToTimetable) {
                      final count = await PlannerDraftStore.exportCoursesToCustomSchedule(
                        _subjects,
                        _selectedCourseIds,
                      );
                      await HomePageState.reloadCustomSchedule();
                      Fluttertoast.showToast(
                        msg: "🎉 Mentve! $count előnézeti óra megjelent a fő órarendben.",
                      );
                    } else {
                      Fluttertoast.showToast(msg: "🎉 ${_activePlan.name} biztonságosan elmentve!");
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(
                    'Mentés',
                    style: TextStyle(color: isDark ? Colors.black : Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildWarningBox(AppPalette theme, String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: theme.errorRed.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.errorRed.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.errorRed, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: theme.errorRed, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final report = _getCollisionReport();
    final combinedCollisions = {...report.courseCourseIds, ...report.courseCustomIds};
    final delayedSubjects = _getDelayedMandatorySubjects();
    final filteredSubjects = _getFilteredSubjects();

    int totalCredits = 0;
    int selectedSubjectCount = 0;
    for (final s in _subjects) {
      if (s.courses.any((c) => _selectedCourseIds.contains(c.id))) {
        totalCredits += s.credits;
        selectedSubjectCount++;
      }
    }

    final shouldCollapseTopBar = _isExclusiveFullscreen && !_isListView;

    return Scaffold(
      backgroundColor: theme.rootBackground,
      appBar: shouldCollapseTopBar
          ? null
          : AppBar(
              backgroundColor: theme.rootBackground,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded, color: theme.textColor, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _isLiveNeptunMode ? theme.currentClassGreen : const Color(0xFF0F47D0),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _isLiveNeptunMode ? 'ÉLŐ NEPTUN' : 'TERVEZŐ',
                          style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tárgyfelvétel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '$_effectiveCurrentSemester. félév • $_dataSourceLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 11),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Aktív félév eredményei & státusz',
                  icon: Icon(Icons.fact_check_outlined, color: theme.textColor, size: 21),
                  onPressed: _showActiveTermReviewSheet,
                ),
                if (_isLoadingLive)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else
                  IconButton(
                    tooltip: 'Tantárgyak szinkronizálása',
                    icon: Icon(Icons.sync_rounded, color: theme.primary, size: 22),
                    onPressed: () {
                      AppHaptics.lightImpact();
                      _refreshFromNeptun(manual: true);
                    },
                  ),
                IconButton(
                  tooltip: 'Tájékoztató',
                  icon: Icon(Icons.info_outline_rounded, color: theme.textColor.withValues(alpha: 0.7), size: 20),
                  onPressed: _showInteractiveSimulationDisclaimer,
                ),
                IconButton(
                  tooltip: _isExclusiveFullscreen ? 'Kilépés' : 'Teljes képernyő',
                  icon: Icon(
                    _isExclusiveFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                    color: _isExclusiveFullscreen ? theme.currentClassGreen : theme.textColor,
                    size: 23,
                  ),
                  onPressed: _toggleExclusiveFullscreen,
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (shouldCollapseTopBar)
              _buildFullscreenFloatingPill(theme, isDark)
            else
              _buildTopControls(theme, isDark),
            Expanded(
              child: _isListView
                  ? _buildListView(delayedSubjects, filteredSubjects, theme, isDark)
                  : _buildGridView(combinedCollisions, report.courseCustomIds, theme, isDark),
            ),
            _buildBottomStagingBar(
              totalCredits,
              selectedSubjectCount,
              report.courseCourseIds.length,
              report.courseCustomIds.length,
              theme,
              isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullscreenFloatingPill(AppPalette theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(
        color: theme.rootBackground.withValues(alpha: isDark ? 0.90 : 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => Navigator.pop(context),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: theme.textColor),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _activePlan.name,
                style: TextStyle(color: theme.textColor, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          Row(
            children: [
              InkWell(
                onTap: () {
                  AppHaptics.lightImpact();
                  setState(() => _isListView = true);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.list_alt_rounded, size: 14, color: theme.textColor),
                      const SizedBox(width: 4),
                      Text('Lista', style: TextStyle(color: theme.textColor, fontSize: 11, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _toggleExclusiveFullscreen,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: theme.currentClassGreen.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.fullscreen_exit_rounded, size: 18, color: theme.currentClassGreen),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopControls(AppPalette theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      decoration: BoxDecoration(
        color: theme.rootBackground,
        border: Border(bottom: BorderSide(color: theme.textColor.withValues(alpha: 0.08))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 0. Tervverzió választó (Terv A / B + Generálás)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final p in _plans)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: p.id == _activePlanId,
                      onSelected: (_) => _switchPlan(p.id),
                      label: Text(
                        '${p.name} (${p.selectedCourseIds.length})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: p.id == _activePlanId ? FontWeight.bold : FontWeight.w600,
                          color: p.id == _activePlanId ? Colors.white : theme.textColor,
                        ),
                      ),
                      selectedColor: theme.primary,
                      backgroundColor: theme.textColor.withValues(alpha: 0.05),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ActionChip(
                  onPressed: () => _createNewPlan(duplicateCurrent: true),
                  avatar: Icon(Icons.add_rounded, size: 15, color: theme.primary),
                  label: Text('Új terv', style: TextStyle(color: theme.primary, fontSize: 11, fontWeight: FontWeight.bold)),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                ActionChip(
                  onPressed: _manageActivePlanDialog,
                  avatar: Icon(Icons.tune_rounded, size: 14, color: theme.textColor.withValues(alpha: 0.7)),
                  label: Text('Kezelés', style: TextStyle(color: theme.textColor, fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // 1. Nézetválasztó + Automata Generáló gomb
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: isDark ? 0.08 : 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            AppHaptics.lightImpact();
                            setState(() => _isListView = true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _isListView
                                  ? (isDark ? theme.secondary : const Color(0xFF0F47D0))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.list_alt_rounded, size: 15, color: _isListView ? Colors.white : theme.textColor.withValues(alpha: 0.6)),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Lista',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _isListView ? Colors.white : theme.textColor.withValues(alpha: 0.7),
                                      fontSize: 12,
                                      fontWeight: _isListView ? FontWeight.bold : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            AppHaptics.lightImpact();
                            setState(() => _isListView = false);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: !_isListView
                                  ? (isDark ? theme.secondary : const Color(0xFF0F47D0))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.grid_view_rounded, size: 15, color: !_isListView ? Colors.white : theme.textColor.withValues(alpha: 0.6)),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Rács',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: !_isListView ? Colors.white : theme.textColor.withValues(alpha: 0.7),
                                      fontSize: 12,
                                      fontWeight: !_isListView ? FontWeight.bold : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.currentClassGreen,
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onPressed: _openAutoSolver,
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('Generáló', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 2. Dinamikus Tantervi Félév + Típus választó
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int?>(
                      value: _filterSemester,
                      isExpanded: true,
                      dropdownColor: theme.rootBackground,
                      icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: theme.textColor.withValues(alpha: 0.7)),
                      style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 12, fontWeight: FontWeight.w600),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text('📅 Minden félév', style: TextStyle(color: isDark ? Colors.white : theme.textColor)),
                        ),
                        for (int s = 1; s <= _maxCurriculumSemester; s++)
                          DropdownMenuItem<int?>(
                            value: s,
                            child: Text(
                              s == _effectiveCurrentSemester ? '⭐ $s. félév (Aktuális)' : '$s. félév',
                              style: TextStyle(
                                color: s == _effectiveCurrentSemester
                                    ? (isDark ? const Color(0xFF58A6FF) : const Color(0xFF0F47D0))
                                    : (isDark ? Colors.white : theme.textColor),
                                fontWeight: s == _effectiveCurrentSemester ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        AppHaptics.lightImpact();
                        setState(() => _filterSemester = val);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSubjectType,
                    dropdownColor: theme.rootBackground,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: theme.textColor.withValues(alpha: 0.7)),
                    style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 12, fontWeight: FontWeight.w600),
                    items: const [
                      DropdownMenuItem(value: 'Összes', child: Text('Összes típus')),
                      DropdownMenuItem(value: 'Mintatantervi', child: Text('Mintatantervi')),
                      DropdownMenuItem(value: 'Szabadon választható', child: Text('Szabadon vál.')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        AppHaptics.lightImpact();
                        setState(() => _selectedSubjectType = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 3. Kategória szűrő chipek + Saját órák kapcsoló
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCategoryFilterChip(SubjectFilterCategory.all, 'Mind (${_subjects.length})', theme, isDark),
                _buildCategoryFilterChip(
                  SubjectFilterCategory.registered,
                  '📝 Felvett (${_subjects.where((s) => s.isRegistered).length})',
                  theme,
                  isDark,
                ),
                _buildCategoryFilterChip(
                  SubjectFilterCategory.suggested,
                  '⭐ Ajánlott (${_subjects.where((s) => _classifySubject(s) == SubjectClassification.suggested).length})',
                  theme,
                  isDark,
                ),
                _buildCategoryFilterChip(
                  SubjectFilterCategory.delayed,
                  '🚨 Elmaradt (${_subjects.where((s) => _classifySubject(s) == SubjectClassification.delayed).length})',
                  theme,
                  isDark,
                  isWarning: true,
                ),
                _buildCategoryFilterChip(
                  SubjectFilterCategory.future,
                  '⚡ Előrehozható (${_subjects.where((s) => _classifySubject(s) == SubjectClassification.future).length})',
                  theme,
                  isDark,
                  isFuture: true,
                ),
                _buildCategoryFilterChip(
                  SubjectFilterCategory.completed,
                  '✅ Teljesített (${_subjects.where((s) => _classifySubject(s) == SubjectClassification.completed).length})',
                  theme,
                  isDark,
                  isCompleted: true,
                ),
                if (_customGhostBlocks.isNotEmpty)
                  FilterChip(
                    selected: _showCustomSchedule,
                    onSelected: (v) {
                      AppHaptics.lightImpact();
                      setState(() => _showCustomSchedule = v);
                    },
                    label: Text(
                      '👤 Saját órák (${_customGhostBlocks.length})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _showCustomSchedule ? Colors.white : theme.textColor,
                      ),
                    ),
                    selectedColor: Colors.teal,
                    backgroundColor: theme.textColor.withValues(alpha: 0.05),
                    checkmarkColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilterChip(
    SubjectFilterCategory category,
    String label,
    AppPalette theme,
    bool isDark, {
    bool isWarning = false,
    bool isFuture = false,
    bool isCompleted = false,
  }) {
    final isSelected = _filterCategory == category;
    Color activeColor = const Color(0xFF0F47D0);
    if (isWarning) activeColor = theme.errorRed;
    if (isFuture) activeColor = Colors.purple;
    if (isCompleted) activeColor = theme.currentClassGreen;

    final Color restingTextColor = isWarning
        ? theme.errorRed
        : (isFuture
            ? Colors.purple
            : (isCompleted ? theme.currentClassGreen : theme.textColor.withValues(alpha: 0.8)));

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        selected: isSelected,
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : restingTextColor,
          ),
        ),
        selectedColor: activeColor,
        backgroundColor: isWarning
            ? theme.errorRed.withValues(alpha: isDark ? 0.12 : 0.06)
            : (isFuture
                ? Colors.purple.withValues(alpha: isDark ? 0.12 : 0.06)
                : (isCompleted
                    ? theme.currentClassGreen.withValues(alpha: isDark ? 0.12 : 0.06)
                    : theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04))),
        side: BorderSide(
          color: isSelected
              ? Colors.transparent
              : (isWarning
                  ? theme.errorRed.withValues(alpha: 0.3)
                  : (isCompleted ? theme.currentClassGreen.withValues(alpha: 0.3) : theme.textColor.withValues(alpha: 0.1))),
        ),
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          AppHaptics.lightImpact();
          setState(() => _filterCategory = category);
        },
      ),
    );
  }

  Widget _buildMiniStatPill(
    String label,
    String value,
    Color accent,
    bool isDark,
    AppPalette theme, {
    VoidCallback? onTap,
  }) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: theme.textColor.withValues(alpha: 0.65), fontSize: 10, fontWeight: FontWeight.w600),
          ),
          Text(
            value,
            style: TextStyle(
              color: isDark ? Colors.white : accent,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(borderRadius: BorderRadius.circular(10), onTap: onTap, child: child);
  }

  Widget _buildActiveTermSummaryCard(List<SubjectData> delayedSubjects, AppPalette theme, bool isDark) {
    final regSubjects = _subjects.where((s) => s.isRegistered).toList();
    final int regCount = regSubjects.length;
    final int regCredits = regSubjects.fold<int>(0, (sum, s) => sum + s.credits);
    int simCompletedTermCredits = 0;
    for (final s in regSubjects) {
      if (_effectiveCompleted(s) && !_effectiveDropped(s)) {
        simCompletedTermCredits += s.credits;
      }
    }
    final snap = _activeTermSnapshot;
    final int displayRegCount = regCount > 0 ? regCount : (snap?.registeredSubjectCount ?? 0);
    final int displayRegCredits = regCredits > 0 ? regCredits : (snap?.registeredCreditSum ?? 0);
    final int displayDoneTermCredits = max(simCompletedTermCredits, snap?.completedTermCredits ?? 0);
    final overallDone = snap?.overallCompletedCredits ?? 0;
    final overallReq = snap?.overallRequiredCredits ?? 0;
    final overridesCnt = _activePlan.subjectStatusOverrides.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? theme.secondary.withValues(alpha: 0.30) : theme.secondary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, size: 17, color: theme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${snap?.termName.isNotEmpty == true ? snap!.termName : 'Aktív félév'} • ${snap?.termDataStatus.isNotEmpty == true ? snap!.termDataStatus : 'Neptun'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _showEditSemesterDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_effectiveCurrentSemester. félév',
                        style: TextStyle(color: theme.primary, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 3),
                      Icon(Icons.edit_rounded, size: 11, color: theme.primary),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (snap?.financialStatus.isNotEmpty == true) ...[
            const SizedBox(height: 3),
            Text(
              snap!.financialStatus,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: theme.textColor.withValues(alpha: 0.65), fontSize: 11),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildMiniStatPill(
                'Felvett tárgyak',
                '$displayRegCount tárgy • $displayRegCredits kr',
                const Color(0xFF0F47D0),
                isDark,
                theme,
                onTap: () => setState(() => _filterCategory = SubjectFilterCategory.registered),
              ),
              _buildMiniStatPill(
                'Félévben teljesített',
                '$displayDoneTermCredits kr',
                theme.currentClassGreen,
                isDark,
                theme,
                onTap: _showActiveTermReviewSheet,
              ),
              _buildMiniStatPill(
                'Elmaradt kötelező',
                '${delayedSubjects.length} db',
                delayedSubjects.isNotEmpty ? theme.errorRed : theme.currentClassGreen,
                isDark,
                theme,
                onTap: () => setState(() => _filterCategory = SubjectFilterCategory.delayed),
              ),
              if (overallReq > 0)
                _buildMiniStatPill(
                  'Képzési haladás',
                  '$overallDone / $overallReq kr',
                  Colors.deepPurple,
                  isDark,
                  theme,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: theme.primary.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  onPressed: _showActiveTermReviewSheet,
                  icon: Icon(Icons.fact_check_rounded, size: 15, color: theme.primary),
                  label: Text(
                    overridesCnt > 0
                        ? 'Eredmények felülvizsgálata ($overridesCnt módosítva)'
                        : 'Eredmények & Státusz szerkesztése',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.primary, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyOrLoadCard(AppPalette theme, bool isDark) {
    final isDemo = storage.DataCache.getIsDemoAccount() ?? false;
    final isIcs = storage.DataCache.getHasICSFile() ?? false;
    final msg = isDemo
        ? 'Demo fiókban nincsenek betölthető valós tárgyak. Lépj be egyetemi Neptun fiókkal a katalógus és az aktív félév szinkronizálásához.'
        : (isIcs
            ? 'ICS naptár módban nem érhető el Neptun mintatanterv és tárgyfelvételi lista.'
            : 'Még nincs letöltött tárgyfelvételi vagy mintatantervi adat ehhez a fiókhoz. A modul csak kérésre tölt le adatokat a Neptunból.');

    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_download_rounded, size: 42, color: theme.primary),
          const SizedBox(height: 10),
          Text(
            _isLoadingLive ? 'Neptun tárgyak és státuszok letöltése...' : 'Tárgyfelvételi adatok',
            style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.textColor.withValues(alpha: 0.7), fontSize: 12.5, height: 1.4),
          ),
          if (!isDemo && !isIcs) ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F47D0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              ),
              onPressed: _isLoadingLive ? null : () => _refreshFromNeptun(manual: true),
              icon: _isLoadingLive
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync_rounded, color: Colors.white, size: 18),
              label: Text(
                _isLoadingLive ? 'Betöltés...' : 'Tantárgyak betöltése a Neptunból',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildListView(List<SubjectData> delayedSubjects, List<SubjectData> subjects, AppPalette theme, bool isDark) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
      children: [
        if (_subjects.isEmpty)
          _buildEmptyOrLoadCard(theme, isDark)
        else ...[
          _buildActiveTermSummaryCard(delayedSubjects, theme, isDark),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: isDark ? 0.08 : 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.textColor.withValues(alpha: 0.1)),
            ),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Tárgykód / Tárgynév keresése...',
                hintStyle: TextStyle(color: theme.textColor.withValues(alpha: 0.4), fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: theme.textColor.withValues(alpha: 0.5)),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
          if (delayedSubjects.isNotEmpty && _filterCategory == SubjectFilterCategory.all) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.errorRed.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.errorRed.withValues(alpha: 0.4), width: 1.4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(color: theme.errorRed, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ELMARADT KÖTELEZŐ TÁRGYAK (${delayedSubjects.length})',
                          style: TextStyle(color: theme.errorRed, fontSize: 12.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final delayedSub in delayedSubjects)
                    _buildSubjectCard(delayedSub, theme, isDark, isDelayedHighlight: true),
                ],
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TANTÁRGYAK (${subjects.length})',
                style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 12, fontWeight: FontWeight.w800),
              ),
              Text('Kredit szerint csökkenő', style: TextStyle(color: theme.textColor.withValues(alpha: 0.55), fontSize: 11)),
            ],
          ),
          const SizedBox(height: 8),
          if (subjects.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Nincs a megadott szűrésnek megfelelő tantárgy.',
                  style: TextStyle(color: theme.textColor.withValues(alpha: 0.5), fontSize: 13),
                ),
              ),
            )
          else
            for (final sub in subjects) _buildSubjectCard(sub, theme, isDark),
        ],
      ],
    );
  }

  Widget _buildSubjectCard(SubjectData subject, AppPalette theme, bool isDark, {bool isDelayedHighlight = false}) {
    final isExpanded = _expandedSubjectIds.contains(subject.id);
    final isLoadingCourses = _loadingCourseSubjectIds.contains(subject.id);
    final isPlanned = subject.courses.any((c) => _selectedCourseIds.contains(c.id));
    final isRegisteredOrPlanned = subject.isRegistered || isPlanned;
    final classification = _classifySubject(subject);
    final statusText = _effectiveStatusLabel(subject);
    final hasOv = _statusOverrideFor(subject) != null;

    // Kurzusok dinamikus csoportosítása valódi típus / comparationTypeId alapján
    final groupedMap = <String, ({String title, List<CourseInstance> items})>{};
    for (final c in subject.courses) {
      final bucketKey = c.groupKey.isNotEmpty ? c.groupKey : c.type.toLowerCase();
      groupedMap.putIfAbsent(bucketKey, () => (title: c.type, items: [])).items.add(c);
    }
    final groups = groupedMap.values.map((g) {
      final isExamCourse = g.title.toLowerCase().contains('vizsgakurzus');
      final subtitle = isExamCourse
          ? '${g.title} • Újrafelvételhez választható (${g.items.length} db)'
          : '${g.title} - Egy kurzus választása ajánlott (${g.items.length} db)';
      return (label: subtitle, items: g.items);
    }).toList();

    Color? statusBadgeColor;
    if (classification == SubjectClassification.completed) {
      statusBadgeColor = theme.currentClassGreen;
    } else if (_effectiveFailed(subject) || classification == SubjectClassification.delayed) {
      statusBadgeColor = theme.errorRed;
    } else if (subject.isRegistered) {
      statusBadgeColor = const Color(0xFF0F47D0);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? theme.secondary.withValues(alpha: 0.35) : theme.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDelayedHighlight
              ? theme.errorRed.withValues(alpha: 0.6)
              : (isExpanded ? theme.primary : theme.textColor.withValues(alpha: 0.08)),
          width: isDelayedHighlight ? 1.4 : (isExpanded ? 1.2 : 1.0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              AppHaptics.lightImpact();
              final willExpand = !isExpanded;
              setState(() {
                if (isExpanded) {
                  _expandedSubjectIds.remove(subject.id);
                } else {
                  _expandedSubjectIds.add(subject.id);
                }
              });
              if (willExpand && !subject.coursesLoaded && subject.neptunSubjectId.isNotEmpty) {
                unawaited(_loadCoursesForSubjectOnClick(subject));
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.name,
                          style: TextStyle(
                            color: isDark ? Colors.white : theme.textColor,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${subject.subjectType} • ${subject.credits} kr • ${subject.semester}. félév • ${subject.code}',
                          style: TextStyle(color: theme.textColor.withValues(alpha: isDark ? 0.65 : 0.75), fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (statusBadgeColor != null || hasOv || subject.timesTaken > 1) ...[
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (statusBadgeColor != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: statusBadgeColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: statusBadgeColor.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    statusText,
                                    style: TextStyle(color: statusBadgeColor, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              if (subject.timesTaken > 1)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${subject.timesTaken}. felvétel',
                                    style: TextStyle(color: Colors.amber.shade800, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              if (hasOv)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Felülvizsgált',
                                    style: TextStyle(color: Colors.teal, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isRegisteredOrPlanned) ...[
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Color(0xFF00D285), shape: BoxShape.circle),
                      child: const Icon(Icons.check, color: Colors.white, size: 13),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: theme.textColor.withValues(alpha: 0.6),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(height: 1, color: theme.textColor.withValues(alpha: 0.08)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isPlanned ? theme.errorRed : const Color(0xFF0F47D0),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onPressed: () => _toggleEntireSubject(subject),
                        child: Text(
                          isPlanned ? 'Tárgy levétele a tervből' : 'Tárgy felvétele a tervbe',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          side: BorderSide(color: theme.textColor.withValues(alpha: 0.2)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        icon: Icon(Icons.edit_note_rounded, size: 15, color: theme.primary),
                        label: Text('Státusz', style: TextStyle(color: theme.primary, fontSize: 11.5, fontWeight: FontWeight.bold)),
                        onPressed: () => _showSubjectStatusEditDialog(subject),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          side: BorderSide(color: theme.textColor.withValues(alpha: 0.2)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        icon: Icon(Icons.article_outlined, size: 14, color: theme.textColor),
                        label: Text('Részletek', style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 11.5)),
                        onPressed: () => _showSubjectDetailsDialog(subject),
                      ),
                      if (subject.prerequisites.isNotEmpty)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            side: BorderSide(color: theme.textColor.withValues(alpha: 0.2)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          icon: Icon(Icons.layers_rounded, size: 14, color: theme.textColor),
                          label: Text('Előkövetelmény', style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 11.5)),
                          onPressed: () => _showPrerequisitesDialog(subject),
                        ),
                    ],
                  ),
                  if (isLoadingCourses) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 8),
                        Text(
                          'Elérhető kurzusok letöltése a Neptunból...',
                          style: TextStyle(color: theme.textColor.withValues(alpha: 0.7), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (groups.isEmpty && !isLoadingCourses)
                    Text(
                      subject.neptunSubjectId.isNotEmpty
                          ? 'Ehhez a tárgyhoz jelenleg nincs meghirdetett kurzus vagy koppints a frissítésre.'
                          : 'Nincs megjeleníthető kurzusinformáció ehhez a tárgyhoz.',
                      style: TextStyle(color: theme.textColor.withValues(alpha: 0.6), fontSize: 12),
                    )
                  else
                    for (final g in groups) ...[
                      Text(
                        g.label,
                        style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      for (final c in g.items) _buildCourseRow(c, subject, theme, isDark),
                      const SizedBox(height: 6),
                    ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCourseRow(CourseInstance course, SubjectData subject, AppPalette theme, bool isDark) {
    final isSelected = _selectedCourseIds.contains(course.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? theme.primary.withValues(alpha: isDark ? 0.18 : 0.08)
            : theme.textColor.withValues(alpha: isDark ? 0.04 : 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? theme.primary : theme.textColor.withValues(alpha: 0.06),
          width: isSelected ? 1.2 : 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _toggleCourse(course, subject),
          onLongPress: () => _showCourseDetailsDialog(course, subject),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: isSelected ? theme.primary : theme.textColor.withValues(alpha: 0.4),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            course.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: theme.textColor.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              course.formatTimeRange(),
                              style: TextStyle(color: theme.textColor.withValues(alpha: 0.72), fontSize: 10, fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (course.isSigned)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: theme.currentClassGreen.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Neptun',
                                style: TextStyle(color: theme.currentClassGreen, fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                            )
                          else if (course.isFull)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: theme.errorRed.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                course.isOnWaitingList ? 'Várólista' : 'Betelt',
                                style: TextStyle(color: theme.errorRed, fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${course.type} • ${course.tutor} • ${course.room} • ${course.slots}',
                        style: TextStyle(color: theme.textColor.withValues(alpha: isDark ? 0.6 : 0.75), fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Kurzus részletek',
                  icon: Icon(Icons.info_outline_rounded, size: 18, color: theme.textColor.withValues(alpha: 0.5)),
                  onPressed: () => _showCourseDetailsDialog(course, subject),
                ),
                Transform.scale(
                  scale: 0.8,
                  child: Switch(
                    value: isSelected,
                    activeThumbColor: const Color(0xFF0F47D0),
                    onChanged: (_) => _toggleCourse(course, subject),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGridView(Set<String> collidingIds, Set<String> customCollidingIds, AppPalette theme, bool isDark) {
    final dayNames = ['Hétfő', 'Kedd', 'Szerda', 'Csütörtök', 'Péntek'];

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = _isWeekView ? max(constraints.maxWidth - 48, 520.0) : constraints.maxWidth - 48;

        return Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: theme.rootBackground,
                border: Border(bottom: BorderSide(color: theme.textColor.withValues(alpha: 0.12))),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () {
                      AppHaptics.lightImpact();
                      setState(() => _isWeekView = !_isWeekView);
                    },
                    child: Container(
                      width: 48,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(right: BorderSide(color: theme.textColor.withValues(alpha: 0.08))),
                      ),
                      child: Icon(
                        _isWeekView ? Icons.calendar_view_week_rounded : Icons.calendar_view_day_rounded,
                        size: 16,
                        color: const Color(0xFF0F47D0),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _headerHorizontalController,
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: contentWidth,
                        child: Row(
                          children: [
                            for (int day = 0; day < 5; day++)
                              if (_isWeekView || day == _selectedDayIndex)
                                Expanded(
                                  child: Container(
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.035),
                                      border: Border(left: BorderSide(color: theme.textColor.withValues(alpha: 0.08))),
                                    ),
                                    child: Text(
                                      dayNames[day],
                                      style: TextStyle(
                                        color: isDark ? Colors.white : theme.textColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!_isWeekView)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    for (int i = 0; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Text(dayNames[i], style: const TextStyle(fontSize: 11)),
                          selected: _selectedDayIndex == i,
                          onSelected: (_) {
                            AppHaptics.lightImpact();
                            setState(() => _selectedDayIndex = i);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: _verticalScrollController,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 48,
                      child: Column(
                        children: [
                          for (int hour = _startHour; hour <= _endHour; hour++)
                            SizedBox(
                              height: _hourHeight,
                              child: Text(
                                '${hour.toString().padLeft(2, '0')}:00',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: theme.textColor.withValues(alpha: 0.45),
                                  fontSize: 10.5,
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _horizontalScrollController,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: contentWidth,
                          child: Row(
                            children: [
                              for (int day = 0; day < 5; day++)
                                if (_isWeekView || day == _selectedDayIndex)
                                  Expanded(
                                    child: _buildDayColumn(day, collidingIds, customCollidingIds, theme, isDark),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _assignGridLanes(List<_CourseLayoutItem> items) {
    if (items.isEmpty) return;
    items.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    final clusters = <List<_CourseLayoutItem>>[];
    var currentCluster = <_CourseLayoutItem>[];
    int clusterMaxEnd = -1;

    for (final item in items) {
      if (currentCluster.isEmpty || item.startMinutes < clusterMaxEnd) {
        currentCluster.add(item);
        clusterMaxEnd = max(clusterMaxEnd, item.endMinutes);
      } else {
        clusters.add(currentCluster);
        currentCluster = [item];
        clusterMaxEnd = item.endMinutes;
      }
    }
    if (currentCluster.isNotEmpty) clusters.add(currentCluster);

    for (final cluster in clusters) {
      final laneEnds = <int>[];
      for (final item in cluster) {
        int assigned = -1;
        for (int i = 0; i < laneEnds.length; i++) {
          if (laneEnds[i] <= item.startMinutes) {
            assigned = i;
            laneEnds[i] = item.endMinutes;
            break;
          }
        }
        if (assigned == -1) {
          assigned = laneEnds.length;
          laneEnds.add(item.endMinutes);
        }
        item.columnIndex = assigned;
      }
      final totalCols = max(1, laneEnds.length);
      for (final item in cluster) {
        item.totalColumns = totalCols;
      }
    }
  }

  Widget _buildDayColumn(
    int day,
    Set<String> collidingIds,
    Set<String> customCollidingIds,
    AppPalette theme,
    bool isDark,
  ) {
    final dayItems = <_CourseLayoutItem>[];

    if (_showCustomSchedule) {
      for (final ghost in _customGhostBlocks) {
        if (ghost.day == day) {
          dayItems.add(_CourseLayoutItem.custom(ghost));
        }
      }
    }
    for (final s in _subjects) {
      for (final c in s.courses) {
        for (final slot in c.effectiveSlots) {
          if (slot.day == day) {
            dayItems.add(_CourseLayoutItem.course(c, s, slot));
          }
        }
      }
    }

    _assignGridLanes(dayItems);

    return LayoutBuilder(
      builder: (context, colConstraints) {
        final colWidth = colConstraints.maxWidth;
        return Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: theme.textColor.withValues(alpha: 0.08))),
          ),
          child: SizedBox(
            height: (_endHour - _startHour + 1) * _hourHeight,
            child: Stack(
              children: [
                for (int hour = _startHour; hour <= _endHour; hour++)
                  Positioned(
                    top: (hour - _startHour) * _hourHeight,
                    left: 0,
                    right: 0,
                    child: Divider(height: 1, color: theme.textColor.withValues(alpha: 0.06)),
                  ),
                for (final item in dayItems)
                  item.isCustom
                      ? _buildCustomGhostGridBlock(item, colWidth, theme, isDark)
                      : _buildCourseGridBlock(item, colWidth, collidingIds, customCollidingIds, theme, isDark),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomGhostGridBlock(
    _CourseLayoutItem item,
    double totalColWidth,
    AppPalette theme,
    bool isDark,
  ) {
    final g = item.customGhost!;
    final startMin = g.startMinutes - (_startHour * 60);
    final top = (startMin / 60.0) * _hourHeight;
    final height = max(44.0, (item.durationMinutes / 60.0) * _hourHeight);
    final laneWidth = totalColWidth / item.totalColumns;
    final left = (item.columnIndex * laneWidth) + 2;

    return Positioned(
      top: top,
      left: left,
      width: max(20.0, laneWidth - 4),
      height: height,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.teal.withValues(alpha: isDark ? 0.22 : 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.teal.withValues(alpha: 0.65), width: 1.1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '👤 ${g.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? Colors.tealAccent.shade100 : Colors.teal.shade900,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              g.formatTimeRange(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: theme.textColor.withValues(alpha: 0.65), fontSize: 8.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCourseGridBlock(
    _CourseLayoutItem item,
    double totalColWidth,
    Set<String> collidingIds,
    Set<String> customCollidingIds,
    AppPalette theme,
    bool isDark,
  ) {
    final c = item.course!;
    final subj = item.subject!;
    final slot = item.slot!;
    final isSelected = _selectedCourseIds.contains(c.id);
    final isColliding = collidingIds.contains(c.id);
    final isCustomColl = customCollidingIds.contains(c.id);

    final startMin = slot.startMinutes - (_startHour * 60);
    final top = (startMin / 60.0) * _hourHeight;
    final height = max(46.0, (slot.durationMinutes / 60.0) * _hourHeight);
    final laneWidth = totalColWidth / item.totalColumns;
    final left = (item.columnIndex * laneWidth) + 2;

    Color blockBg;
    Color blockBorder;
    if ((isColliding || isCustomColl) && isSelected) {
      blockBg = theme.errorRed.withValues(alpha: isDark ? 0.35 : 0.20);
      blockBorder = theme.errorRed;
    } else if (isSelected) {
      blockBg = const Color(0xFF0F47D0).withValues(alpha: isDark ? 0.42 : 0.25);
      blockBorder = const Color(0xFF0F47D0);
    } else {
      blockBg = theme.textColor.withValues(alpha: isDark ? 0.06 : 0.04);
      blockBorder = theme.textColor.withValues(alpha: 0.12);
    }

    final displayRoom = slot.room.isNotEmpty ? slot.room : c.room;

    return Positioned(
      top: top,
      left: left,
      width: max(20.0, laneWidth - 4),
      height: height,
      child: GestureDetector(
        onTap: () => _toggleCourse(c, subj),
        onLongPress: () => _showCourseDetailsDialog(c, subj),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: blockBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: blockBorder, width: isSelected ? 1.4 : 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subj.name,
                      style: TextStyle(color: isDark ? Colors.white : theme.textColor, fontSize: 9.5, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if ((isColliding || isCustomColl) && isSelected)
                    const Icon(Icons.flash_on_rounded, color: Colors.amber, size: 11),
                ],
              ),
              Text(
                '${c.type} • $displayRoom',
                style: TextStyle(color: theme.textColor.withValues(alpha: 0.72), fontSize: 8.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomStagingBar(
    int totalCredits,
    int selectedSubjectCount,
    int courseCollisions,
    int customCollisions,
    AppPalette theme,
    bool isDark,
  ) {
    final totalCollisions = courseCollisions + customCollisions;
    final liveRegList = _subjects.where((s) => s.isRegistered).toList();
    final liveRegCount = liveRegList.isNotEmpty
        ? liveRegList.length
        : (_activeTermSnapshot?.registeredSubjectCount ?? 0);
    final liveRegCredits = liveRegList.isNotEmpty
        ? liveRegList.fold<int>(0, (sum, s) => sum + s.credits)
        : (_activeTermSnapshot?.registeredCreditSum ?? 0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: theme.rootBackground,
        border: Border(top: BorderSide(color: theme.textColor.withValues(alpha: 0.1))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      '$totalCredits kr',
                      style: TextStyle(
                        color: isDark ? Colors.white : theme.textColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'monospace',
                      ),
                    ),
                    Flexible(
                      child: Text(
                        ' ($selectedSubjectCount tárgy • ${_activePlan.name})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: theme.textColor.withValues(alpha: 0.65), fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                Text(
                  totalCollisions > 0
                      ? '⚡ $totalCollisions ütközés • Aktív: $liveRegCount tárgy ($liveRegCredits kr)'
                      : '✓ 0 ütközés • Aktív: $liveRegCount tárgy ($liveRegCredits kr)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: totalCollisions > 0 ? theme.errorRed : theme.currentClassGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F47D0),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
            icon: const Icon(Icons.save_rounded, color: Colors.white, size: 16),
            label: const Text('Mentés', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            onPressed: _showCommitDialog,
          ),
        ],
      ),
    );
  }
}
