import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/default_seed.dart';
import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../services/schedule_import_service.dart';
import '../services/storage_service.dart';

enum PaintBrushType { template, eraser, rotation }

@immutable
class PaintBrush {
  const PaintBrush._({required this.type, this.id});

  const PaintBrush.template(String templateId)
      : this._(type: PaintBrushType.template, id: templateId);

  const PaintBrush.eraser() : this._(type: PaintBrushType.eraser);

  const PaintBrush.rotation(String rotationId)
      : this._(type: PaintBrushType.rotation, id: rotationId);

  final PaintBrushType type;
  final String? id;

  bool get isEraser => type == PaintBrushType.eraser;
  bool get isTemplate => type == PaintBrushType.template;
  bool get isRotation => type == PaintBrushType.rotation;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaintBrush &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          id == other.id;

  @override
  int get hashCode => Object.hash(type, id);
}

@immutable
class BreakdownStat {
  const BreakdownStat({
    required this.id,
    required this.label,
    required this.colorValue,
    this.count = 0,
    this.grossMinutes = 0,
    this.netMinutes = 0,
    this.unpaidBreakMinutes = 0,
    this.overtimeMinutes = 0,
    this.baseEarnings = 0.0,
    this.overtimeEarnings = 0.0,
    this.bonusEarnings = 0.0,
    this.totalEarnings = 0.0,
  });

  final String id;
  final String label;
  final int colorValue;
  final int count;
  final int grossMinutes;
  final int netMinutes;
  final int unpaidBreakMinutes;
  final int overtimeMinutes;
  final double baseEarnings;
  final double overtimeEarnings;
  final double bonusEarnings;
  final double totalEarnings;

  double get grossHours => grossMinutes / 60.0;
  double get netHours => netMinutes / 60.0;
  double get overtimeHours => overtimeMinutes / 60.0;
}

@immutable
class PeriodStats {
  const PeriodStats({
    required this.startKey,
    required this.endKey,
    this.totalShifts = 0,
    this.totalGrossMinutes = 0,
    this.totalNetMinutes = 0,
    this.totalUnpaidBreakMinutes = 0,
    this.totalOvertimeMinutes = 0,
    this.totalBaseEarnings = 0.0,
    this.totalOvertimeEarnings = 0.0,
    this.totalBonusEarnings = 0.0,
    this.totalEarnings = 0.0,
    this.perTemplateBreakdown = const {},
    this.perJobBreakdown = const {},
    this.perDayMinutes = const {},
  });

  final String startKey;
  final String endKey;
  final int totalShifts;
  final int totalGrossMinutes;
  final int totalNetMinutes;
  final int totalUnpaidBreakMinutes;
  final int totalOvertimeMinutes;
  final double totalBaseEarnings;
  final double totalOvertimeEarnings;
  final double totalBonusEarnings;
  final double totalEarnings;
  final Map<String, BreakdownStat> perTemplateBreakdown;
  final Map<String, BreakdownStat> perJobBreakdown;
  final Map<String, int> perDayMinutes;

  double get totalGrossHours => totalGrossMinutes / 60.0;
  double get totalNetHours => totalNetMinutes / 60.0;
  double get totalUnpaidBreakHours => totalUnpaidBreakMinutes / 60.0;
  double get totalOvertimeHours => totalOvertimeMinutes / 60.0;
}

@immutable
class SearchResultItem {
  const SearchResultItem({
    required this.isShift,
    required this.dateKey,
    required this.title,
    required this.subtitle,
    required this.colorValue,
    this.shiftEntry,
    this.event,
  });

  final bool isShift;
  final String dateKey;
  final String title;
  final String subtitle;
  final int colorValue;
  final ShiftEntry? shiftEntry;
  final CalendarEvent? event;
}

class _MutableBreakdown {
  _MutableBreakdown({
    required this.id,
    required this.label,
    required this.colorValue,
  });

  final String id;
  final String label;
  final int colorValue;
  int count = 0;
  int grossMinutes = 0;
  int netMinutes = 0;
  int unpaidBreakMinutes = 0;
  int overtimeMinutes = 0;
  double baseEarnings = 0.0;
  double overtimeEarnings = 0.0;
  double bonusEarnings = 0.0;
  double totalEarnings = 0.0;

  void add({
    required int gross,
    required int net,
    required int unpaidBreak,
    required int overtime,
    required double base,
    required double otEarn,
    required double bonus,
  }) {
    count++;
    grossMinutes += gross;
    netMinutes += net;
    unpaidBreakMinutes += unpaidBreak;
    overtimeMinutes += overtime;
    baseEarnings += base;
    overtimeEarnings += otEarn;
    bonusEarnings += bonus;
    totalEarnings += base + otEarn + bonus;
  }

  BreakdownStat freeze() => BreakdownStat(
    id: id,
    label: label,
    colorValue: colorValue,
    count: count,
    grossMinutes: grossMinutes,
    netMinutes: netMinutes,
    unpaidBreakMinutes: unpaidBreakMinutes,
    overtimeMinutes: overtimeMinutes,
    baseEarnings: baseEarnings,
    overtimeEarnings: overtimeEarnings,
    bonusEarnings: bonusEarnings,
    totalEarnings: totalEarnings,
  );
}

class SmenaStore extends ChangeNotifier {
  SmenaStore({StorageService? storage, bool seedDemo = true})
      : _storage = storage ?? FileStorageService(),
        _seedDemo = seedDemo {
    _applyInitialState(DefaultSeed.createInitialState(seedDemo: seedDemo));
  }

  factory SmenaStore.inMemory({bool seedDemo = false}) {
    return SmenaStore(storage: InMemoryStorageService(), seedDemo: seedDemo);
  }

  static const int schemaVersion = 1;
  static const int maxUndoHistory = 50;
  static const List<int> _paletteValues = [
    0xFFFF5C72,
    0xFF6C8CFF,
    0xFFF4AF37,
    0xFF3E7BFA,
    0xFF34C759,
    0xFF30D5C8,
    0xFFAF52DE,
    0xFFFF9F0A,
    0xFFFF375F,
    0xFF5AC8FA,
    0xFFA2845E,
    0xFFFFD60A,
    0xFFBF5AF2,
    0xFF64D2FF,
    0xFF32ADE6,
    0xFF8E8E93,
  ];

