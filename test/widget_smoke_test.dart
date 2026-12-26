import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smena/app.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/l10n/smena_l10n.dart';
import 'package:smena/models/models.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  setUpAll(() async {
    await initSmenaDateFormatting();
  });

  Future<void> pumpAtSize(
    WidgetTester tester,
    SmenaStore store,
    Size size,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(SmenaApp(store: store));
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final size in const [Size(390, 844), Size(430, 932)]) {
    testWidgets('Full Smena smoke walk at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final store = SmenaStore.inMemory(seedDemo: true);
      await pumpAtSize(tester, store, size);

      // --- Calendar (Month) ---
      expect(find.text('Отчеты'), findsOneWidget);
      expect(find.text('Поделиться'), findsOneWidget);
      expect(find.text('Смены'), findsOneWidget);
      expect(find.text('Еще'), findsOneWidget);

      // --- Paint Mode: open, tap & drag, undo, done ---
      final editFab = find.byIcon(Icons.edit_rounded);
      expect(editFab, findsWidgets);
      await tester.tap(editFab.first);
      await tester.pump(const Duration(milliseconds: 350));
      expect(store.isPaintMode, isTrue);

      // Tap day 15 and drag across grid cells inside calendar card
      final day15 = find.text('15');
      if (day15.evaluate().isNotEmpty) {
        await tester.tap(day15.first);
        await tester.pump(const Duration(milliseconds: 120));
        await tester.drag(day15.first, const Offset(80, 0));
        await tester.pump(const Duration(milliseconds: 150));
      }

      // Tap Undo button if enabled, then Done
      final doneBtn = find.text('Готово');
      expect(doneBtn, findsOneWidget);
      final undoIcon = find.byIcon(Icons.undo_rounded);
      if (undoIcon.evaluate().isNotEmpty) {
        await tester.tap(undoIcon.first);
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.tap(doneBtn);
      await tester.pump(const Duration(milliseconds: 350));
      expect(store.isPaintMode, isFalse);

      // --- Calendar View Popover: Week, Year, Agenda, back to Month ---
      for (final modeLabel in ['Неделя', 'Год', 'Повестка дня', 'Месяц']) {
        final trigger = find.byIcon(Icons.calendar_month_outlined);
        expect(trigger, findsOneWidget);
        await tester.tap(trigger);
        await tester.pump(const Duration(milliseconds: 280));
        final option = find.text(modeLabel);
        expect(option, findsWidgets, reason: 'Popover should show $modeLabel');
        await tester.tap(option.last);
        await tester.pump(const Duration(milliseconds: 300));
      }

      // --- Day Detail Sheet -> Shift Quick Picker -> Event Editor ---
      final day10 = find.text('10');
      if (day10.evaluate().isNotEmpty) {
        await tester.tap(day10.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // Open Shift Quick Picker if button exists
        final addShift = find.text('Смена');
        if (addShift.evaluate().isNotEmpty) {
          await tester.ensureVisible(addShift.first);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(addShift.first, warnIfMissed: false);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          // Dismiss Shift Quick Picker
          final closeIcon = find.byIcon(Icons.close_rounded);
          if (closeIcon.evaluate().isNotEmpty) {
            await tester.tap(closeIcon.first);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          }
        }

        // Open Event Editor Modal if button exists
        final addEvent = find.text('Событие');
        if (addEvent.evaluate().isNotEmpty) {
          await tester.ensureVisible(addEvent.first);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(addEvent.first, warnIfMissed: false);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          final closeBtn = find.text('Закрыть');
          if (closeBtn.evaluate().isNotEmpty) {
            await tester.tap(closeBtn.first);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          }
        }

        // Ensure any modal sheets are popped cleanly
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        while (nav.canPop()) {
          nav.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
        }
      }

      // --- Tab 1: Reports (empty & populated) ---
      await tester.tap(find.text('Отчеты').last);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Добавить отчет'), findsOneWidget);

      store.addReport(
        const CustomReport(
          id: 'rep_smoke',
          name: 'Итоговый отчет',
          colorValue: 0xFF3E7BFA,
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Итоговый отчет'), findsOneWidget);

      // --- Tab 2: Share (empty avatars & populated compare view) ---
      await tester.tap(find.text('Поделиться').last);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Иван'), findsOneWidget);
      expect(find.text('Эмма'), findsOneWidget);
      expect(find.text('София'), findsOneWidget);

      store.addSharedSchedule(
        SharedSchedule(
          id: 'shr_smoke',
          ownerName: 'Анна',
          avatarColorValue: 0xFF22C55E,
          isVisible: true,
          importedAt: DateTime.utc(2026, 12, 25),
          entries: [
            SharedScheduleEntry(
              dateKey: DateKeyUtils.todayKey(),
              label: 'Д',
              colorValue: 0xFFFF5C72,
              startMinutes: 8 * 60,
              endMinutes: 20 * 60,
            ),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Анна'), findsOneWidget);

      // Open Compare View if present
      final compareBtn = find.text('Сравнить графики');
      if (compareBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(compareBtn.first);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(compareBtn.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Сравнение графиков'), findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      // --- Tab 3: Templates (Смены | Работы | Чередование) ---
      await tester.tap(find.text('Смены').last);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Работы'), findsOneWidget);
      expect(find.text('Чередование'), findsOneWidget);
      await tester.tap(find.text('Работы'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Чередование'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2/2'), findsWidgets);

      // --- Tab 4: More (Settings + sheets) ---
      await tester.tap(find.text('Еще').last);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Настройки'), findsOneWidget);

      // Open and close key Settings sheets if visible
      for (final rowLabel in ['Отображение', 'Будильники', 'Праздники']) {
        final row = find.text(rowLabel);
        if (row.evaluate().isNotEmpty) {
          await tester.ensureVisible(row.first);
          await tester.pump(const Duration(milliseconds: 120));
          await tester.tap(row.first);
          await tester.pump(const Duration(milliseconds: 280));
          await tester.tapAt(const Offset(10, 10));
          await tester.pump(const Duration(milliseconds: 240));
        }
      }

      // --- v1.1.0 Sheets: ServerSyncSheet, WidgetSettingsSheet, ScheduleImportSheet ---
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      Future<void> popAllModals() async {
        while (nav.canPop()) {
          nav.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      // 1. ServerSyncSheet
      final serverRow = find.text('Свой сервер');
      expect(serverRow, findsOneWidget);
      await tester.ensureVisible(serverRow);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(serverRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Проверить'), findsOneWidget);
      await popAllModals();

      // 2. WidgetSettingsSheet (tap > chevron + toggle shared schedules switch)
      final widgetsRow = find.text('Виджеты на рабочий стол');
      expect(widgetsRow, findsOneWidget);
      await tester.ensureVisible(widgetsRow);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(widgetsRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final sheetScroll = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      );
      final nextWeekIcon = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Icons.chevron_right_rounded),
      );
      if (nextWeekIcon.evaluate().isNotEmpty) {
        await tester.tap(nextWeekIcon.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 200));
      }
      final widgetSwitch = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Switch),
      );
      if (widgetSwitch.evaluate().isNotEmpty) {
        if (sheetScroll.evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            widgetSwitch.first,
            120,
            scrollable: sheetScroll.first,
          );
        }
        await tester.tap(widgetSwitch.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 200));
      }
      await popAllModals();

      // 3. ScheduleImportSheet (paste JSON snippet, tap Проверить, verify preview)
      final importRow = find.text('Импорт графика (1–3 года / AI)');
      expect(importRow, findsOneWidget);
      await tester.ensureVisible(importRow);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(importRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final importScroll = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      );
      final editorToggle = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Icons.edit_note_rounded),
      );
      if (editorToggle.evaluate().isNotEmpty) {
        await tester.tap(editorToggle.first, warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }
      final editor = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(editor, findsOneWidget);
      await tester.enterText(
        editor.first,
        '{"format":"smena-schedule-v1","days":{"2027-01-01":"День","2027-01-02":"Ночь"}}',
      );
      await tester.pump(const Duration(milliseconds: 150));
      final validateBtn = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Проверить'),
      );
      expect(validateBtn, findsOneWidget);
      if (importScroll.evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          validateBtn.first,
          120,
          scrollable: importScroll.first,
        );
      }
      await tester.tap(validateBtn.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final importBtn = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Импортировать график'),
      );
      if (importScroll.evaluate().isNotEmpty && importBtn.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          importBtn,
          150,
          scrollable: importScroll.first,
        );
      }
      expect(importBtn, findsOneWidget);
      await popAllModals();

      // Ensure no framework/layout/overflow exceptions occurred.
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Paint mode hides floating nav bar and shows PaintToolbar', (tester) async {
    final store = SmenaStore.inMemory(seedDemo: true);
    await pumpAtSize(tester, store, const Size(390, 844));

    store.enterPaintMode(
      brush: const PaintBrush.template(DefaultSeed.dayTemplateId),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Готово'), findsOneWidget);

    store.exitPaintMode();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Готово'), findsNothing);
  });
}
