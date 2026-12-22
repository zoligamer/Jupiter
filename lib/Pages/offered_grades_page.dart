import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../API/api_coms.dart';
import '../colors.dart';
import '../haptics.dart';
import '../language.dart';
import '../storage.dart' as storage;
import '../Widgets/widget_data_service.dart';
import 'main_page.dart';

class OfferedGradesPage extends StatefulWidget {
  const OfferedGradesPage({super.key});

  @override
  State<OfferedGradesPage> createState() => _OfferedGradesPageState();
}

class _OfferedGradesPageState extends State<OfferedGradesPage> {
  List<OfferedGradeItem> _items = [];
  bool _isLoading = true;
  bool _isOfflineView = false;
  String? _submittingId;

  @override
  void initState() {
    super.initState();
    _loadFromCache();
    _fetchData();
  }

  void _loadFromCache() {
    final cached = OfferedGradesRequest.getCachedOfferedGrades();
    if (cached.isNotEmpty) {
      _items = cached;
      _isLoading = false;
    }
  }

  Future<void> _fetchData({bool isRefresh = false}) async {
    if (isRefresh) {
      AppHaptics.lightImpact();
    }

    await storage.DataCache.checkAndRefreshNetwork();
    final hasNetwork = storage.DataCache.getHasNetwork();
    final allowAuto = storage.DataCache.isAutoNetworkAllowed();

    if (!hasNetwork || (!isRefresh && !allowAuto)) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isOfflineView = true;
        });
      }
      if (isRefresh && !hasNetwork) {
        Fluttertoast.showToast(msg: AppStrings.getLanguagePack().offeredGrades_OfflineNotice);
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isOfflineView = false;
        if (_items.isEmpty) {
          _isLoading = true;
        }
      });
    }

    final fetched = await OfferedGradesRequest.getOfferedGrades(includeDetails: true);
    if (fetched != null) {
      // Mark viewed offered grade IDs as claimed so no redundant notification fires later
      await storage.DataCache.claimNewOfferedGradeNotificationIds(
        allIds: fetched.map((e) => e.id).where((id) => id.isNotEmpty).toList(),
        pendingIds: fetched.where((e) => e.isPending && e.id.isNotEmpty).map((e) => e.id).toList(),
      );
      if (mounted) {
        setState(() {
          _items = fetched;
          _isLoading = false;
        });
      }
    } else if (mounted) {
      setState(() {
        _isLoading = false;
        _isOfflineView = _items.isNotEmpty;
      });
    }
  }

  String _formatDate(String raw) {
    if (raw.isEmpty) return '-';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final y = parsed.year.toString();
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$y.$m.$d $hh:$mm';
  }

  String _localizedStatus(OfferedGradeItem item, LanguagePack lang) {
    if (item.offeredGradeStatus.trim().isNotEmpty &&
        storage.DataCache.getUserSelectedLanguageCode() == 'hu') {
      return item.offeredGradeStatus.trim();
    }
    if (item.isAccepted) return lang.offeredGrades_StatusAccepted;
    if (item.isRejected) return lang.offeredGrades_StatusRejected;
    return lang.offeredGrades_StatusOffered;
  }

  Color _statusColor(OfferedGradeItem item, AppPalette theme) {
    if (item.isAccepted) return theme.currentClassGreen;
    if (item.isRejected) return theme.errorRed;
    return const Color(0xFFF59E0B);
  }

  Future<void> _confirmAndRespond(OfferedGradeItem item, bool accept) async {
    if (_submittingId != null) return;
    if (!accept && !OfferedGradesRequest.isRejectionContractVerified) {
      Fluttertoast.showToast(
        msg: 'Az elutasítás API-végpontja nincs ellenőrizve a jelenlegi Burp-logokban, így biztonsági okokból nem küldünk spekulatív kérést.',
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }
    final lang = AppStrings.getLanguagePack();
    final theme = AppColors.getTheme();

    final title = accept ? lang.offeredGrades_AcceptConfirmTitle : lang.offeredGrades_RejectConfirmTitle;
    final desc = AppStrings.getStringWithParams(
      accept ? lang.offeredGrades_AcceptConfirmDesc : lang.offeredGrades_RejectConfirmDesc,
      [item.subjectName, item.result],
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.rootBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          title,
          style: TextStyle(color: theme.textColor, fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: SingleChildScrollView(
          child: Text(
            desc,
            style: TextStyle(color: theme.textColor.withValues(alpha: 0.85), fontSize: 14, height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              lang.popup_2fa_cancel,
              style: TextStyle(color: theme.textColor.withValues(alpha: 0.7)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accept ? theme.currentClassGreen : theme.errorRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(accept ? lang.offeredGrades_Accept : lang.offeredGrades_Reject),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    AppHaptics.mediumImpact();
    setState(() {
      _submittingId = item.id;
    });

    ({OfferedGradeItem? updated, String? errorMessage}) res = (updated: null, errorMessage: null);
    try {
      res = accept
          ? await OfferedGradesRequest.acceptOfferedGrade(item.id)
          : await OfferedGradesRequest.acceptOrRejectOfferedGrade(
              indexLineEntryId: item.id,
              accept: false,
            );
    } finally {
      if (mounted) {
        setState(() {
          _submittingId = null;
          if (res.updated != null) {
            final idx = _items.indexWhere((e) => e.id == item.id);
            if (idx != -1) {
              _items[idx] = res.updated!;
            } else {
              _items.insert(0, res.updated!);
            }
          }
        });
      }
    }

    if (!mounted) return;

    if (res.updated != null) {
      Fluttertoast.showToast(
        msg: accept ? lang.offeredGrades_ActionSuccessAccepted : lang.offeredGrades_ActionSuccessRejected,
      );
      await WidgetDataService.updateAllWidgets();
      await HomePageState.refreshMarkbookFromExternal();
      await _fetchData(isRefresh: true);
    } else {
      Fluttertoast.showToast(
        msg: '${lang.offeredGrades_ActionFailed}: ${res.errorMessage ?? ""}',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppColors.getTheme();
    final isDark = AppColors.isDarktheme();
    final lang = AppStrings.getLanguagePack();

    final pending = _items.where((e) => e.isPending).toList();
    final processed = _items.where((e) => !e.isPending).toList();

    return Scaffold(
      backgroundColor: theme.rootBackground,
      appBar: AppBar(
        backgroundColor: theme.secondary,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: theme.textColor, size: 20),
          onPressed: () {
            AppHaptics.lightImpact();
            Navigator.pop(context);
          },
        ),
        title: Text(
          lang.offeredGrades_Title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: theme.textColor, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: theme.textColor),
            onPressed: _isLoading ? null : () => _fetchData(isRefresh: true),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _fetchData(isRefresh: true),
          color: theme.primary,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.primary.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline_rounded, color: theme.primary, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                lang.offeredGrades_DecisionWarning,
                                softWrap: true,
                                style: TextStyle(
                                  color: theme.textColor.withValues(alpha: 0.85),
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isOfflineView) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.cloud_off_rounded, color: Color(0xFFF59E0B), size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  lang.offeredGrades_OfflineNotice,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.textColor.withValues(alpha: 0.85),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_isLoading && _items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: theme.primary),
                  ),
                )
              else if (_items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium_outlined,
                            size: 54,
                            color: theme.textColor.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            lang.offeredGrades_Empty,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.textColor.withValues(alpha: 0.7),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            lang.offeredGrades_Subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.textColor.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (pending.isNotEmpty) ...[
                        _buildSectionTitle(
                          AppStrings.getStringWithParams(
                            lang.offeredGrades_PendingSection,
                            [pending.length],
                          ),
                          const Color(0xFFF59E0B),
                          theme,
                        ),
                        ...pending.map((item) => _buildOfferedCard(item, theme, isDark, lang)),
                      ],
                      if (processed.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildSectionTitle(
                          AppStrings.getStringWithParams(
                            lang.offeredGrades_ProcessedSection,
                            [processed.length],
                          ),
                          theme.currentClassGreen,
                          theme,
                        ),
                        ...processed.map((item) => _buildOfferedCard(item, theme, isDark, lang)),
                      ],
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String label, Color accent, AppPalette theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8, left: 2, right: 2),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.textColor.withValues(alpha: 0.85),
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfferedCard(
    OfferedGradeItem item,
    AppPalette theme,
    bool isDark,
    LanguagePack lang,
  ) {
    final statusColor = _statusColor(item, theme);
    final statusLabel = _localizedStatus(item, lang);
    final isSubmittingThis = _submittingId == item.id;
    final maxMetaWidth = (MediaQuery.sizeOf(context).width - 64).clamp(160.0, 600.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? theme.secondary.withValues(alpha: 0.48)
            : theme.secondary.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: item.isPending
              ? statusColor.withValues(alpha: 0.55)
              : theme.textColor.withValues(alpha: 0.12),
          width: item.isPending ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top badges row (grade + status pill) safely constrained against overflow
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.primary.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    item.result.isNotEmpty ? item.result : '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.primary,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: statusColor.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.subjectName.isNotEmpty ? item.subjectName : item.subjectCode,
            softWrap: true,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.textColor,
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              height: 1.25,
            ),
          ),
          if (item.subjectCode.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              item.subjectCode,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.textColor.withValues(alpha: 0.58),
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              if (item.tutor.isNotEmpty)
                _buildMetaChip(
                  Icons.person_outline_rounded,
                  '${lang.offeredGrades_TutorLabel}: ${item.tutor}',
                  theme,
                  maxMetaWidth,
                ),
              if (item.resultDate.isNotEmpty)
                _buildMetaChip(
                  Icons.event_rounded,
                  '${lang.offeredGrades_DateLabel}: ${_formatDate(item.resultDate)}',
                  theme,
                  maxMetaWidth,
                ),
              if (item.typeName.isNotEmpty)
                _buildMetaChip(
                  Icons.bookmark_border_rounded,
                  '${lang.offeredGrades_TypeLabel}: ${item.typeName}',
                  theme,
                  maxMetaWidth,
                ),
              if (item.term.isNotEmpty)
                _buildMetaChip(
                  Icons.calendar_today_rounded,
                  '${lang.offeredGrades_TermLabel}: ${item.term}',
                  theme,
                  maxMetaWidth,
                ),
            ],
          ),
          if (item.alreadySignedInToAnExam && item.isPending) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      lang.offeredGrades_ExamWarning,
                      softWrap: true,
                      style: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (item.isPending) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: OfferedGradesRequest.isRejectionContractVerified
                        ? lang.offeredGrades_Reject
                        : 'Elutasítás API-végpont még nem ellenőrzött',
                    child: OutlinedButton(
                      onPressed: (_submittingId != null || !OfferedGradesRequest.isRejectionContractVerified)
                          ? null
                          : () => _confirmAndRespond(item, false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        side: BorderSide(
                          color: OfferedGradesRequest.isRejectionContractVerified
                              ? theme.errorRed.withValues(alpha: 0.7)
                              : theme.textColor.withValues(alpha: 0.25),
                        ),
                        foregroundColor: theme.errorRed,
                        disabledForegroundColor: theme.textColor.withValues(alpha: 0.45),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.close_rounded, size: 17),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              lang.offeredGrades_Reject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: (_submittingId != null || item.alreadySignedInToAnExam)
                        ? null
                        : () => _confirmAndRespond(item, true),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      backgroundColor: theme.currentClassGreen,
                      disabledBackgroundColor: theme.textColor.withValues(alpha: 0.14),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: isSubmittingThis
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_rounded, size: 17),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  lang.offeredGrades_Accept,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label, AppPalette theme, double maxWidth) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.textColor.withValues(alpha: 0.55)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.textColor.withValues(alpha: 0.72),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