  final StorageService _storage;
  final bool _seedDemo;
  final Uuid _uuid = const Uuid();

  /// Optional listener invoked whenever persisted store data mutates.
  /// Pure UI state changes (selected date, paint mode) and [updateSyncMetadata]
  /// do NOT invoke this callback.
  VoidCallback? onDataChanged;
  bool _hasUnsyncedChanges = false;

  bool _isInitialized = false;
  List<Job> _jobs = [];
  List<ShiftTemplate> _templates = [];
  List<ShiftEntry> _shiftEntries = [];
  List<CalendarEvent> _events = [];
  List<ExternalCalendar> _calendars = [];
  List<RotationPattern> _rotations = [];
  List<CustomReport> _reports = [];
  List<SharedSchedule> _sharedSchedules = [];
  AppSettings _settings = const AppSettings();

  String _selectedDateKey = DateKeyUtils.todayKey();

  // Undo / Redo for shiftEntries
  final List<List<ShiftEntry>> _undoStack = [];
  final List<List<ShiftEntry>> _redoStack = [];

  // Paint mode state
  bool _isPaintMode = false;
  PaintBrush? _selectedBrush;
  bool _paintReplaceMode = true;
  bool _inPaintStroke = false;
  bool _strokeDirty = false;
  List<ShiftEntry>? _strokeStartSnapshot;
  String? _paintStrokeAnchorKey;

  // Performance index: dateKey -> list of ShiftEntry
  Map<String, List<ShiftEntry>> _entriesByDate = {};

  // ---- Getters ----
  bool get isInitialized => _isInitialized;
  List<Job> get jobs => List.unmodifiable(_jobs);
  List<ShiftTemplate> get templates => List.unmodifiable(_templates);
  List<ShiftTemplate> get activeTemplates =>
      List.unmodifiable(_templates.where((t) => !t.isArchived));
  List<ShiftEntry> get shiftEntries => List.unmodifiable(_shiftEntries);
  List<CalendarEvent> get events => List.unmodifiable(_events);
  List<ExternalCalendar> get calendars => List.unmodifiable(_calendars);
  List<RotationPattern> get rotations => List.unmodifiable(_rotations);
  List<CustomReport> get reports => List.unmodifiable(_reports);
  List<SharedSchedule> get sharedSchedules => List.unmodifiable(_sharedSchedules);
  AppSettings get settings => _settings;
  SmenaL10n get l10n => SmenaL10n(_settings.localeCode);
  String get selectedDateKey => _selectedDateKey;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  int get undoCount => _undoStack.length;
  int get redoCount => _redoStack.length;

  bool get isPaintMode => _isPaintMode;
  PaintBrush? get selectedBrush => _selectedBrush;
  bool get paintReplaceMode => _paintReplaceMode;
  bool get hasUnsyncedChanges => _hasUnsyncedChanges;

  void _applyInitialState(InitialAppState state) {
    _jobs = List<Job>.from(state.jobs);
    _templates = List<ShiftTemplate>.from(state.templates);
    _shiftEntries = List<ShiftEntry>.from(state.shiftEntries);
    _events = List<CalendarEvent>.from(state.events);
    _calendars = List<ExternalCalendar>.from(state.calendars);
    _rotations = List<RotationPattern>.from(state.rotations);
    _reports = List<CustomReport>.from(state.reports);
    _sharedSchedules = List<SharedSchedule>.from(state.sharedSchedules);
    _settings = state.settings;
    _rebuildEntryIndex();
    _selectedBrush = _templates.isNotEmpty
        ? PaintBrush.template(_templates.first.id)
        : const PaintBrush.eraser();
  }

  void _rebuildEntryIndex() {
    final map = <String, List<ShiftEntry>>{};
    for (final entry in _shiftEntries) {
      map.putIfAbsent(entry.dateKey, () => <ShiftEntry>[]).add(entry);
    }
    _entriesByDate = map;
  }

  Future<void> init() async {
    final saved = await _storage.readState();
    if (saved != null) {
      loadFromJson(saved, persist: false, clearUndo: true);
    } else {
      _applyInitialState(DefaultSeed.createInitialState(seedDemo: _seedDemo));
      await _persist();
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      await _storage.writeState(toJson());
    } catch (e) {
      debugPrint('SmenaStore persist error: $e');
    }
  }

  void _commitAndNotify({bool persist = true, bool triggerDataChanged = true}) {
    if (triggerDataChanged) {
      _hasUnsyncedChanges = true;
    }
    notifyListeners();
    if (persist) {
      unawaited(_persist());
    }
    if (triggerDataChanged) {
      onDataChanged?.call();
    }
  }

  /// Updates server sync metadata without firing [onDataChanged].
  Future<void> updateSyncMetadata({
    required int version,
    required DateTime syncedAt,
  }) async {
    _settings = _settings.copyWith(
      lastSyncedVersion: version,
      lastSyncedAt: syncedAt.toUtc().toIso8601String(),
    );
    _hasUnsyncedChanges = false;
    notifyListeners();
    await _persist();
  }

  String _nextId(String prefix) => '${prefix}_${_uuid.v4()}';

