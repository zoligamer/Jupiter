import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../Models/custom_calendar_event.dart';
import '../colors.dart';
import '../haptics.dart';
import '../storage.dart' as storage;

Future<bool?> showCustomEventEditorSheet(
  BuildContext context, {
  CustomCalendarEvent? existingEvent,
  required int currentWeekOffset,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CustomEventEditorSheet(
      existingEvent: existingEvent,
      currentWeekOffset: currentWeekOffset,
    ),
  );
}

class _CustomEventEditorSheet extends StatefulWidget {
  final CustomCalendarEvent? existingEvent;
  final int currentWeekOffset;

  const _CustomEventEditorSheet({
    this.existingEvent,
    required this.currentWeekOffset,
  });

  @override
  State<_CustomEventEditorSheet> createState() => _CustomEventEditorSheetState();
}

class _CustomEventEditorSheetState extends State<_CustomEventEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _noteController;
  late final TextEditingController _customEmojiController;

  late String _selectedEmoji;
  late String _selectedCategory;
  late int _weekday;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late CustomLoopType _loopType;
  late int _startStudyWeek;
  late DateTime _startWeekMonday;
  DateTime? _selectedExactDate;
  bool _hasEndWeek = false;
  late int _endStudyWeek;
  bool _saving = false;

  bool get _isEnglish {
    final code = (storage.DataCache.getUserSelectedLanguageCode() ?? '').toLowerCase();
    return code.startsWith('en');
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEvent;
    final defaultMonday = CustomScheduleService.getMondayForWeekOffset(widget.currentWeekOffset);
    final defaultStudyWeek = CustomScheduleService.calcStudyWeekForOffset(widget.currentWeekOffset);

    if (existing != null) {
      _titleController = TextEditingController(text: existing.title);
      _locationController = TextEditingController(text: existing.location);
      _noteController = TextEditingController(text: existing.note);
      _selectedEmoji = existing.emojiIcon;
      _selectedCategory = existing.categoryLabel;
      final isPreset = CustomCalendarEvent.presets.any((p) => p.emoji == existing.emojiIcon);
      _customEmojiController = TextEditingController(text: isPreset ? '' : existing.emojiIcon);
      _weekday = existing.weekday;
      _startTime = TimeOfDay(hour: existing.startHour, minute: existing.startMinute);
      _endTime = TimeOfDay(hour: existing.endHour, minute: existing.endMinute);
      _loopType = existing.loopType;
      _startStudyWeek = existing.startStudyWeek;
      _startWeekMonday = existing.startWeekMondayEpoch > 0
          ? _mondayOf(DateTime.fromMillisecondsSinceEpoch(existing.startWeekMondayEpoch))
          : defaultMonday;
      if (existing.targetDateEpoch != null && existing.targetDateEpoch! > 0) {
        _selectedExactDate = DateTime.fromMillisecondsSinceEpoch(existing.targetDateEpoch!);
      } else {
        _selectedExactDate = _startWeekMonday.add(Duration(days: _weekday - 1));
      }
      _hasEndWeek = existing.endStudyWeek != null;
      _endStudyWeek = existing.endStudyWeek ?? (existing.startStudyWeek + 12);
    } else {
      _titleController = TextEditingController();
      _locationController = TextEditingController();
      _noteController = TextEditingController();
      _customEmojiController = TextEditingController();
      _selectedEmoji = CustomCalendarEvent.presets.first.emoji;
      _selectedCategory = _isEnglish
          ? CustomCalendarEvent.presets.first.labelEn
          : CustomCalendarEvent.presets.first.labelHu;
      final now = DateTime.now();
      _weekday = widget.currentWeekOffset == 1 ? now.weekday.clamp(1, 7) : DateTime.monday;
      _startTime = const TimeOfDay(hour: 8, minute: 0);
      _endTime = const TimeOfDay(hour: 9, minute: 30);
      _loopType = CustomLoopType.weekly;
      _startStudyWeek = defaultStudyWeek;
      _startWeekMonday = defaultMonday;
      _selectedExactDate = defaultMonday.add(Duration(days: _weekday - 1));
      _hasEndWeek = false;
      _endStudyWeek = (defaultStudyWeek + 10).clamp(defaultStudyWeek, 52);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _noteController.dispose();
    _customEmojiController.dispose();
    super.dispose();
  }

  DateTime _mondayOf(DateTime d) {
    final clean = DateTime(d.year, d.month, d.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  int _minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _formatDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDialTime({required bool isStart}) async {
    AppHaptics.lightImpact();
    final theme = AppColors.getTheme();
    final initial = isStart ? _startTime : _endTime;

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.dial,
      helpText: isStart
          ? (_isEnglish ? 'Start time' : 'Kezdés időpontja')
          : (_isEnglish ? 'End time' : 'Befejezés időpontja'),
      cancelText: _isEnglish ? 'Cancel' : 'Mégse',
      confirmText: 'OK',
      builder: (ctx, child) {
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: Theme.of(ctx).copyWith(
              colorScheme: theme.isDark
                  ? ColorScheme.dark(
                      primary: theme.primary,
                      onPrimary: theme.onPrimary,
                      surface: theme.navbarNavibarColor,
                      onSurface: theme.textColor,
                    )
                  : ColorScheme.light(
                      primary: theme.primary,
                      onPrimary: theme.onPrimary,
                      surface: theme.rootBackground,
                      onSurface: theme.textColor,
                    ),
            ),
            child: child!,
          ),
        );
      },
    );

    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
        if (_minutesOf(_endTime) <= _minutesOf(_startTime)) {
          final nextMins = (_minutesOf(_startTime) + 90).clamp(0, 23 * 60 + 55);
          _endTime = TimeOfDay(hour: nextMins ~/ 60, minute: nextMins % 60);
        }
      } else {
        if (_minutesOf(picked) <= _minutesOf(_startTime)) {
          Fluttertoast.showToast(
            msg: _isEnglish
                ? 'End time must be after start time.'
                : 'A befejezés időpontja a kezdés után legyen!',
          );
        } else {
          _endTime = picked;
        }
      }
    });
  }

  Future<void> _pickNativeDate() async {
    AppHaptics.lightImpact();
    final theme = AppColors.getTheme();
    final initialDate = _selectedExactDate ?? _startWeekMonday.add(Duration(days: _weekday - 1));
    final now = DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: _isEnglish ? 'Select date' : 'Válassz dátumot',
      cancelText: _isEnglish ? 'Cancel' : 'Mégse',
      confirmText: 'OK',
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: theme.isDark
                ? ColorScheme.dark(
                    primary: theme.primary,
                    onPrimary: theme.onPrimary,
                    surface: theme.navbarNavibarColor,
                    onSurface: theme.textColor,
                  )
                : ColorScheme.light(
                    primary: theme.primary,
                    onPrimary: theme.onPrimary,
                    surface: theme.rootBackground,
                    onSurface: theme.textColor,
                  ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;
    final currentMonday = CustomScheduleService.getMondayForWeekOffset(1);
    final pickedMonday = _mondayOf(picked);
    final weekDiff = (pickedMonday.difference(currentMonday).inHours / (24 * 7)).round();
    final newOffset = 1 + weekDiff;

    setState(() {
      _selectedExactDate = DateTime(picked.year, picked.month, picked.day);
      _weekday = picked.weekday;
      _startWeekMonday = pickedMonday;
      _startStudyWeek = CustomScheduleService.calcStudyWeekForOffset(newOffset);
      if (_endStudyWeek < _startStudyWeek) {
        _endStudyWeek = _startStudyWeek;
      }
    });
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      Fluttertoast.showToast(
        msg: _isEnglish ? 'Please enter a title!' : 'Add meg az esemény / óra nevét!',
      );
      return;
    }
    if (_minutesOf(_endTime) <= _minutesOf(_startTime)) {
      Fluttertoast.showToast(
        msg: _isEnglish
            ? 'End time must be after start time!'
            : 'A befejezés legyen később, mint a kezdés!',
      );
      return;
    }

    setState(() => _saving = true);
    AppHaptics.mediumImpact();

    final customEmoji = _customEmojiController.text.trim();
    final finalEmoji = customEmoji.isNotEmpty ? customEmoji : _selectedEmoji;

    final targetEpoch = _loopType == CustomLoopType.once
        ? (_selectedExactDate ?? _startWeekMonday.add(Duration(days: _weekday - 1)))
            .millisecondsSinceEpoch
        : null;

    final event = CustomCalendarEvent(
      id: widget.existingEvent?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      location: _locationController.text.trim(),
      note: _noteController.text.trim(),
      emojiIcon: finalEmoji,
      categoryLabel: _selectedCategory,
      weekday: _weekday,
      startHour: _startTime.hour,
      startMinute: _startTime.minute,
      endHour: _endTime.hour,
      endMinute: _endTime.minute,
      loopType: _loopType,
      startStudyWeek: _startStudyWeek,
      endStudyWeek: (_loopType != CustomLoopType.once && _hasEndWeek)
          ? (_endStudyWeek < _startStudyWeek ? _startStudyWeek : _endStudyWeek)
          : null,
      startWeekMondayEpoch: _startWeekMonday.millisecondsSinceEpoch,
      targetDateEpoch: targetEpoch,
    );

    await CustomScheduleService.addOrUpdateEvent(event);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existingEvent;
    if (existing == null) return;
    final theme = AppColors.getTheme();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.rootBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          _isEnglish ? 'Delete custom event?' : 'Saját esemény törlése?',
          style: TextStyle(color: theme.textColor, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          _isEnglish
              ? 'Remove "${existing.title}" from your local timetable?'
              : 'Biztosan törlöd a(z) "${existing.title}" saját eseményt az órarendedből?',
          style: TextStyle(color: theme.textColor.withValues(alpha: 0.78), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_isEnglish ? 'Cancel' : 'Mégse', style: TextStyle(color: theme.textColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: theme.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_isEnglish ? 'Delete' : 'Törlés', style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      AppHaptics.mediumImpact();
      await CustomScheduleService.deleteEvent(existing.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  InputDecoration _inputDecoration(AppPalette theme, String label, String hint, IconData icon) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 19, color: theme.primary),
      labelStyle: TextStyle(color: theme.textColor.withValues(alpha: 0.72), fontSize: 13),
      hintStyle: TextStyle(color: theme.textColor.withValues(alpha: 0.35), fontSize: 13),
      filled: true,
      fillColor: theme.textColor.withValues(alpha: theme.isDark ? 0.06 : 0.04),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: theme.textColor.withValues(alpha: 0.12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: theme.textColor.withValues(alpha: 0.12)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: theme.primary, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppColors.getTheme();
    final isEdit = widget.existingEvent != null;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.90;

    final dayLabels = _isEnglish
        ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : const ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V'];

    return Container(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      decoration: BoxDecoration(
        color: theme.rootBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: theme.textColor.withValues(alpha: 0.10)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: viewInsets),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 10, 8),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _customEmojiController.text.trim().isNotEmpty
                            ? _customEmojiController.text.trim()
                            : _selectedEmoji,
                        style: const TextStyle(fontSize: 19),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit
                                ? (_isEnglish ? 'Edit custom class' : 'Saját óra szerkesztése')
                                : (_isEnglish ? 'Add custom class' : 'Saját óra hozzáadása'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            _isEnglish
                                ? 'Saved locally on device'
                                : 'Helyi esemény • Online és offline is látszik',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textColor.withValues(alpha: 0.58),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isEdit)
                      IconButton(
                        tooltip: _isEnglish ? 'Delete' : 'Törlés',
                        onPressed: _saving ? null : _confirmDelete,
                        icon: Icon(Icons.delete_outline_rounded, color: theme.errorRed),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: Icon(Icons.close_rounded, color: theme.textColor.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.textColor.withValues(alpha: 0.08)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      TextField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(color: theme.textColor, fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: _inputDecoration(
                          theme,
                          _isEnglish ? 'Subject / Event title *' : 'Tárgy / Esemény neve *',
                          _isEnglish ? 'e.g. Private tutoring, Gym' : 'pl. Magánóra, Külön angol, Sport',
                          Icons.title_rounded,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Location + Note row
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _locationController,
                              style: TextStyle(color: theme.textColor, fontSize: 13.5),
                              decoration: _inputDecoration(
                                theme,
                                _isEnglish ? 'Room / Location' : 'Terem / Helyszín',
                                _isEnglish ? 'Optional' : 'Opcionális',
                                Icons.location_on_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _noteController,
                              style: TextStyle(color: theme.textColor, fontSize: 13.5),
                              decoration: _inputDecoration(
                                theme,
                                _isEnglish ? 'Teacher / Note' : 'Oktató / Jegyzet',
                                _isEnglish ? 'Optional' : 'Opcionális',
                                Icons.person_outline_rounded,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Emoji & Type selector
                      Text(
                        _isEnglish ? 'Icon & Category' : 'Ikon és típus',
                        style: TextStyle(
                          color: theme.textColor.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ...CustomCalendarEvent.presets.map((preset) {
                            final selected = _customEmojiController.text.trim().isEmpty &&
                                _selectedEmoji == preset.emoji;
                            final label = _isEnglish ? preset.labelEn : preset.labelHu;
                            return ChoiceChip(
                              selected: selected,
                              onSelected: (_) {
                                AppHaptics.lightImpact();
                                setState(() {
                                  _customEmojiController.clear();
                                  _selectedEmoji = preset.emoji;
                                  _selectedCategory = label;
                                });
                              },
                              label: Text('${preset.emoji} $label', style: const TextStyle(fontSize: 12)),
                              selectedColor: theme.primary.withValues(alpha: 0.22),
                              backgroundColor: theme.textColor.withValues(alpha: 0.05),
                              side: BorderSide(
                                color: selected
                                    ? theme.primary
                                    : theme.textColor.withValues(alpha: 0.12),
                              ),
                              labelStyle: TextStyle(
                                color: selected ? theme.primary : theme.textColor,
                                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                              ),
                              visualDensity: VisualDensity.compact,
                            );
                          }),
                          SizedBox(
                            width: 112,
                            child: TextField(
                              controller: _customEmojiController,
                              maxLength: 4,
                              onChanged: (_) => setState(() {}),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: _isEnglish ? 'Emoji…' : 'Egyéni ✨',
                                hintStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textColor.withValues(alpha: 0.45),
                                ),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                filled: true,
                                fillColor: theme.textColor.withValues(alpha: 0.05),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  borderSide: BorderSide(color: theme.textColor.withValues(alpha: 0.15)),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Native Dial Clock Time Selection
                      Text(
                        _isEnglish ? 'Time (Dial clock)' : 'Időpont (Óraválasztó)',
                        style: TextStyle(
                          color: theme.textColor.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _TimePickerCard(
                              theme: theme,
                              label: _isEnglish ? 'Start' : 'Kezdés',
                              timeText: _formatTime(_startTime),
                              onTap: () => _pickDialTime(isStart: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _TimePickerCard(
                              theme: theme,
                              label: _isEnglish ? 'End' : 'Befejezés',
                              timeText: _formatTime(_endTime),
                              onTap: () => _pickDialTime(isStart: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Loop type
                      Text(
                        _isEnglish ? 'Repeat / Loop type' : 'Ismétlődés típusa',
                        style: TextStyle(
                          color: theme.textColor.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: CustomLoopType.values.map((loop) {
                          final selected = _loopType == loop;
                          return ChoiceChip(
                            selected: selected,
                            onSelected: (_) {
                              AppHaptics.lightImpact();
                              setState(() => _loopType = loop);
                            },
                            label: Text(
                              CustomCalendarEvent.loopTypeLabel(loop, isEnglish: _isEnglish),
                              style: const TextStyle(fontSize: 12),
                            ),
                            selectedColor: theme.primary.withValues(alpha: 0.22),
                            backgroundColor: theme.textColor.withValues(alpha: 0.05),
                            side: BorderSide(
                              color: selected
                                  ? theme.primary
                                  : theme.textColor.withValues(alpha: 0.12),
                            ),
                            labelStyle: TextStyle(
                              color: selected ? theme.primary : theme.textColor,
                              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                            ),
                            visualDensity: VisualDensity.compact,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Day of week selector (for repeating modes)
                      if (_loopType != CustomLoopType.once) ...[
                        Text(
                          _isEnglish ? 'Day of week' : 'A hét napja',
                          style: TextStyle(
                            color: theme.textColor.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: List.generate(7, (idx) {
                            final dayNum = idx + 1;
                            final selected = _weekday == dayNum;
                            return ChoiceChip(
                              selected: selected,
                              onSelected: (_) {
                                AppHaptics.lightImpact();
                                setState(() {
                                  _weekday = dayNum;
                                  _selectedExactDate = _startWeekMonday.add(Duration(days: dayNum - 1));
                                });
                              },
                              label: Text(dayLabels[idx], style: const TextStyle(fontSize: 12)),
                              selectedColor: theme.primary,
                              backgroundColor: theme.textColor.withValues(alpha: 0.06),
                              labelStyle: TextStyle(
                                color: selected ? theme.onPrimary : theme.textColor,
                                fontWeight: FontWeight.w700,
                              ),
                              visualDensity: VisualDensity.compact,
                            );
                          }),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Calendar / Week selector card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.textColor.withValues(alpha: 0.045),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: theme.textColor.withValues(alpha: 0.10)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _pickNativeDate,
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_month_rounded, color: theme.primary, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _loopType == CustomLoopType.once
                                              ? (_isEnglish ? 'Date (Calendar)' : 'Dátum (Naptár)')
                                              : (_isEnglish ? 'Starting week' : 'Kezdőhét (Naptár)'),
                                          style: TextStyle(
                                            color: theme.textColor.withValues(alpha: 0.65),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        Text(
                                          '${_formatDate(_selectedExactDate ?? _startWeekMonday.add(Duration(days: _weekday - 1)))} • $_startStudyWeek. ${_isEnglish ? 'study week' : 'oktatási hét'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: theme.textColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.edit_calendar_rounded, color: theme.primary, size: 18),
                                ],
                              ),
                            ),
                            if (_loopType != CustomLoopType.once) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _isEnglish ? 'Set end week limit' : 'Záróhét korlátozása',
                                      style: TextStyle(
                                        color: theme.textColor.withValues(alpha: 0.8),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: _hasEndWeek,
                                    activeTrackColor: theme.primary,
                                    onChanged: (v) {
                                      AppHaptics.lightImpact();
                                      setState(() {
                                        _hasEndWeek = v;
                                        if (v && _endStudyWeek < _startStudyWeek) {
                                          _endStudyWeek = _startStudyWeek + 10;
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                              if (_hasEndWeek)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _isEnglish
                                          ? 'Until week $_endStudyWeek'
                                          : 'Meddig: $_endStudyWeek. hétig',
                                      style: TextStyle(
                                        color: theme.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          onPressed: _endStudyWeek > _startStudyWeek
                                              ? () => setState(() => _endStudyWeek--)
                                              : null,
                                          icon: const Icon(Icons.remove_circle_outline_rounded),
                                        ),
                                        Text(
                                          '$_endStudyWeek',
                                          style: TextStyle(
                                            color: theme.textColor,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          onPressed: _endStudyWeek < 52
                                              ? () => setState(() => _endStudyWeek++)
                                              : null,
                                          icon: const Icon(Icons.add_circle_outline_rounded),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Save footer button
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(isEdit ? Icons.save_rounded : Icons.add_rounded),
                    label: Text(
                      isEdit
                          ? (_isEnglish ? 'Save changes' : 'Módosítások mentése')
                          : (_isEnglish ? 'Add to timetable' : 'Hozzáadás az órarendhez'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimePickerCard extends StatelessWidget {
  final AppPalette theme;
  final String label;
  final String timeText;
  final VoidCallback onTap;

  const _TimePickerCard({
    required this.theme,
    required this.label,
    required this.timeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.textColor.withValues(alpha: theme.isDark ? 0.06 : 0.04),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.primary.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time_rounded, color: theme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.65),
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      timeText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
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
}
