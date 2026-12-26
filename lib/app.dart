import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'models/app_settings.dart';
import 'screens/calendar/calendar_screen.dart';
import 'screens/reports/reports_screen.dart';
import 'screens/settings/display_settings_sheet.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/share/share_screen.dart';
import 'screens/templates/templates_screen.dart';
import 'services/server_sync_service.dart';
import 'services/widget_sync_service.dart';
import 'state/smena_store.dart';
import 'theme/smena_theme.dart';
import 'widgets/floating_nav_bar.dart';

class SmenaApp extends StatefulWidget {
  const SmenaApp({super.key, this.store});

  final SmenaStore? store;

  @override
  State<SmenaApp> createState() => _SmenaAppState();
}

class _SmenaAppState extends State<SmenaApp> with WidgetsBindingObserver {
  SmenaStore? _ownedStore;
  Timer? _widgetDebounce;
  Timer? _autoSyncDebounce;
  bool _syncInFlight = false;

  SmenaStore get _effectiveStore => widget.store ?? _ownedStore!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.store == null) {
      _ownedStore = SmenaStore()..init();
    }
    _attachStoreListener(_effectiveStore);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(WidgetSyncService.pushToNativeWidgets(_effectiveStore));
    });
  }

  @override
  void didUpdateWidget(covariant SmenaApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      final prevStore = oldWidget.store ?? _ownedStore;
      if (prevStore != null && prevStore.onDataChanged == _handleDataChanged) {
        prevStore.onDataChanged = null;
      }

      if (widget.store == null && _ownedStore == null) {
        _ownedStore = SmenaStore()..init();
      } else if (widget.store != null && _ownedStore != null) {
        _ownedStore!.dispose();
        _ownedStore = null;
      }

      _attachStoreListener(_effectiveStore);
      unawaited(WidgetSyncService.pushToNativeWidgets(_effectiveStore));
    }
  }

  void _attachStoreListener(SmenaStore store) {
    store.onDataChanged = _handleDataChanged;
  }

  void _handleDataChanged() {
    if (!mounted) return;
    _widgetDebounce?.cancel();
    _widgetDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      unawaited(WidgetSyncService.pushToNativeWidgets(_effectiveStore));
    });

    final settings = _effectiveStore.settings;
    if (settings.autoSyncEnabled && settings.isSyncConfigured) {
      _autoSyncDebounce?.cancel();
      _autoSyncDebounce = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        unawaited(_silentPush());
      });
    }
  }

  Future<void> _silentPush() async {
    if (_syncInFlight) return;
    final store = _effectiveStore;
    if (!store.settings.autoSyncEnabled || !store.settings.isSyncConfigured) {
      return;
    }
    _syncInFlight = true;
    try {
      await ServerSyncService.pushToServer(store);
    } catch (e) {
      debugPrint('Auto-sync push error: $e');
    } finally {
      _syncInFlight = false;
    }
  }

  Future<void> _silentSyncNow() async {
    if (_syncInFlight) return;
    final store = _effectiveStore;
    if (!store.settings.autoSyncEnabled || !store.settings.isSyncConfigured) {
      return;
    }
    _syncInFlight = true;
    try {
      await ServerSyncService.syncNow(store);
    } catch (e) {
      debugPrint('Auto-sync resume error: $e');
    } finally {
      _syncInFlight = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(WidgetSyncService.pushToNativeWidgets(_effectiveStore));
      unawaited(_silentSyncNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetDebounce?.cancel();
    _autoSyncDebounce?.cancel();
    final currentStore = widget.store ?? _ownedStore;
    if (currentStore != null &&
        currentStore.onDataChanged == _handleDataChanged) {
      currentStore.onDataChanged = null;
    }
    _ownedStore?.dispose();
    super.dispose();
  }

  ThemeMode _resolveThemeMode(AppThemeMode mode) => switch (mode) {
    AppThemeMode.auto => ThemeMode.system,
    AppThemeMode.oledDark => ThemeMode.dark,
    AppThemeMode.light => ThemeMode.light,
  };

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SmenaStore>.value(
      value: _effectiveStore,
      child: Consumer<SmenaStore>(
        builder: (context, store, _) {
          final themeMode = _resolveThemeMode(store.settings.themeMode);
          return MaterialApp(
            title: store.l10n.appName,
            debugShowCheckedModeBanner: false,
            theme: SmenaTheme.buildLightTheme(),
            darkTheme: SmenaTheme.buildDarkTheme(),
            themeMode: themeMode,
            home: const _SmenaShell(),
          );
        },
      ),
    );
  }
}

class _SmenaShell extends StatefulWidget {
  const _SmenaShell();

  @override
  State<_SmenaShell> createState() => _SmenaShellState();
}

class _SmenaShellState extends State<_SmenaShell> {
  int _currentIndex = 0;
  int _templatesInitialSegment = 0;
  int _templatesKeyCounter = 0;

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  void _openTemplates({int segment = 0}) {
    setState(() {
      if (_templatesInitialSegment != segment) {
        _templatesInitialSegment = segment;
        _templatesKeyCounter++;
      } else if (segment == 2) {
        // Ensure TemplatesScreen rebuilds on Rotations segment when jumped from Settings
        _templatesKeyCounter++;
      }
      _currentIndex = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hideNavBar = store.isPaintMode && _currentIndex == 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            ),
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            IndexedStack(
              index: _currentIndex,
              children: [
                CalendarScreen(
                  onOpenTemplates: () => _openTemplates(segment: 0),
                  onOpenDisplaySettings: () =>
                      showDisplaySettingsSheet(context),
                  onOpenShare: () => _selectTab(2),
                ),
                const ReportsScreen(),
                const ShareScreen(),
                TemplatesScreen(
                  key: ValueKey('templates_$_templatesKeyCounter'),
                  initialSegment: _templatesInitialSegment,
                ),
                SettingsScreen(
                  onOpenRotations: () => _openTemplates(segment: 2),
                ),
              ],
            ),
            // Floating liquid-glass bottom nav bar (hidden smoothly in paint mode)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: hideNavBar,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  offset: hideNavBar ? const Offset(0, 1.4) : Offset.zero,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: hideNavBar ? 0.0 : 1.0,
                    child: FloatingNavBar(
                      currentIndex: _currentIndex,
                      onTap: _selectTab,
                      l10n: store.l10n,
                      enableHaptics: store.settings.hapticsAndClicksEnabled,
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