  // ---- Undo / Redo ----
  void _pushUndoSnapshot([List<ShiftEntry>? snapshot]) {
    _undoStack.add(List<ShiftEntry>.from(snapshot ?? _shiftEntries));
    if (_undoStack.length > maxUndoHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(List<ShiftEntry>.from(_shiftEntries));
    _shiftEntries = _undoStack.removeLast();
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(List<ShiftEntry>.from(_shiftEntries));
    _shiftEntries = _redoStack.removeLast();
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  // ---- Lookups ----
  Job? jobById(String id) {
    for (final j in _jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  ShiftTemplate? templateById(String id) {
    for (final t in _templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  ExternalCalendar? calendarById(String id) {
    for (final c in _calendars) {
      if (c.id == id) return c;
    }
    return null;
  }

  RotationPattern? rotationById(String id) {
    for (final r in _rotations) {
      if (r.id == id) return r;
    }
    return null;
  }

  CustomReport? reportById(String id) {
    for (final r in _reports) {
      if (r.id == id) return r;
    }
    return null;
  }

  List<ShiftEntry> shiftsForDate(String dateKey, {bool onlyVisibleJobs = false}) {
    final list = _entriesByDate[dateKey];
    if (list == null || list.isEmpty) return const [];
    if (!onlyVisibleJobs) return List.unmodifiable(list);
    return List.unmodifiable(
      list.where((e) => jobById(e.jobId)?.isVisible ?? true),
    );
  }

  List<ShiftEntry> shiftsInRange(
    String startKey,
    String endKey, {
    bool onlyVisibleJobs = false,
  }) {
    final result = <ShiftEntry>[];
    for (final e in _shiftEntries) {
      if (e.dateKey.compareTo(startKey) >= 0 && e.dateKey.compareTo(endKey) <= 0) {
        if (!onlyVisibleJobs || (jobById(e.jobId)?.isVisible ?? true)) {
          result.add(e);
        }
      }
    }
    result.sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return result;
  }

  List<({SharedSchedule schedule, SharedScheduleEntry entry})> sharedEntriesForDate(
    String dateKey,
  ) {
    final result = <({SharedSchedule schedule, SharedScheduleEntry entry})>[];
    for (final schedule in _sharedSchedules) {
      if (!schedule.isVisible) continue;
      for (final entry in schedule.entries) {
        if (entry.dateKey == dateKey) {
          result.add((schedule: schedule, entry: entry));
        }
      }
    }
    return result;
  }

  void setSelectedDateKey(String dateKey) {
    if (_selectedDateKey == dateKey) return;
    _selectedDateKey = dateKey;
    notifyListeners();
  }

  // ---- Jobs CRUD ----
  Job addJob(Job job) {
    final withId = job.id.isEmpty ? job.copyWith(id: _nextId('job')) : job;
    _jobs.add(withId);
    _sortJobs();
    _commitAndNotify();
    return withId;
  }

  void updateJob(Job job) {
    final idx = _jobs.indexWhere((j) => j.id == job.id);
    if (idx == -1) return;
    _jobs[idx] = job;
    _sortJobs();
    _commitAndNotify();
  }

  void toggleJobVisibility(String jobId) {
    final idx = _jobs.indexWhere((j) => j.id == jobId);
    if (idx == -1) return;
    _jobs[idx] = _jobs[idx].copyWith(isVisible: !_jobs[idx].isVisible);
    _commitAndNotify();
  }

  void deleteJob(String jobId) {
    if (_jobs.length <= 1) return; // keep at least one job
    _jobs.removeWhere((j) => j.id == jobId);
    final removedTemplates =
        _templates.where((t) => t.jobId == jobId).map((t) => t.id).toSet();
    _templates.removeWhere((t) => t.jobId == jobId);
    _pushUndoSnapshot();
    _shiftEntries.removeWhere(
      (e) => e.jobId == jobId || removedTemplates.contains(e.templateId),
    );
    _rotations.removeWhere((r) => r.jobId == jobId && !r.isPreset);
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  void _sortJobs() {
    _jobs.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  // ---- Templates CRUD ----
  ShiftTemplate addTemplate(ShiftTemplate template) {
    final withId = template.id.isEmpty
        ? template.copyWith(
            id: _nextId('tpl'),
            sortOrder: _templates.length,
          )
        : template;
    _templates.add(withId);
    _sortTemplates();
    _commitAndNotify();
    return withId;
  }

  void updateTemplate(ShiftTemplate template) {
    final idx = _templates.indexWhere((t) => t.id == template.id);
    if (idx == -1) return;
    _templates[idx] = template;
    _sortTemplates();
    _commitAndNotify();
  }

  void archiveTemplate(String templateId, {bool archived = true}) {
    final idx = _templates.indexWhere((t) => t.id == templateId);
    if (idx == -1) return;
    _templates[idx] = _templates[idx].copyWith(isArchived: archived);
    _commitAndNotify();
  }

  void deleteTemplate(String templateId) {
    _templates.removeWhere((t) => t.id == templateId);
    _pushUndoSnapshot();
    _shiftEntries.removeWhere((e) => e.templateId == templateId);
    _rebuildEntryIndex();
    if (_selectedBrush?.isTemplate == true && _selectedBrush?.id == templateId) {
      _selectedBrush = _templates.isNotEmpty
          ? PaintBrush.template(_templates.first.id)
          : const PaintBrush.eraser();
    }
    _commitAndNotify();
  }

  void reorderTemplates(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _templates.length) return;
    var targetIndex = newIndex;
    if (oldIndex < targetIndex) {
      targetIndex -= 1;
    }
    targetIndex = targetIndex.clamp(0, _templates.length - 1);
    final item = _templates.removeAt(oldIndex);
    _templates.insert(targetIndex, item);
    for (var i = 0; i < _templates.length; i++) {
      _templates[i] = _templates[i].copyWith(sortOrder: i);
    }
    _commitAndNotify();
  }

  void _sortTemplates() {
    _templates.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  // ---- Shift Entries CRUD ----
  ShiftEntry addShiftEntry(ShiftEntry entry, {bool recordUndo = true}) {
    if (recordUndo) _pushUndoSnapshot();
    final withId = entry.id.isEmpty ? entry.copyWith(id: _nextId('sh')) : entry;
    _shiftEntries.add(withId);
    _rebuildEntryIndex();
    _commitAndNotify();
    return withId;
  }

  void updateShiftEntry(ShiftEntry entry, {bool recordUndo = true}) {
    final idx = _shiftEntries.indexWhere((e) => e.id == entry.id);
    if (idx == -1) return;
    if (recordUndo) _pushUndoSnapshot();
    _shiftEntries[idx] = entry;
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  void deleteShiftEntry(String entryId, {bool recordUndo = true}) {
    final exists = _shiftEntries.any((e) => e.id == entryId);
    if (!exists) return;
    if (recordUndo) _pushUndoSnapshot();
    _shiftEntries.removeWhere((e) => e.id == entryId);
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  void clearShiftsForDate(String dateKey, {bool recordUndo = true}) {
    final hasAny = _entriesByDate[dateKey]?.isNotEmpty ?? false;
    if (!hasAny) return;
    if (recordUndo) _pushUndoSnapshot();
    _shiftEntries.removeWhere((e) => e.dateKey == dateKey);
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  void clearAllShifts() {
    if (_shiftEntries.isEmpty) return;
    _pushUndoSnapshot();
    _shiftEntries = [];
    _rebuildEntryIndex();
    _commitAndNotify();
  }

  // ---- Paint Mode ----
  void enterPaintMode({PaintBrush? brush}) {
    _isPaintMode = true;
    if (brush != null) {
      _selectedBrush = brush;
    } else {
      _selectedBrush ??= _templates.isNotEmpty
          ? PaintBrush.template(_templates.first.id)
          : const PaintBrush.eraser();
    }
    notifyListeners();
  }

  void exitPaintMode() {
    if (_inPaintStroke) {
      endPaintStroke();
    }
    _isPaintMode = false;
    notifyListeners();
  }

  void setPaintBrush(PaintBrush brush) {
    _selectedBrush = brush;
    notifyListeners();
  }

  void setPaintReplaceMode(bool replace) {
    _paintReplaceMode = replace;
    notifyListeners();
  }

  void beginPaintStroke() {
    if (_inPaintStroke) return;
    _inPaintStroke = true;
    _strokeDirty = false;
    _paintStrokeAnchorKey = null;
    _strokeStartSnapshot = List<ShiftEntry>.from(_shiftEntries);
  }

  void endPaintStroke() {
    if (!_inPaintStroke) return;
    final wasDirty = _strokeDirty;
    final snapshot = _strokeStartSnapshot;
    _inPaintStroke = false;
    _strokeDirty = false;
    _paintStrokeAnchorKey = null;
    _strokeStartSnapshot = null;
    if (wasDirty && snapshot != null) {
      _pushUndoSnapshot(snapshot);
      _commitAndNotify();
    }
  }

  void paintDate(String dateKey) {
    final brush = _selectedBrush;
    if (brush == null) return;

    final bool manageUndo = !_inPaintStroke;
    if (_inPaintStroke) {
      _paintStrokeAnchorKey ??= dateKey;
    }

    bool changed = false;
    final prevSnapshot = manageUndo ? List<ShiftEntry>.from(_shiftEntries) : null;

    if (brush.isEraser) {
      final before = _shiftEntries.length;
      _shiftEntries.removeWhere((e) => e.dateKey == dateKey);
      changed = _shiftEntries.length != before;
    } else if (brush.isTemplate && brush.id != null) {
      final tpl = templateById(brush.id!);
      if (tpl == null) return;
      changed = _applyTemplateToDate(dateKey, tpl, replace: _paintReplaceMode);
    } else if (brush.isRotation && brush.id != null) {
      final pattern = rotationById(brush.id!);
      if (pattern == null || pattern.steps.isEmpty) return;
      final anchor = _paintStrokeAnchorKey ?? dateKey;
      final offset = DateKeyUtils.daysBetween(anchor, dateKey);
      final len = pattern.steps.length;
      final stepIdx = ((offset % len) + len) % len;
      final stepTemplateId = pattern.steps[stepIdx];
      if (stepTemplateId == null) {
        final before = _shiftEntries.length;
        _shiftEntries.removeWhere((e) => e.dateKey == dateKey);
        changed = _shiftEntries.length != before;
      } else {
        final tpl = templateById(stepTemplateId);
        if (tpl != null) {
          changed = _applyTemplateToDate(dateKey, tpl, replace: _paintReplaceMode);
        }
      }
    }

    if (!changed) return;
    _rebuildEntryIndex();
    if (_inPaintStroke) {
      _strokeDirty = true;
      notifyListeners();
    } else {
      if (prevSnapshot != null) {
        _pushUndoSnapshot(prevSnapshot);
      }
      _commitAndNotify();
    }
  }

  bool _applyTemplateToDate(
    String dateKey,
    ShiftTemplate tpl, {
    required bool replace,
  }) {
    final existing = _entriesByDate[dateKey] ?? const [];
    if (replace) {
      if (existing.length == 1 && existing.first.templateId == tpl.id) {
        return false;
      }
      _shiftEntries.removeWhere((e) => e.dateKey == dateKey);
    } else {
      if (existing.any((e) => e.templateId == tpl.id)) {
        return false;
      }
    }
    _shiftEntries.add(
      ShiftEntry(
        id: _nextId('sh'),
        dateKey: dateKey,
        templateId: tpl.id,
        jobId: tpl.jobId,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    return true;
  }

  // ---- Rotations CRUD & Application ----
  RotationPattern addRotation(RotationPattern rotation) {
    final withId =
        rotation.id.isEmpty ? rotation.copyWith(id: _nextId('rot')) : rotation;
    _rotations.add(withId);
    _commitAndNotify();
    return withId;
  }

  void updateRotation(RotationPattern rotation) {
    final idx = _rotations.indexWhere((r) => r.id == rotation.id);
    if (idx == -1) return;
    _rotations[idx] = rotation;
    _commitAndNotify();
  }

  void deleteRotation(String rotationId) {
    _rotations.removeWhere((r) => r.id == rotationId);
    if (_selectedBrush?.isRotation == true && _selectedBrush?.id == rotationId) {
      _selectedBrush = _templates.isNotEmpty
          ? PaintBrush.template(_templates.first.id)
          : const PaintBrush.eraser();
    }
    _commitAndNotify();
  }

  int applyRotation(
    RotationPattern pattern,
    String startDateKey,
    String endDateKey, {
    bool replaceExisting = true,
  }) {
    if (pattern.steps.isEmpty) return 0;
    final totalDays = DateKeyUtils.daysBetween(startDateKey, endDateKey);
    if (totalDays < 0) return 0;

    _pushUndoSnapshot();
    if (replaceExisting) {
      _shiftEntries.removeWhere(
        (e) =>
            e.dateKey.compareTo(startDateKey) >= 0 &&
            e.dateKey.compareTo(endDateKey) <= 0,
      );
    }

    var createdCount = 0;
    final now = DateTime.now().toUtc();
    final len = pattern.steps.length;
    for (var i = 0; i <= totalDays; i++) {
      final tplId = pattern.steps[i % len];
      if (tplId == null) continue;
      final tpl = templateById(tplId);
      if (tpl == null) continue;
      final key = DateKeyUtils.addDays(startDateKey, i);
      _shiftEntries.add(
        ShiftEntry(
          id: _nextId('sh'),
          dateKey: key,
          templateId: tpl.id,
          jobId: tpl.jobId,
          createdAt: now,
        ),
      );
      createdCount++;
    }

    _rebuildEntryIndex();
    _commitAndNotify();
    return createdCount;
  }

  // ---- Events & Calendars CRUD ----
  CalendarEvent addEvent(CalendarEvent event) {
    final withId = event.id.isEmpty ? event.copyWith(id: _nextId('evt')) : event;
    _events.add(withId);
    _commitAndNotify();
    return withId;
  }

  void updateEvent(CalendarEvent event) {
    final idx = _events.indexWhere((e) => e.id == event.id);
    if (idx == -1) return;
    _events[idx] = event;
    _commitAndNotify();
  }

  void deleteEvent(String eventId) {
    _events.removeWhere((e) => e.id == eventId);
    _commitAndNotify();
  }

  ExternalCalendar addCalendar(ExternalCalendar calendar) {
    final withId =
        calendar.id.isEmpty ? calendar.copyWith(id: _nextId('cal')) : calendar;
    _calendars.add(withId);
    _commitAndNotify();
    return withId;
  }

  void updateCalendar(ExternalCalendar calendar) {
    final idx = _calendars.indexWhere((c) => c.id == calendar.id);
    if (idx == -1) return;
    _calendars[idx] = calendar;
    _commitAndNotify();
  }

  void toggleCalendarVisibility(String calendarId) {
    final idx = _calendars.indexWhere((c) => c.id == calendarId);
    if (idx == -1) return;
    _calendars[idx] =
        _calendars[idx].copyWith(isVisible: !_calendars[idx].isVisible);
    _commitAndNotify();
  }

  void deleteCalendar(String calendarId) {
    if (_calendars.length <= 1) return;
    _calendars.removeWhere((c) => c.id == calendarId);
    _events.removeWhere((e) => e.calendarId == calendarId);
    _commitAndNotify();
  }

  List<CalendarEvent> eventsForDate(String dateKey) {
    final target = DateKeyUtils.parseDateKey(dateKey);
    final result = <CalendarEvent>[];
    for (final evt in _events) {
      final cal = calendarById(evt.calendarId);
      if (cal != null && !cal.isVisible) continue;
      if (_eventOccursOnDate(evt, dateKey, target)) {
        result.add(evt);
      }
    }
    result.sort((a, b) {
      if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
      return a.startMinutes.compareTo(b.startMinutes);
    });
    return result;
  }

  bool _eventOccursOnDate(CalendarEvent evt, String dateKey, DateTime target) {
    if (dateKey.compareTo(evt.dateKey) < 0) return false;
    if (evt.recurrenceEndKey != null &&
        evt.recurrenceEndKey!.isNotEmpty &&
        dateKey.compareTo(evt.recurrenceEndKey!) > 0) {
      return false;
    }
    if (dateKey == evt.dateKey) return true;

    final start = DateKeyUtils.parseDateKey(evt.dateKey);
    switch (evt.recurrence) {
      case EventRecurrence.none:
        return false;
      case EventRecurrence.daily:
        return true;
      case EventRecurrence.weekly:
        return target.weekday == start.weekday;
      case EventRecurrence.monthly:
        final expectedDay =
            start.day.clamp(1, DateKeyUtils.daysInMonth(target.year, target.month));
        return target.day == expectedDay;
      case EventRecurrence.yearly:
        if (target.month != start.month) return false;
        final expectedDay =
            start.day.clamp(1, DateKeyUtils.daysInMonth(target.year, target.month));
        return target.day == expectedDay;
    }
  }

  // ---- Custom Reports CRUD ----
  CustomReport addReport(CustomReport report) {
    final withId = report.id.isEmpty
        ? report.copyWith(id: _nextId('rep'), sortOrder: _reports.length)
        : report;
    _reports.add(withId);
    _reports.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _commitAndNotify();
    return withId;
  }

  void updateReport(CustomReport report) {
    final idx = _reports.indexWhere((r) => r.id == report.id);
    if (idx == -1) return;
    _reports[idx] = report;
    _reports.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _commitAndNotify();
  }

  void deleteReport(String reportId) {
    _reports.removeWhere((r) => r.id == reportId);
    _commitAndNotify();
  }

  // ---- Shared Schedules CRUD ----
  SharedSchedule addSharedSchedule(SharedSchedule schedule) {
    final withId =
        schedule.id.isEmpty ? schedule.copyWith(id: _nextId('shr')) : schedule;
    _sharedSchedules.add(withId);
    _commitAndNotify();
    return withId;
  }

  void updateSharedSchedule(SharedSchedule schedule) {
    final idx = _sharedSchedules.indexWhere((s) => s.id == schedule.id);
    if (idx == -1) return;
    _sharedSchedules[idx] = schedule;
    _commitAndNotify();
  }

  void toggleSharedScheduleVisibility(String scheduleId) {
    final idx = _sharedSchedules.indexWhere((s) => s.id == scheduleId);
    if (idx == -1) return;
    _sharedSchedules[idx] = _sharedSchedules[idx]
        .copyWith(isVisible: !_sharedSchedules[idx].isVisible);
    _commitAndNotify();
  }

  void deleteSharedSchedule(String scheduleId) {
    _sharedSchedules.removeWhere((s) => s.id == scheduleId);
    _commitAndNotify();
  }

  // ---- Settings ----
  void updateSettings(AppSettings settings) {
    _settings = settings;
    _commitAndNotify();
  }

  void setThemeMode(AppThemeMode mode) =>
      updateSettings(_settings.copyWith(themeMode: mode));

  void setLocaleCode(String code) =>
      updateSettings(_settings.copyWith(localeCode: code == 'en' ? 'en' : 'ru'));

  void setFirstDayOfWeek(int weekday) =>
      updateSettings(_settings.copyWith(firstDayOfWeek: weekday));

  void setCalendarViewMode(CalendarViewMode mode) =>
      updateSettings(_settings.copyWith(calendarViewMode: mode));

  // ---- Calculation Engine ----
  PeriodStats computePeriodStats({
    required String startKey,
    required String endKey,
    List<String>? jobIds,
    List<String>? templateIds,
  }) {
    final jobFilter =
        (jobIds != null && jobIds.isNotEmpty) ? jobIds.toSet() : null;
    final tplFilter =
        (templateIds != null && templateIds.isNotEmpty) ? templateIds.toSet() : null;

    var totalShifts = 0;
    var totalGrossMinutes = 0;
    var totalNetMinutes = 0;
    var totalUnpaidBreakMinutes = 0;
    var totalOvertimeMinutes = 0;
    var totalBaseEarnings = 0.0;
    var totalOvertimeEarnings = 0.0;
    var totalBonusEarnings = 0.0;

    final tplAcc = <String, _MutableBreakdown>{};
    final jobAcc = <String, _MutableBreakdown>{};
    final perDay = <String, int>{};

    for (final entry in _shiftEntries) {
      if (entry.dateKey.compareTo(startKey) < 0 ||
          entry.dateKey.compareTo(endKey) > 0) {
        continue;
      }
      if (jobFilter != null && !jobFilter.contains(entry.jobId)) continue;
      if (tplFilter != null && !tplFilter.contains(entry.templateId)) continue;

      final tpl = templateById(entry.templateId);
      final job = jobById(entry.jobId);
      if (tpl == null) continue;

      final hasCustomTimes =
          entry.customStartMinutes != null || entry.customEndMinutes != null;
      final isAllDay = !hasCustomTimes && tpl.isAllDay;

      final int grossMin;
      if (isAllDay) {
        grossMin = 0;
      } else {
        final s = (entry.customStartMinutes ?? tpl.startMinutes).clamp(0, 1439);
        final e = (entry.customEndMinutes ?? tpl.endMinutes).clamp(0, 1439);
        grossMin = e <= s ? (1440 - s) + e : e - s;
      }

      final unpaidBreak = isAllDay
          ? 0
          : math.max(0, entry.customUnpaidBreakMinutes ?? tpl.unpaidBreakMinutes);
      final netMin = isAllDay ? 0 : math.max(0, grossMin - unpaidBreak);
      final otMin = math.max(0, entry.overtimeMinutes);

      final double rate = tpl.hourlyRate ?? (job?.defaultHourlyRate ?? 0.0);
      final double baseEarn;
      if (tpl.payType == PayType.fixed) {
        baseEarn = tpl.fixedPay;
      } else {
        baseEarn = (netMin / 60.0) * rate;
      }
      final double otEarn = (otMin / 60.0) * rate * tpl.overtimeMultiplier;
      final double bonusEarn = tpl.bonusPerShift + entry.extraPay;

      totalShifts++;
      totalGrossMinutes += grossMin;
      totalNetMinutes += netMin;
      totalUnpaidBreakMinutes += unpaidBreak;
      totalOvertimeMinutes += otMin;
      totalBaseEarnings += baseEarn;
      totalOvertimeEarnings += otEarn;
      totalBonusEarnings += bonusEarn;

      perDay[entry.dateKey] = (perDay[entry.dateKey] ?? 0) + netMin + otMin;

      tplAcc
          .putIfAbsent(
            tpl.id,
            () => _MutableBreakdown(
              id: tpl.id,
              label: tpl.name,
              colorValue: tpl.colorValue,
            ),
          )
          .add(
            gross: grossMin,
            net: netMin,
            unpaidBreak: unpaidBreak,
            overtime: otMin,
            base: baseEarn,
            otEarn: otEarn,
            bonus: bonusEarn,
          );

      final jId = job?.id ?? entry.jobId;
      jobAcc
          .putIfAbsent(
            jId,
            () => _MutableBreakdown(
              id: jId,
              label: job?.name ?? jId,
              colorValue: job?.colorValue ?? 0xFF3E7BFA,
            ),
          )
          .add(
            gross: grossMin,
            net: netMin,
            unpaidBreak: unpaidBreak,
            overtime: otMin,
            base: baseEarn,
            otEarn: otEarn,
            bonus: bonusEarn,
          );
    }

    return PeriodStats(
      startKey: startKey,
      endKey: endKey,
      totalShifts: totalShifts,
      totalGrossMinutes: totalGrossMinutes,
      totalNetMinutes: totalNetMinutes,
      totalUnpaidBreakMinutes: totalUnpaidBreakMinutes,
      totalOvertimeMinutes: totalOvertimeMinutes,
      totalBaseEarnings: totalBaseEarnings,
      totalOvertimeEarnings: totalOvertimeEarnings,
      totalBonusEarnings: totalBonusEarnings,
      totalEarnings: totalBaseEarnings + totalOvertimeEarnings + totalBonusEarnings,
      perTemplateBreakdown: {
        for (final e in tplAcc.entries) e.key: e.value.freeze(),
      },
      perJobBreakdown: {
        for (final e in jobAcc.entries) e.key: e.value.freeze(),
      },
      perDayMinutes: perDay,
    );
  }

  // ---- Search ----
  List<SearchResultItem> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <SearchResultItem>[];

    for (final entry in _shiftEntries) {
      final tpl = templateById(entry.templateId);
      final job = jobById(entry.jobId);
      final hay = [
        tpl?.name ?? '',
        tpl?.shortLabel ?? '',
        job?.name ?? '',
        entry.notes,
        entry.location,
        entry.dateKey,
      ].join(' ').toLowerCase();
      if (hay.contains(q)) {
        results.add(
          SearchResultItem(
            isShift: true,
            dateKey: entry.dateKey,
            title: tpl?.name ?? entry.templateId,
            subtitle: [
              if (job != null) job.name,
              if (entry.notes.isNotEmpty) entry.notes,
              if (entry.location.isNotEmpty) entry.location,
            ].join(' • '),
            colorValue: tpl?.colorValue ?? 0xFF3E7BFA,
            shiftEntry: entry,
          ),
        );
      }
    }

    for (final evt in _events) {
      final hay = [
        evt.title,
        evt.notes,
        evt.location,
        evt.dateKey,
      ].join(' ').toLowerCase();
      if (hay.contains(q)) {
        results.add(
          SearchResultItem(
            isShift: false,
            dateKey: evt.dateKey,
            title: evt.title,
            subtitle: [
              if (evt.location.isNotEmpty) evt.location,
              if (evt.notes.isNotEmpty) evt.notes,
            ].join(' • '),
            colorValue: evt.colorValue,
            event: evt,
          ),
        );
      }
    }

    results.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return results;
  }

  // ---- Bulk JSON Import / Export ----
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'jobs': _jobs.map((j) => j.toJson()).toList(),
    'templates': _templates.map((t) => t.toJson()).toList(),
    'shiftEntries': _shiftEntries.map((e) => e.toJson()).toList(),
    'events': _events.map((e) => e.toJson()).toList(),
    'calendars': _calendars.map((c) => c.toJson()).toList(),
    'rotations': _rotations.map((r) => r.toJson()).toList(),
    'reports': _reports.map((r) => r.toJson()).toList(),
    'sharedSchedules': _sharedSchedules.map((s) => s.toJson()).toList(),
    'settings': _settings.toJson(),
  };

  void loadFromJson(
    Map<String, dynamic> json, {
    bool persist = true,
    bool clearUndo = false,
    bool notifyDataChanged = true,
  }) {
    List<T> parseList<T>(
      String key,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      final raw = json[key];
      if (raw is! List) return <T>[];
      final out = <T>[];
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          out.add(fromJson(item));
        } else if (item is Map) {
          out.add(fromJson(Map<String, dynamic>.from(item)));
        }
      }
      return out;
    }

    final fallback = DefaultSeed.createInitialState(seedDemo: false);
    final parsedJobs = parseList('jobs', Job.fromJson);
    final parsedTemplates = parseList('templates', ShiftTemplate.fromJson);
    final parsedCalendars = parseList('calendars', ExternalCalendar.fromJson);
    final parsedRotations = parseList('rotations', RotationPattern.fromJson);

    _jobs = parsedJobs.isNotEmpty ? parsedJobs : fallback.jobs;
    _templates = parsedTemplates.isNotEmpty ? parsedTemplates : fallback.templates;
    _shiftEntries = parseList('shiftEntries', ShiftEntry.fromJson);
    _events = parseList('events', CalendarEvent.fromJson);
    _calendars = parsedCalendars.isNotEmpty ? parsedCalendars : fallback.calendars;
    _rotations = parsedRotations.isNotEmpty ? parsedRotations : fallback.rotations;
    _reports = parseList('reports', CustomReport.fromJson);
    _sharedSchedules = parseList('sharedSchedules', SharedSchedule.fromJson);

    final settingsRaw = json['settings'];
    if (settingsRaw is Map<String, dynamic>) {
      _settings = AppSettings.fromJson(settingsRaw);
    } else if (settingsRaw is Map) {
      _settings = AppSettings.fromJson(Map<String, dynamic>.from(settingsRaw));
    }

    _sortJobs();
    _sortTemplates();
    _reports.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _rebuildEntryIndex();

    if (clearUndo) {
      _undoStack.clear();
      _redoStack.clear();
    }

    _selectedBrush = _templates.isNotEmpty
        ? PaintBrush.template(_templates.first.id)
        : const PaintBrush.eraser();

    if (persist) {
      _commitAndNotify(persist: true, triggerDataChanged: notifyDataChanged);
    }
  }

  ScheduleImportResult applyBulkScheduleImport(
    ScheduleImportPreview preview, {
    ImportConflictMode mode = ImportConflictMode.replaceRange,
  }) {
    if (preview.format == ScheduleImportFormat.fullBackup &&
        preview.rawBackupJson != null) {
      loadFromJson(
        preview.rawBackupJson!,
        persist: true,
        clearUndo: true,
        notifyDataChanged: true,
      );
      return ScheduleImportResult(
        importedShifts: _shiftEntries.length,
        importedSharedSchedules: _sharedSchedules.length,
      );
    }

    _pushUndoSnapshot();
    final now = DateTime.now().toUtc();
    var createdJob = false;
    var createdTemplates = 0;
    var clearedShifts = 0;
    var importedShifts = 0;
    var importedSharedSchedules = 0;

    Job ensureJob(String? rawName, {String? currency, double? hourlyRate}) {
      final name = rawName?.trim() ?? '';
      if (name.isEmpty) {
        if (_jobs.isNotEmpty) return _jobs.first;
        final fallback = Job(
          id: _nextId('job'),
          name: l10n.defaultJobName,
          colorValue: _paletteValues[3],
          currencyCode: currency ?? _settings.currencyCode,
          defaultHourlyRate: hourlyRate ?? 0.0,
          sortOrder: 0,
        );
        _jobs.add(fallback);
        createdJob = true;
        return fallback;
      }

      final lower = name.toLowerCase();
      for (final j in _jobs) {
        if (j.name.trim().toLowerCase() == lower) {
          return j;
        }
      }

      final job = Job(
        id: _nextId('job'),
        name: name,
        colorValue: _paletteValues[_jobs.length % _paletteValues.length],
        currencyCode: currency ?? _settings.currencyCode,
        defaultHourlyRate: hourlyRate ?? 0.0,
        sortOrder: _jobs.length,
      );
      _jobs.add(job);
      _sortJobs();
      createdJob = true;
      return job;
    }

    final defaultJob = (preview.jobName != null && preview.jobName!.trim().isNotEmpty)
        ? ensureJob(
            preview.jobName,
            currency: preview.jobCurrency,
            hourlyRate: preview.jobHourlyRate,
          )
        : ensureJob(null);

    final specByKey = <String, ImportedTemplateSpec>{};
    for (final spec in preview.templates) {
      specByKey[spec.name.trim().toLowerCase()] = spec;
      specByKey[spec.shortLabel.trim().toLowerCase()] = spec;
    }

    ShiftTemplate? findTemplate(String key) {
      final lower = key.trim().toLowerCase();
      if (lower.isEmpty) return null;
      for (final t in _templates) {
        if (t.name.trim().toLowerCase() == lower ||
            t.shortLabel.trim().toLowerCase() == lower) {
          return t;
        }
      }
      return null;
    }

    ShiftTemplate ensureTemplate(
      String rawName, {
      String? fallbackJobName,
      int? fallbackColor,
    }) {
      final cleanName = rawName.trim().isNotEmpty ? rawName.trim() : 'Shift';
      final existing = findTemplate(cleanName);
      if (existing != null) return existing;

      final spec = specByKey[cleanName.toLowerCase()];
      final targetJobName = spec?.jobName ?? fallbackJobName;
      final job = (targetJobName != null && targetJobName.trim().isNotEmpty)
          ? ensureJob(targetJobName)
          : defaultJob;
      final color = spec?.colorValue ??
          fallbackColor ??
          _paletteValues[_templates.length % _paletteValues.length];

      final tpl = ShiftTemplate(
        id: _nextId('tpl'),
        jobId: job.id,
        name: spec?.name ?? cleanName,
        shortLabel: spec?.shortLabel ?? cleanName,
        colorValue: color,
        iconKey: spec?.iconKey ?? 'sun',
        isAllDay: spec?.isAllDay ?? false,
        startMinutes: spec?.startMinutes ?? 540,
        endMinutes: spec?.endMinutes ?? 1080,
        unpaidBreakMinutes: spec?.unpaidBreakMinutes ?? 0,
        payType: spec?.payType ?? PayType.hourly,
        hourlyRate: spec?.hourlyRate,
        fixedPay: spec?.fixedPay ?? 0.0,
        overtimeMultiplier: spec?.overtimeMultiplier ?? 1.5,
        bonusPerShift: spec?.bonusPerShift ?? 0.0,
        notes: spec?.notes ?? '',
        location: spec?.location ?? '',
        sortOrder: _templates.length,
      );
      _templates.add(tpl);
      _sortTemplates();
      createdTemplates++;
      return tpl;
    }

    // Ensure all declared templates exist
    for (final spec in preview.templates) {
      ensureTemplate(spec.name, fallbackJobName: spec.jobName, fallbackColor: spec.colorValue);
    }

    // Clear existing shifts according to conflict mode
    final beforeCount = _shiftEntries.length;
    switch (mode) {
      case ImportConflictMode.replaceAll:
        _shiftEntries = [];
      case ImportConflictMode.replaceRange:
        final start = preview.startKey;
        final end = preview.endKey;
        _shiftEntries.removeWhere((e) {
          if (preview.clearDateKeys.contains(e.dateKey)) return true;
          if (start != null &&
              end != null &&
              e.dateKey.compareTo(start) >= 0 &&
              e.dateKey.compareTo(end) <= 0) {
            return true;
          }
          return false;
        });
      case ImportConflictMode.merge:
        if (preview.clearDateKeys.isNotEmpty) {
          _shiftEntries.removeWhere(
            (e) => preview.clearDateKeys.contains(e.dateKey),
          );
        }
    }
    clearedShifts = beforeCount - _shiftEntries.length;

    // Duplicate check set for merge mode
    final existingPairs = <String>{};
    if (mode == ImportConflictMode.merge) {
      for (final e in _shiftEntries) {
        existingPairs.add('${e.dateKey}|${e.templateId}');
      }
    }

    // Insert imported shifts
    for (final spec in preview.shifts) {
      if (!DateKeyUtils.isValidDateKey(spec.dateKey)) continue;
      final tpl = ensureTemplate(
        spec.templateName,
        fallbackJobName: spec.jobName,
        fallbackColor: spec.colorValue,
      );
      final pairKey = '${spec.dateKey}|${tpl.id}';
      if (mode == ImportConflictMode.merge && existingPairs.contains(pairKey)) {
        continue;
      }
      final jobId = (spec.jobName != null && spec.jobName!.trim().isNotEmpty)
          ? ensureJob(spec.jobName).id
          : tpl.jobId;
      _shiftEntries.add(
        ShiftEntry(
          id: _nextId('sh'),
          dateKey: spec.dateKey,
          templateId: tpl.id,
          jobId: jobId,
          customStartMinutes: spec.customStartMinutes,
          customEndMinutes: spec.customEndMinutes,
          customUnpaidBreakMinutes: spec.customUnpaidBreakMinutes,
          overtimeMinutes: spec.overtimeMinutes,
          extraPay: spec.extraPay,
          notes: spec.notes,
          location: spec.location,
          createdAt: now,
        ),
      );
      existingPairs.add(pairKey);
      importedShifts++;
    }

    // Replace/add shared schedules by ownerName (case-insensitive)
    for (final sharedSpec in preview.sharedSchedules) {
      final ownerLower = sharedSpec.ownerName.trim().toLowerCase();
      final idx = _sharedSchedules.indexWhere(
        (s) => s.ownerName.trim().toLowerCase() == ownerLower,
      );
      if (idx >= 0) {
        _sharedSchedules[idx] = _sharedSchedules[idx].copyWith(
          ownerName: sharedSpec.ownerName.trim(),
          avatarColorValue: sharedSpec.avatarColorValue,
          importedAt: now,
          entries: sharedSpec.entries,
        );
      } else {
        _sharedSchedules.add(
          SharedSchedule(
            id: _nextId('shr'),
            ownerName: sharedSpec.ownerName.trim(),
            avatarColorValue: sharedSpec.avatarColorValue,
            isVisible: true,
            importedAt: now,
            entries: sharedSpec.entries,
          ),
        );
      }
      importedSharedSchedules++;
    }

    _rebuildEntryIndex();
    _commitAndNotify();

    return ScheduleImportResult(
      createdTemplates: createdTemplates,
      importedShifts: importedShifts,
      importedSharedSchedules: importedSharedSchedules,
      clearedShifts: clearedShifts,
      createdJob: createdJob,
    );
  }
}
