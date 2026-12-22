import 'package:flutter/material.dart';
import '../Models/subject_registration_models.dart';
import '../colors.dart';
import '../haptics.dart';

class SolverSheetResult {
  final Set<String> selectedCourseIds;
  final bool saveAsNewPlan;

  const SolverSheetResult({
    required this.selectedCourseIds,
    required this.saveAsNewPlan,
  });
}

Future<SolverSheetResult?> showSubjectPlannerSolverSheet(
  BuildContext context, {
  required List<SubjectData> allSubjects,
  required Set<String> currentSelectedCourseIds,
  required List<PlannerCustomGhostBlock> customBlocks,
  Future<List<SubjectData>> Function(List<SubjectData> missingSubjects)? onLoadMissingCourses,
}) {
  return showModalBottomSheet<SolverSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SubjectPlannerSolverSheet(
      allSubjects: allSubjects,
      currentSelectedCourseIds: currentSelectedCourseIds,
      customBlocks: customBlocks,
      onLoadMissingCourses: onLoadMissingCourses,
    ),
  );
}

class _SubjectPlannerSolverSheet extends StatefulWidget {
  final List<SubjectData> allSubjects;
  final Set<String> currentSelectedCourseIds;
  final List<PlannerCustomGhostBlock> customBlocks;
  final Future<List<SubjectData>> Function(List<SubjectData> missingSubjects)? onLoadMissingCourses;

  const _SubjectPlannerSolverSheet({
    required this.allSubjects,
    required this.currentSelectedCourseIds,
    required this.customBlocks,
    this.onLoadMissingCourses,
  });

  @override
  State<_SubjectPlannerSolverSheet> createState() => _SubjectPlannerSolverSheetState();
}

class _SubjectPlannerSolverSheetState extends State<_SubjectPlannerSolverSheet> {
  late List<SubjectData> _subjects;
  late Set<String> _targetSubjectIds;
  bool _avoidFriday = false;
  bool _avoidEarlyMorning = false;
  bool _minimizeGaps = true;
  bool _skipFullCourses = true;
  bool _respectCustomEvents = true;
  bool _isLoadingCourses = false;
  List<PlannerGeneratedSolution> _solutions = [];
  bool _hasSearched = false;

  static const _dayShort = ['Hétfő', 'Kedd', 'Szerda', 'Csüt.', 'Péntek'];

  @override
  void initState() {
    super.initState();
    _subjects = List<SubjectData>.from(widget.allSubjects);
    _targetSubjectIds = <String>{};
    for (final s in _subjects) {
      final hasSel = s.courses.any((c) => widget.currentSelectedCourseIds.contains(c.id));
      if (hasSel || s.isRegistered) {
        _targetSubjectIds.add(s.id);
      }
    }
    if (_targetSubjectIds.isEmpty) {
      for (final s in _subjects.where((s) => !s.isCompleted && (s.courses.isNotEmpty || s.neptunSubjectId.isNotEmpty))) {
        _targetSubjectIds.add(s.id);
      }
    }
    _runSolver();
  }

  List<SubjectData> get _missingCourseTargets => _subjects
      .where((s) => _targetSubjectIds.contains(s.id) && !s.coursesLoaded && s.neptunSubjectId.isNotEmpty)
      .toList();

  Future<void> _fetchTargetCoursesAndResolve() async {
    final missing = _missingCourseTargets;
    if (missing.isEmpty || widget.onLoadMissingCourses == null || _isLoadingCourses) return;
    AppHaptics.mediumImpact();
    setState(() => _isLoadingCourses = true);
    try {
      final updatedList = await widget.onLoadMissingCourses!(missing);
      if (!mounted) return;
      setState(() {
        _subjects = updatedList;
      });
      _runSolver();
    } finally {
      if (mounted) setState(() => _isLoadingCourses = false);
    }
  }

  void _runSolver() {
    final targets = _subjects.where((s) => _targetSubjectIds.contains(s.id)).toList();
    final res = SubjectPlannerSolver.solve(
      targetSubjects: targets,
      customBlocks: widget.customBlocks,
      prefs: PlannerSolverPreferences(
        avoidFriday: _avoidFriday,
        avoidEarlyMorning: _avoidEarlyMorning,
        minimizeGaps: _minimizeGaps,
        skipFullCourses: _skipFullCourses,
        respectCustomEvents: _respectCustomEvents,
      ),
      maxResults: 8,
    );
    setState(() {
      _solutions = res;
      _hasSearched = true;
    });
  }

