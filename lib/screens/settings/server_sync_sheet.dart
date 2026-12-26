import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/server_sync_service.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showServerSyncSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ServerSyncSheet(),
  );
}

class ServerSyncSheet extends StatefulWidget {
  const ServerSyncSheet({super.key});

  @override
  State<ServerSyncSheet> createState() => _ServerSyncSheetState();
}

class _ServerSyncSheetState extends State<ServerSyncSheet> {
  late final TextEditingController _urlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _workspaceController;
  late final TextEditingController _secretController;

  bool _obscureApiKey = true;
  bool _obscureSecret = true;
  bool _testing = false;
  bool _syncing = false;
  bool _showExportQr = false;

  ServerHealthResult? _healthResult;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SmenaStore>().settings;
    _urlController = TextEditingController(text: settings.serverUrl);
    _apiKeyController = TextEditingController(text: settings.serverApiKey);
    _workspaceController = TextEditingController(text: settings.syncWorkspaceId);
    _secretController = TextEditingController(text: settings.syncWorkspaceSecret);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _apiKeyController.dispose();
    _workspaceController.dispose();
    _secretController.dispose();
    super.dispose();
  }

  void _haptic(SmenaStore store) {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  void _saveCredentials(SmenaStore store, {bool showBanner = true}) {
    final l10n = store.l10n;
    final nextUrl = ServerSyncService.normalizeUrl(_urlController.text);
    final nextKey = _apiKeyController.text.trim();
    final nextWorkspace = _workspaceController.text.trim();
    final nextSecret = _secretController.text.trim();

    final changedEndpoint = nextUrl != store.settings.serverUrl ||
        nextWorkspace != store.settings.syncWorkspaceId;

    store.updateSettings(
      store.settings.copyWith(
        serverUrl: nextUrl,
        serverApiKey: nextKey,
        syncWorkspaceId: nextWorkspace,
        syncWorkspaceSecret: nextSecret,
        lastSyncedVersion: changedEndpoint ? 0 : store.settings.lastSyncedVersion,
        clearLastSyncedAt: changedEndpoint,
      ),
    );
    _urlController.text = nextUrl;

    if (showBanner && mounted) {
      setState(() {
        _statusMessage = l10n.isRu ? 'Настройки сохранены' : 'Settings saved';
        _statusIsError = false;
      });
    }
  }

  Future<void> _testConnection(SmenaStore store) async {
    _haptic(store);
    final url = ServerSyncService.normalizeUrl(_urlController.text);
    if (url.isEmpty) {
      setState(() {
        _healthResult = const ServerHealthResult(
          ok: false,
          error: 'URL empty',
        );
        _statusMessage = store.l10n.isRu
            ? 'Укажите адрес сервера'
            : 'Enter a server URL';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _testing = true;
      _healthResult = null;
      _statusMessage = null;
    });

    final result = await ServerSyncService.testConnection(
      url,
      apiKey: _apiKeyController.text.trim(),
    );

    if (!mounted) return;
    setState(() {
      _testing = false;
      _healthResult = result;
      if (result.ok) {
        _statusIsError = false;
        _statusMessage = null;
      } else {
        _statusIsError = true;
        _statusMessage = result.error;
      }
    });
  }

  Future<void> _runSync(SmenaStore store) async {
    _haptic(store);
    _saveCredentials(store, showBanner: false);
    final l10n = store.l10n;
    if (!store.settings.isSyncConfigured) {
      setState(() {
        _statusMessage = l10n.isRu
            ? 'Заполните адрес, ID пространства и секрет'
            : 'Fill in URL, workspace ID, and secret';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _syncing = true;
      _statusMessage = null;
    });
    final res = await ServerSyncService.syncNow(store);
    if (!mounted) return;
    setState(() => _syncing = false);
    _handleSyncResult(store, res, allowConflictDialog: true);
  }

  Future<void> _runPush(SmenaStore store, {bool force = false}) async {
    _haptic(store);
    _saveCredentials(store, showBanner: false);
    final l10n = store.l10n;
    if (!store.settings.isSyncConfigured) {
      setState(() {
        _statusMessage = l10n.isRu
            ? 'Заполните адрес, ID пространства и секрет'
            : 'Fill in URL, workspace ID, and secret';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _syncing = true;
      _statusMessage = null;
    });
    final res = await ServerSyncService.pushToServer(store, force: force);
    if (!mounted) return;
    setState(() => _syncing = false);
    _handleSyncResult(store, res, allowConflictDialog: true);
  }

  Future<void> _runPull(SmenaStore store) async {
    _haptic(store);
    _saveCredentials(store, showBanner: false);
    final l10n = store.l10n;
    if (!store.settings.isSyncConfigured) {
      setState(() {
        _statusMessage = l10n.isRu
            ? 'Заполните адрес, ID пространства и секрет'
            : 'Fill in URL, workspace ID, and secret';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _syncing = true;
      _statusMessage = null;
    });
    final res = await ServerSyncService.pullFromServer(store);
    if (!mounted) return;
    setState(() => _syncing = false);
    _handleSyncResult(store, res, allowConflictDialog: false);
  }

  void _handleSyncResult(
    SmenaStore store,
    ServerSyncResult res, {
    required bool allowConflictDialog,
  }) {
    final l10n = store.l10n;
    if (res.status == ServerSyncStatus.conflict && allowConflictDialog) {
      _showConflictDialog(store, res.serverVersion);
      return;
    }

    final text = switch (res.status) {
      ServerSyncStatus.ok => res.message ??
          (l10n.isRu
              ? 'Синхронизировано (v${res.version ?? 0})'
              : 'Synced (v${res.version ?? 0})'),
      ServerSyncStatus.upToDate => l10n.isRu
          ? 'Актуально (v${res.version ?? store.settings.lastSyncedVersion})'
          : 'Up to date (v${res.version ?? store.settings.lastSyncedVersion})',
      ServerSyncStatus.conflict => l10n.isRu
          ? 'Конфликт версий (сервер v${res.serverVersion ?? '?'})'
          : 'Version conflict (server v${res.serverVersion ?? '?'})',
      ServerSyncStatus.notFound => l10n.isRu
          ? 'Пространство не найдено на сервере'
          : 'Workspace not found on server',
      ServerSyncStatus.unauthorized => l10n.isRu
          ? 'Ошибка авторизации: проверьте ключ и секрет'
          : 'Unauthorized: check API key and secret',
      ServerSyncStatus.error => res.message ??
          (l10n.isRu ? 'Ошибка соединения' : 'Connection error'),
    };

    setState(() {
      _statusMessage = text;
      _statusIsError = !res.isOk;
    });
  }

  Future<void> _showConflictDialog(SmenaStore store, int? serverVersion) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.isRu ? 'Конфликт версий' : 'Version conflict'),
        content: Text(
          l10n.isRu
              ? 'На сервере уже есть более новая версия графика${serverVersion != null ? ' (v$serverVersion)' : ''}. Выберите действие:'
              : 'The server has a different schedule version${serverVersion != null ? ' (v$serverVersion)' : ''}. Choose how to resolve:',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text(l10n.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('pull'),
            child: Text(
              l10n.isRu ? 'Загрузить с сервера' : 'Pull from server',
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.shiftDayRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop('force_push'),
            child: Text(
              l10n.isRu ? 'Перезаписать на сервере' : 'Overwrite server',
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'pull') {
      await _runPull(store);
    } else if (action == 'force_push') {
      await _runPush(store, force: true);
    }
  }

  Future<void> _pasteConfig(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = clip?.text?.trim() ?? '';
    final decoded = ServerSyncService.decodeServerConfig(raw);
    if (decoded == null) {
      if (!mounted) return;
      final pasted = await _promptPasteConfigDialog(l10n);
      if (pasted == null) return;
      _applyDecodedConfig(store, pasted);
      return;
    }
    _applyDecodedConfig(store, decoded);
  }

  Future<Map<String, String>?> _promptPasteConfigDialog(SmenaL10n l10n) async {
    final controller = TextEditingController();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.isRu ? 'Вставить конфиг' : 'Paste config'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: 'SMENA_SRV1:...',
            helperText: l10n.isRu
                ? 'Вставьте код SMENA_SRV1:... или JSON'
                : 'Paste a SMENA_SRV1:... code or JSON',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final decoded =
                  ServerSyncService.decodeServerConfig(controller.text);
              Navigator.of(ctx).pop(decoded);
            },
            child: Text(l10n.apply),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _applyDecodedConfig(SmenaStore store, Map<String, String> decoded) {
    final l10n = store.l10n;
    setState(() {
      _urlController.text = decoded['url'] ?? '';
      _apiKeyController.text = decoded['key'] ?? '';
      _workspaceController.text = decoded['workspace'] ?? '';
      _secretController.text = decoded['secret'] ?? '';
      _statusMessage = l10n.isRu
          ? 'Конфиг загружен. Сохраните и проверьте соединение.'
          : 'Config loaded. Save and test connection.';
      _statusIsError = false;
    });
    _saveCredentials(store, showBanner: false);
  }

  String _formatLastSynced(SmenaStore store) {
    final l10n = store.l10n;
    final raw = store.settings.lastSyncedAt;
    final version = store.settings.lastSyncedVersion;
    if (raw == null || raw.isEmpty) {
      return l10n.isRu ? 'Ещё не синхронизировано' : 'Never synced';
    }
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return 'v$version';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} $hh:$mm • v$version';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;

    final configCode = ServerSyncService.encodeServerConfig(
      settings.copyWith(
        serverUrl: ServerSyncService.normalizeUrl(_urlController.text),
        serverApiKey: _apiKeyController.text.trim(),
        syncWorkspaceId: _workspaceController.text.trim(),
        syncWorkspaceSecret: _secretController.text.trim(),
      ),
    );
    final canExportConfig = _urlController.text.trim().isNotEmpty &&
        _workspaceController.text.trim().isNotEmpty;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.isRu ? 'Свой сервер' : 'Self-Hosted Server',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatLastSynced(store),
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 12,
                          color: store.hasUnsyncedChanges &&
                                  settings.isSyncConfigured
                              ? colors.shiftVacationAmber
                              : colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (store.hasUnsyncedChanges && settings.isSyncConfigured)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.shiftVacationAmber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l10n.isRu ? 'Есть изм.' : 'Unsynced',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.shiftVacationAmber,
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Health status pill
                  if (_healthResult != null) ...[
                    _HealthStatusPill(
                      result: _healthResult!,
                      l10n: l10n,
                      colors: colors,
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Inline status message
                  if (_statusMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: (_statusIsError
                                ? colors.shiftDayRed
                                : const Color(0xFF34C759))
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_statusIsError
                                  ? colors.shiftDayRed
                                  : const Color(0xFF34C759))
                              .withValues(alpha: 0.35),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _statusIsError
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: _statusIsError
                                ? colors.shiftDayRed
                                : const Color(0xFF34C759),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 13,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Form card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FieldLabel(
                          text: l10n.isRu
                              ? 'Адрес сервера (IP/URL)'
                              : 'Server URL (IP/URL)',
                          colors: colors,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'http://192.168.1.10:8420',
                            prefixIcon: Icon(Icons.dns_rounded, size: 19),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _FieldLabel(
                          text: l10n.isRu
                              ? 'Ключ сервера (Bearer Key)'
                              : 'Server API Key (Bearer Key)',
                          colors: colors,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _apiKeyController,
                          obscureText: _obscureApiKey,
                          autocorrect: false,
                          decoration: InputDecoration(
                            hintText: l10n.isRu
                                ? 'Если включена авторизация'
                                : 'Optional if auth disabled',
                            prefixIcon:
                                const Icon(Icons.vpn_key_rounded, size: 19),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscureApiKey = !_obscureApiKey,
                              ),
                              icon: Icon(
                                _obscureApiKey
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _FieldLabel(
                          text: l10n.isRu
                              ? 'ID пространства (Workspace ID)'
                              : 'Workspace ID',
                          colors: colors,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _workspaceController,
                          autocorrect: false,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: l10n.isRu ? 'family или my-shifts' : 'family or my-shifts',
                            prefixIcon:
                                const Icon(Icons.workspaces_rounded, size: 19),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _FieldLabel(
                          text: l10n.isRu
                              ? 'Секрет пространства'
                              : 'Workspace secret',
                          colors: colors,
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _secretController,
                          obscureText: _obscureSecret,
                          autocorrect: false,
                          decoration: InputDecoration(
                            hintText: l10n.isRu
                                ? 'Пароль доступа к графику'
                                : 'Secret passphrase',
                            prefixIcon:
                                const Icon(Icons.lock_rounded, size: 19),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscureSecret = !_obscureSecret,
                              ),
                              icon: Icon(
                                _obscureSecret
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Save & Test row
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accentBlue,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            _haptic(store);
                            _saveCredentials(store);
                          },
                          child: Text(l10n.save),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _testing
                              ? null
                              : () => _testConnection(store),
                          icon: _testing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.wifi_tethering_rounded, size: 18),
                          label: Text(
                            l10n.isRu ? 'Проверить' : 'Test',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Sync actions
                  Text(
                    l10n.isRu ? 'Синхронизация' : 'Synchronization',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF34C759),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _syncing ? null : () => _runSync(store),
                    icon: _syncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sync_rounded, size: 20),
                    label: Text(
                      l10n.isRu ? 'Синхронизировать' : 'Sync now',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _syncing ? null : () => _runPush(store),
                          icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                          label: Text(l10n.isRu ? 'Отправить' : 'Push'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _syncing ? null : () => _runPull(store),
                          icon:
                              const Icon(Icons.cloud_download_rounded, size: 18),
                          label: Text(l10n.isRu ? 'Загрузить' : 'Pull'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Auto sync toggle
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.isRu
                                    ? 'Автосинхронизация'
                                    : 'Auto-sync',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                              Text(
                                l10n.isRu
                                    ? 'Отправка изменений и обновление при входе'
                                    : 'Push changes & sync on app resume',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 12,
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: settings.autoSyncEnabled,
                          activeTrackColor: colors.accentBlue,
                          onChanged: (v) {
                            _haptic(store);
                            store.updateSettings(
                              settings.copyWith(autoSyncEnabled: v),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Config transfer between devices
                  Text(
                    l10n.isRu
                        ? 'Перенос настроек на другой телефон'
                        : 'Transfer config to another device',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: canExportConfig
                              ? () {
                                  _haptic(store);
                                  setState(
                                    () => _showExportQr = !_showExportQr,
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: Text(
                            l10n.isRu ? 'Экспорт (QR)' : 'Export (QR)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => _pasteConfig(store),
                          icon: const Icon(Icons.content_paste_rounded, size: 18),
                          label: Text(
                            l10n.isRu ? 'Вставить конфиг' : 'Paste config',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showExportQr && canExportConfig) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                        border:
                            Border.all(color: colors.glassBorder, width: 0.5),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: QrImageView(
                              data: configCode,
                              version: QrVersions.auto,
                              size: 180,
                              backgroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            configCode,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 11,
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: configCode),
                              );
                              if (!mounted) return;
                              setState(() {
                                _statusMessage = l10n.isRu
                                    ? 'Код конфига скопирован'
                                    : 'Config code copied';
                                _statusIsError = false;
                              });
                            },
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            label: Text(
                              l10n.isRu ? 'Скопировать код' : 'Copy code',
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
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text, required this.colors});

  final String text;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: smenaFontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: colors.textSecondary,
      ),
    );
  }
}

class _HealthStatusPill extends StatelessWidget {
  const _HealthStatusPill({
    required this.result,
    required this.l10n,
    required this.colors,
  });

  final ServerHealthResult result;
  final SmenaL10n l10n;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    final color = result.ok ? const Color(0xFF34C759) : colors.shiftDayRed;
    final ver = result.version != null ? ' • v${result.version}' : '';
    final label = result.ok
        ? (l10n.isRu
            ? 'Онлайн • ${result.latencyMs} мс$ver'
            : 'Online • ${result.latencyMs} ms$ver')
        : (l10n.isRu ? 'Сервер недоступен' : 'Server unreachable');

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4), width: 0.7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
