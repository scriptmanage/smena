import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// Day event editor modal matching `inspo/Dropped Image (10).png`:
/// light-gray header bar (`Чт, 24 дек. | 1 ч`), dark form rows, stacked
/// `Заметки`/`Место` rounded boxes, bottom `+ Добавить еще` + trash icon,
/// and floating `Закрыть` pill below the card.
Future<void> showEventEditorModal(
  BuildContext context, {
  required SmenaStore store,
  required String dateKey,
  CalendarEvent? existingEvent,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => EventEditorModal(
      store: store,
      initialDateKey: existingEvent?.dateKey ?? dateKey,
      existingEvent: existingEvent,
    ),
  );
}

class EventEditorModal extends StatefulWidget {
  const EventEditorModal({
    super.key,
    required this.store,
    required this.initialDateKey,
    this.existingEvent,
  });

  final SmenaStore store;
  final String initialDateKey;
  final CalendarEvent? existingEvent;

  @override
  State<EventEditorModal> createState() => _EventEditorModalState();
}

class _EventEditorModalState extends State<EventEditorModal> {
  late String _dateKey;
  late bool _isAllDay;
  late int _startMinutes;
  late int _endMinutes;
  late EventRecurrence _recurrence;
  late String _calendarId;
  int? _reminderMinutes;
  late int _colorValue;

  late TextEditingController _titleController;
  late TextEditingController _notesController;
  late TextEditingController _locationController;

  String? _editingId;

  @override
  void initState() {
    super.initState();
    _initFromEvent(widget.existingEvent, widget.initialDateKey);
  }

  void _initFromEvent(CalendarEvent? evt, String dateKey) {
    _editingId = evt?.id;
    _dateKey = evt?.dateKey ?? dateKey;
    _isAllDay = evt?.isAllDay ?? false;
    _startMinutes = evt?.startMinutes ?? 12 * 60; // 12:00
    _endMinutes = evt?.endMinutes ?? 13 * 60; // 13:00
    _recurrence = evt?.recurrence ?? EventRecurrence.none;
    _calendarId = evt?.calendarId ??
        (widget.store.calendars.isNotEmpty
            ? widget.store.calendars.first.id
            : 'cal_events');
    _reminderMinutes = evt?.reminderMinutes;
    _colorValue = evt?.colorValue ??
        widget.store.calendarById(_calendarId)?.colorValue ??
        SmenaTheme.accentBlue.toARGB32();

    _titleController = TextEditingController(text: evt?.title ?? '');
    _notesController = TextEditingController(text: evt?.notes ?? '');
    _locationController = TextEditingController(text: evt?.location ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  String _formatHeaderDate(String key, SmenaL10n l10n) {
    final dt = DateKeyUtils.parseDateKey(key);
    final wd = l10n.weekdayShort(dt.weekday);
    final m = l10n.monthShort(dt.month);
    return '$wd, ${dt.day} $m.';
  }

  String _formatDurationText(SmenaL10n l10n) {
    if (_isAllDay) return l10n.allDay;
    var diff = _endMinutes - _startMinutes;
    if (diff <= 0) diff += 1440;
    return l10n.formatDuration(diff);
  }

  bool _hasContent() {
    return _titleController.text.trim().isNotEmpty ||
        _notesController.text.trim().isNotEmpty ||
        _locationController.text.trim().isNotEmpty;
  }

  void _saveCurrentEvent() {
    final rawTitle = _titleController.text.trim();
    final hasAny = rawTitle.isNotEmpty ||
        _notesController.text.trim().isNotEmpty ||
        _locationController.text.trim().isNotEmpty;
    if (!hasAny && _editingId == null) return;

    final l10n = widget.store.l10n;
    final title = rawTitle.isEmpty
        ? (l10n.isRu ? 'Без названия' : 'Untitled')
        : rawTitle;
    final cal = widget.store.calendarById(_calendarId);
    final event = CalendarEvent(
      id: _editingId ?? '',
      calendarId: _calendarId,
      title: title,
      dateKey: _dateKey,
      isAllDay: _isAllDay,
      startMinutes: _startMinutes,
      endMinutes: _endMinutes,
      recurrence: _recurrence,
      reminderMinutes: _reminderMinutes,
      notes: _notesController.text.trim(),
      location: _locationController.text.trim(),
      colorValue: cal?.colorValue ?? _colorValue,
    );

    if (_editingId != null && _editingId!.isNotEmpty) {
      widget.store.updateEvent(event);
    } else {
      widget.store.addEvent(event);
    }
  }

  void _handleCloseAndSave() {
    if (_hasContent() || _editingId != null) {
      _saveCurrentEvent();
    }
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
    Navigator.of(context).pop();
  }

  void _handleAddAnother() {
    if (_hasContent() || _editingId != null) {
      _saveCurrentEvent();
    }
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _titleController.dispose();
      _notesController.dispose();
      _locationController.dispose();
      _initFromEvent(null, _dateKey);
    });
  }