  String _formatMinutes(int mins) {
    final h = (mins ~/ 60).toString().padLeft(2, '0');
    final m = (mins % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final maxH = MediaQuery.of(context).size.height * 0.90;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: BoxDecoration(
        color: theme.rootBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.10)),
      ),
      child: SafeArea(
        top: false,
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
              padding: const EdgeInsets.fromLTRB(18, 6, 10, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F47D0).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF0F47D0), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Automata Órarend-Generáló',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? Colors.white : theme.textColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        Text(
                          'Ütközésmentes kurzuskombinációk preferenciák szerint',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textColor.withValues(alpha: 0.58),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: theme.textColor.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: theme.textColor.withValues(alpha: 0.08)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '1. Ütemezendő tárgyak (${_targetSubjectIds.length} db)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textColor.withValues(alpha: 0.78),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (_missingCourseTargets.isNotEmpty && widget.onLoadMissingCourses != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: _isLoadingCourses ? null : _fetchTargetCoursesAndResolve,
                            icon: _isLoadingCourses
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Icon(Icons.download_rounded, size: 14, color: theme.primary),
                            label: Text(
                              _isLoadingCourses
                                  ? 'Betöltés...'
                                  : 'Alternatív kurzusok (${_missingCourseTargets.length})',
                              style: TextStyle(color: theme.primary, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _subjects.map((s) {
                        final selected = _targetSubjectIds.contains(s.id);
                        return FilterChip(
                          selected: selected,
                          onSelected: (v) {
                            AppHaptics.lightImpact();
                            setState(() {
                              if (v) {
                                _targetSubjectIds.add(s.id);
                              } else {
                                _targetSubjectIds.remove(s.id);
                              }
                            });
                            _runSolver();
                          },
                          label: Text(
                            '${s.name} (${s.credits} kr)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                              color: selected ? Colors.white : theme.textColor,
                            ),
                          ),
                          selectedColor: const Color(0xFF0F47D0),
                          backgroundColor: theme.textColor.withValues(alpha: 0.05),
                          checkmarkColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '2. Szempontok és korlátok',
                      style: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.78),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _PrefChip(
                          label: '🏖️ Szabad péntek',
                          selected: _avoidFriday,
                          onTap: () {
                            _avoidFriday = !_avoidFriday;
                            _runSolver();
                          },
                        ),
                        _PrefChip(
                          label: '🌅 Ne legyen 8-kor óra',
                          selected: _avoidEarlyMorning,
                          onTap: () {
                            _avoidEarlyMorning = !_avoidEarlyMorning;
                            _runSolver();
                          },
                        ),
                        _PrefChip(
                          label: '⚡ Kevés lyukasóra',
                          selected: _minimizeGaps,
                          onTap: () {
                            _minimizeGaps = !_minimizeGaps;
                            _runSolver();
                          },
                        ),
                        _PrefChip(
                          label: '🚫 Betelt kurzusok kizárása',
                          selected: _skipFullCourses,
                          onTap: () {
                            _skipFullCourses = !_skipFullCourses;
                            _runSolver();
                          },
                        ),
                        if (widget.customBlocks.isNotEmpty)
                          _PrefChip(
                            label: '👤 Saját órák védelme (${widget.customBlocks.length})',
                            selected: _respectCustomEvents,
                            onTap: () {
                              _respectCustomEvents = !_respectCustomEvents;
                              _runSolver();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '3. Talált ütközésmentes kombinációk (${_solutions.length})',
                      style: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.78),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_hasSearched && _solutions.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.errorRed.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: theme.errorRed.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'A kijelölt tárgyak és korlátok mellett nem találtam ütközésmentes órarendet. Próbálj lazítani a preferenciákon vagy válassz kevesebb tárgyat!',
                          style: TextStyle(color: theme.errorRed, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      )
                    else
                      for (int i = 0; i < _solutions.length; i++)
                        _buildSolutionCard(context, i, _solutions[i], theme, isDark),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSolutionCard(
    BuildContext context,
    int index,
    PlannerGeneratedSolution sol,
    AppPalette theme,
    bool isDark,
  ) {
    final freeText = sol.freeWeekdays.isEmpty
        ? 'Nincs teljesen szabad nap'
        : 'Szabad: ${sol.freeWeekdays.map((d) => _dayShort[d]).join(', ')}';
    final gapHours = (sol.totalGapMinutes / 60).toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.textColor.withValues(alpha: isDark ? 0.06 : 0.035),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: index == 0 ? theme.currentClassGreen.withValues(alpha: 0.5) : theme.textColor.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: index == 0 ? theme.currentClassGreen : const Color(0xFF0F47D0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  index == 0 ? '★ Legjobb #1' : 'Variáció #${index + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${sol.totalCredits} kr • ${sol.courses.length} kurzus',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: theme.textColor, fontWeight: FontWeight.bold, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$freeText • Lyukasóra: ~${gapHours}ó • Legkorábbi: ${_formatMinutes(sol.earliestStartMinutes)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: theme.textColor.withValues(alpha: 0.7), fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: theme.primary.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: () {
                    AppHaptics.mediumImpact();
                    Navigator.pop(
                      context,
                      SolverSheetResult(selectedCourseIds: sol.selectedCourseIds, saveAsNewPlan: false),
                    );
                  },
                  child: Text(
                    'Aktív tervbe',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.primary, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F47D0),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: () {
                    AppHaptics.mediumImpact();
                    Navigator.pop(
                      context,
                      SolverSheetResult(selectedCourseIds: sol.selectedCourseIds, saveAsNewPlan: true),
                    );
                  },
                  child: const Text(
                    'Új tervként (+)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrefChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PrefChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppColors.getTheme();
    return ChoiceChip(
      selected: selected,
      onSelected: (_) {
        AppHaptics.lightImpact();
        onTap();
      },
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selectedColor: theme.primary.withValues(alpha: 0.22),
      backgroundColor: theme.textColor.withValues(alpha: 0.05),
      side: BorderSide(
        color: selected ? theme.primary : theme.textColor.withValues(alpha: 0.12),
      ),
      labelStyle: TextStyle(
        color: selected ? theme.primary : theme.textColor,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