  void _handleDelete() {
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_editingId != null && _editingId!.isNotEmpty) {
      widget.store.deleteEvent(_editingId!);
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    final initial = DateKeyUtils.parseDateKey(_dateKey);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() => _dateKey = DateKeyUtils.toDateKey(picked));
    }
  }

  Future<void> _pickStartTime() async {
    if (_isAllDay) {
      await _pickDate();
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _startMinutes ~/ 60,
        minute: _startMinutes % 60,
      ),
    );
    if (picked != null) {
      final newStart = picked.hour * 60 + picked.minute;
      final duration = (_endMinutes - _startMinutes) > 0
          ? (_endMinutes - _startMinutes)
          : 60;
      setState(() {
        _startMinutes = newStart;
        _endMinutes = (newStart + duration) % 1440;
      });
    }
  }

  Future<void> _pickEndTime() async {
    if (_isAllDay) {
      await _pickDate();
      return;
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _endMinutes ~/ 60,
        minute: _endMinutes % 60,
      ),
    );
    if (picked != null) {
      setState(() {
        _endMinutes = picked.hour * 60 + picked.minute;
      });
    }
  }

  void _pickRecurrence() {
    final l10n = widget.store.l10n;
    final colors = SmenaColors.of(context);
    showModalBottomSheet<EventRecurrence>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final rec in EventRecurrence.values)
                ListTile(
                  title: Text(
                    rec == EventRecurrence.none
                        ? (l10n.isRu ? 'Никогда' : 'Never')
                        : l10n.recurrenceLabel(rec.name),
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  trailing: _recurrence == rec
                      ? Icon(Icons.check_rounded, color: colors.accentBlue)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(rec),
                ),
            ],
          ),
        ),
      ),
    ).then((picked) {
      if (picked != null) setState(() => _recurrence = picked);
    });
  }

  void _pickCalendar() {
    final colors = SmenaColors.of(context);
    final calendars = widget.store.calendars;
    showModalBottomSheet<ExternalCalendar>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final cal in calendars)
                ListTile(
                  leading: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Color(cal.colorValue),
                      shape: BoxShape.circle,
                    ),
                  ),
                  title: Text(
                    cal.name,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  trailing: _calendarId == cal.id
                      ? Icon(Icons.check_rounded, color: colors.accentBlue)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(cal),
                ),
            ],
          ),
        ),
      ),
    ).then((picked) {
      if (picked != null) {
        setState(() {
          _calendarId = picked.id;
          _colorValue = picked.colorValue;
        });
      }
    });
  }

  void _pickReminder() {
    final l10n = widget.store.l10n;
    final colors = SmenaColors.of(context);
    final options = <(int?, String)>[
      (null, l10n.none),
      (0, l10n.isRu ? 'В момент события' : 'At time of event'),
      (15, l10n.isRu ? 'За 15 мин' : '15 min before'),
      (30, l10n.isRu ? 'За 30 мин' : '30 min before'),
      (60, l10n.isRu ? 'За 1 ч' : '1 hour before'),
      (1440, l10n.isRu ? 'За 1 день' : '1 day before'),
    ];
    showModalBottomSheet<int?>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final opt in options)
                ListTile(
                  title: Text(
                    opt.$2,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  trailing: _reminderMinutes == opt.$1
                      ? Icon(Icons.check_rounded, color: colors.accentBlue)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(opt.$1 ?? -1),
                ),
            ],
          ),
        ),
      ),
    ).then((picked) {
      if (picked != null) {
        setState(() => _reminderMinutes = picked < 0 ? null : picked);
      }
    });
  }

  String _reminderLabel(SmenaL10n l10n) {
    final m = _reminderMinutes;
    if (m == null) return l10n.none;
    if (m == 0) return l10n.isRu ? 'В момент' : 'At time';
    if (m >= 1440) return l10n.isRu ? 'За 1 д' : '1d before';
    if (m >= 60) return l10n.isRu ? 'За ${m ~/ 60} ч' : '${m ~/ 60}h before';
    return l10n.isRu ? 'За $m мин' : '${m}m before';
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = widget.store.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final use24h = widget.store.settings.use24HourFormat;

    final cardBg = isDark ? const Color(0xFF1C1C1E) : colors.surfaceCard;
    final headerBg = isDark ? const Color(0xFFD6D6DA) : const Color(0xFFE5E5EA);
    const headerText = Color(0xFF2C2C2E);
    final dividerColor = isDark ? const Color(0xFF333336) : colors.divider;
    final fieldBg = isDark ? const Color(0xFF19191B) : colors.surfaceElevated;
    final activeCal = widget.store.calendarById(_calendarId);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      elevation: 0,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Main modal card matching inspo/Dropped Image (10).png
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? const Color(0x22FFFFFF) : colors.glassBorder,
                  width: 0.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.16),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Light gray top header bar (`Чт, 24 дек. | 1 ч`)
                  InkWell(
                    onTap: _pickDate,
                    child: Container(
                      width: double.infinity,
                      color: headerBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Text(
                            _formatHeaderDate(_dateKey, l10n),
                            style: const TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: headerText,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatDurationText(l10n),
                            style: const TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: headerText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Form rows
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Название
                        _FormRow(
                          label: l10n.isRu ? 'Название' : 'Title',
                          colors: colors,
                          trailing: Expanded(
                            child: TextField(
                              controller: _titleController,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 16,
                                color: colors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText: l10n.isRu ? 'Без названия' : 'Untitled',
                                hintStyle: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 16,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Весь день
                        _FormRow(
                          label: l10n.allDay,
                          colors: colors,
                          trailing: Switch(
                            value: _isAllDay,
                            onChanged: (val) => setState(() => _isAllDay = val),
                            activeThumbColor: Colors.white,
                            activeTrackColor: colors.accentBlue,
                            inactiveThumbColor: Colors.white,
                            inactiveTrackColor: isDark
                                ? const Color(0xFF39393D)
                                : const Color(0xFFD1D1D6),
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Начало
                        _FormRow(
                          label: l10n.startTime,
                          colors: colors,
                          onTap: _pickStartTime,
                          trailing: Text(
                            _isAllDay
                                ? l10n.formatShortDate(_dateKey)
                                : ShiftTemplate.formatMinutesOfDay(
                                    _startMinutes,
                                    use24h,
                                  ),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Конец
                        _FormRow(
                          label: l10n.endTime,
                          colors: colors,
                          onTap: _pickEndTime,
                          trailing: Text(
                            _isAllDay
                                ? l10n.formatShortDate(_dateKey)
                                : ShiftTemplate.formatMinutesOfDay(
                                    _endMinutes,
                                    use24h,
                                  ),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Повтор
                        _FormRow(
                          label: l10n.isRu ? 'Повтор' : 'Repeat',
                          colors: colors,
                          onTap: _pickRecurrence,
                          trailing: Text(
                            _recurrence == EventRecurrence.none
                                ? (l10n.isRu ? 'Никогда' : 'Never')
                                : l10n.recurrenceLabel(_recurrence.name),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Календарь
                        _FormRow(
                          label: l10n.isRu ? 'Календарь' : 'Calendar',
                          colors: colors,
                          onTap: _pickCalendar,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Color(
                                    activeCal?.colorValue ?? _colorValue,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                activeCal?.name ??
                                    (l10n.isRu ? 'События' : 'Events'),
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 16,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 0.6, color: dividerColor),
                        // Уведомление
                        _FormRow(
                          label: l10n.isRu ? 'Уведомление' : 'Alert',
                          colors: colors,
                          onTap: _pickReminder,
                          trailing: Text(
                            _reminderLabel(l10n),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Stacked Заметки & Место rounded boxes
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: fieldBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: dividerColor, width: 0.8),
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: _notesController,
                            minLines: 2,
                            maxLines: 4,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: l10n.notes,
                              hintStyle: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 15,
                                color: colors.textMuted,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                          Divider(height: 0.6, color: dividerColor),
                          TextField(
                            controller: _locationController,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: l10n.location,
                              hintStyle: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 15,
                                color: colors.textMuted,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Bottom bar: + Добавить еще | trash icon
                  Divider(height: 0.6, color: dividerColor),
                  SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _handleAddAnother,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    color: colors.textPrimary,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    l10n.isRu ? 'Добавить еще' : 'Add another',
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        VerticalDivider(width: 0.6, color: dividerColor),
                        InkWell(
                          onTap: _handleDelete,
                          child: SizedBox(
                            width: 58,
                            height: double.infinity,
                            child: Icon(
                              Icons.delete_outline_rounded,
                              color: colors.textPrimary.withValues(alpha: 0.9),
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Floating Закрыть pill below the card
            Material(
              color: isDark ? const Color(0xD9242428) : colors.surfaceCard,
              shape: StadiumBorder(
                side: BorderSide(color: colors.glassBorder, width: 0.7),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _handleCloseAndSave,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  child: Text(
                    l10n.close,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.trailing,
    required this.colors,
    this.onTap,
  });

  final String label;
  final Widget trailing;
  final SmenaColors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = SizedBox(
      height: 50,
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 16,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          if (trailing is Expanded) trailing else ...[const Spacer(), trailing],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}
