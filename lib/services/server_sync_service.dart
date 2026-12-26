import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../state/smena_store.dart';

enum ServerSyncStatus { ok, upToDate, conflict, notFound, unauthorized, error }

@immutable
class ServerHealthResult {
  const ServerHealthResult({
    required this.ok,
    this.latencyMs = 0,
    this.version,
    this.authRequired = false,
    this.error,
  });

  final bool ok;
  final int latencyMs;
  final String? version;
  final bool authRequired;
  final String? error;
}

@immutable
class ServerSyncResult {
  const ServerSyncResult({
    required this.status,
    this.version,
    this.updatedAt,
    this.message,
    this.serverVersion,
  });

  final ServerSyncStatus status;
  final int? version;
  final DateTime? updatedAt;
  final String? message;
  final int? serverVersion;

  bool get isOk =>
      status == ServerSyncStatus.ok || status == ServerSyncStatus.upToDate;
}

class ServerSyncService {
  static const String configPrefix = 'SMENA_SRV1:';
  static const Duration defaultTimeout = Duration(seconds: 12);

  static String normalizeUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Future<ServerHealthResult> testConnection(
    String serverUrl, {
    String apiKey = '',
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final base = normalizeUrl(serverUrl);
    if (base.isEmpty) {
      return const ServerHealthResult(
        ok: false,
        error: 'Server URL is empty.',
      );
    }

    final sw = Stopwatch()..start();
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$base/api/v1/health');
      final req = await client.getUrl(uri).timeout(timeout);
      if (apiKey.trim().isNotEmpty) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${apiKey.trim()}',
        );
      }
      final resp = await req.close().timeout(timeout);
      final body = await _readResponseText(resp).timeout(timeout);
      sw.stop();

      if (resp.statusCode != 200) {
        return ServerHealthResult(
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
          error: 'HTTP ${resp.statusCode}: ${_extractError(body)}',
        );
      }

      final map = _tryDecodeMap(body);
      if (map == null || map['ok'] != true) {
        return ServerHealthResult(
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
          error: 'Unexpected health response.',
        );
      }

      return ServerHealthResult(
        ok: true,
        latencyMs: sw.elapsedMilliseconds,
        version: map['version']?.toString(),
        authRequired: (map['authRequired'] as bool?) ?? false,
      );
    } catch (e) {
      sw.stop();
      return ServerHealthResult(
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        error: e.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<ServerSyncResult> pushToServer(
    SmenaStore store, {
    bool force = false,
    int? baseVersion,
    Duration timeout = defaultTimeout,
  }) async {
    final settings = store.settings;
    if (!settings.isSyncConfigured) {
      return const ServerSyncResult(
        status: ServerSyncStatus.error,
        message: 'Server sync is not configured.',
      );
    }

    final base = normalizeUrl(settings.serverUrl);
    final workspace = Uri.encodeComponent(settings.syncWorkspaceId.trim());
    final effectiveBase = baseVersion ??
        (settings.lastSyncedVersion > 0 ? settings.lastSyncedVersion : null);

    final payloadMap = <String, dynamic>{
      'baseVersion': force ? null : effectiveBase,
      'force': force,
      'data': _buildSyncData(store),
    };
    final gzipBytes = gzip.encode(utf8.encode(jsonEncode(payloadMap)));

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$base/api/v1/sync/$workspace');
      final req = await client.putUrl(uri).timeout(timeout);
      _applyAuthHeaders(req, settings, includeWorkspaceSecret: true);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('Content-Encoding', 'gzip');
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');
      req.contentLength = gzipBytes.length;
      req.add(gzipBytes);

      final resp = await req.close().timeout(timeout);
      final body = await _readResponseText(resp).timeout(timeout);
      final map = _tryDecodeMap(body);

      if (resp.statusCode == 200) {
        final version = (map?['version'] as num?)?.toInt() ??
            (settings.lastSyncedVersion + 1);
        final updatedAt = _parseDate(map?['updatedAt']) ?? DateTime.now().toUtc();
        await store.updateSyncMetadata(version: version, syncedAt: updatedAt);
        return ServerSyncResult(
          status: ServerSyncStatus.ok,
          version: version,
          updatedAt: updatedAt,
          serverVersion: version,
          message: 'Pushed v$version',
        );
      }

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return ServerSyncResult(
          status: ServerSyncStatus.unauthorized,
          message: _extractError(body),
        );
      }

      if (resp.statusCode == 409) {
        return ServerSyncResult(
          status: ServerSyncStatus.conflict,
          serverVersion: (map?['serverVersion'] as num?)?.toInt(),
          updatedAt: _parseDate(map?['updatedAt']),
          message: _extractError(body),
        );
      }

      return ServerSyncResult(
        status: ServerSyncStatus.error,
        message: 'HTTP ${resp.statusCode}: ${_extractError(body)}',
      );
    } catch (e) {
      return ServerSyncResult(
        status: ServerSyncStatus.error,
        message: e.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<ServerSyncResult> pullFromServer(
    SmenaStore store, {
    bool onlyIfNewer = false,
    Duration timeout = defaultTimeout,
  }) async {
    final settings = store.settings;
    if (!settings.isSyncConfigured) {
      return const ServerSyncResult(
        status: ServerSyncStatus.error,
        message: 'Server sync is not configured.',
      );
    }

    final localVersion = settings.lastSyncedVersion;
    final fetch = await _getWorkspace(
      settings,
      sinceVersion: (onlyIfNewer && localVersion > 0) ? localVersion : null,
      timeout: timeout,
    );

    if (fetch.status != ServerSyncStatus.ok) {
      return fetch.toSyncResult();
    }

    final remoteVersion = fetch.version ?? 0;
    final remoteUpdatedAt = fetch.updatedAt ?? DateTime.now().toUtc();
    if (onlyIfNewer && localVersion > 0 && remoteVersion <= localVersion) {
      return ServerSyncResult(
        status: ServerSyncStatus.upToDate,
        version: remoteVersion,
        updatedAt: remoteUpdatedAt,
        serverVersion: remoteVersion,
      );
    }

    final remoteData = fetch.data;
    if (remoteData == null) {
      return const ServerSyncResult(
        status: ServerSyncStatus.error,
        message: 'Server response is missing data.',
      );
    }

    await _applyRemoteData(store, remoteData, remoteVersion, remoteUpdatedAt);
    return ServerSyncResult(
      status: ServerSyncStatus.ok,
      version: remoteVersion,
      updatedAt: remoteUpdatedAt,
      serverVersion: remoteVersion,
      message: 'Pulled v$remoteVersion',
    );
  }

  static Future<ServerSyncResult> syncNow(
    SmenaStore store, {
    Duration timeout = defaultTimeout,
  }) async {
    final settings = store.settings;
    if (!settings.isSyncConfigured) {
      return const ServerSyncResult(
        status: ServerSyncStatus.error,
        message: 'Server sync is not configured.',
      );
    }

    final localVersion = settings.lastSyncedVersion;
    final fetch = await _getWorkspace(
      settings,
      sinceVersion: localVersion > 0 ? localVersion : null,
      timeout: timeout,
    );

    if (fetch.status == ServerSyncStatus.unauthorized) {
      return fetch.toSyncResult();
    }
    if (fetch.status == ServerSyncStatus.error) {
      return fetch.toSyncResult();
    }
    if (fetch.status == ServerSyncStatus.notFound) {
      return pushToServer(store, force: true, timeout: timeout);
    }
    if (fetch.status == ServerSyncStatus.upToDate) {
      if (store.hasUnsyncedChanges) {
        return pushToServer(
          store,
          baseVersion: localVersion > 0 ? localVersion : null,
          timeout: timeout,
        );
      }
      return ServerSyncResult(
        status: ServerSyncStatus.upToDate,
        version: localVersion,
        updatedAt: _parseDate(settings.lastSyncedAt),
        serverVersion: localVersion,
        message: 'Up to date (v$localVersion)',
      );
    }

    final remoteVersion = fetch.version ?? 0;
    final remoteUpdatedAt = fetch.updatedAt ?? DateTime.now().toUtc();
    if (localVersion == 0 || remoteVersion > localVersion) {
      if (fetch.data == null) {
        return const ServerSyncResult(
          status: ServerSyncStatus.error,
          message: 'Server response is missing data.',
        );
      }
      await _applyRemoteData(store, fetch.data!, remoteVersion, remoteUpdatedAt);
      return ServerSyncResult(
        status: ServerSyncStatus.ok,
        version: remoteVersion,
        updatedAt: remoteUpdatedAt,
        serverVersion: remoteVersion,
        message: 'Pulled v$remoteVersion',
      );
    }

    return pushToServer(store, baseVersion: remoteVersion, timeout: timeout);
  }

  static Future<bool> pushSharedSchedule(
    AppSettings settings,
    String codeId,
    String shareSecret,
    SharedSchedule schedule, {
    Duration timeout = defaultTimeout,
  }) async {
    final base = normalizeUrl(settings.serverUrl);
    if (base.isEmpty || codeId.trim().isEmpty || shareSecret.trim().isEmpty) {
      return false;
    }

    final payload = <String, dynamic>{
      'ownerName': schedule.ownerName,
      'avatarColorValue': schedule.avatarColorValue,
      'entries': schedule.entries.map((e) => e.toJson()).toList(),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    final gzipBytes = gzip.encode(utf8.encode(jsonEncode(payload)));

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final encodedId = Uri.encodeComponent(codeId.trim());
      final uri = Uri.parse('$base/api/v1/shared/$encodedId');
      final req = await client.putUrl(uri).timeout(timeout);
      _applyAuthHeaders(req, settings, includeWorkspaceSecret: false);
      req.headers.set('X-Share-Secret', shareSecret.trim());
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('Content-Encoding', 'gzip');
      req.contentLength = gzipBytes.length;
      req.add(gzipBytes);

      final resp = await req.close().timeout(timeout);
      await resp.drain<void>();
      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('ServerSyncService pushSharedSchedule error: $e');
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<SharedSchedule?> pullSharedSchedule(
    AppSettings settings,
    String codeId, {
    Duration timeout = defaultTimeout,
  }) async {
    final base = normalizeUrl(settings.serverUrl);
    if (base.isEmpty || codeId.trim().isEmpty) return null;

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final encodedId = Uri.encodeComponent(codeId.trim());
      final uri = Uri.parse('$base/api/v1/shared/$encodedId');
      final req = await client.getUrl(uri).timeout(timeout);
      _applyAuthHeaders(req, settings, includeWorkspaceSecret: false);
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');

      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != 200) return null;
      final body = await _readResponseText(resp).timeout(timeout);
      final map = _tryDecodeMap(body);
      if (map == null) return null;

      final dataRaw = map['data'];
      final data = dataRaw is Map
          ? Map<String, dynamic>.from(dataRaw)
          : map;
      final owner = (map['ownerName'] ?? data['ownerName'])?.toString().trim() ?? '';
      final updatedAt = _parseDate(map['updatedAt'] ?? data['updatedAt']) ??
          DateTime.now().toUtc();
      final color = (data['avatarColorValue'] as num?)?.toInt() ?? 0xFF6C8CFF;
      final entriesRaw = data['entries'];
      final entries = <SharedScheduleEntry>[];
      if (entriesRaw is List) {
        for (final item in entriesRaw) {
          if (item is Map) {
            entries.add(
              SharedScheduleEntry.fromJson(Map<String, dynamic>.from(item)),
            );
          }
        }
      }

      return SharedSchedule(
        id: 'shr_srv_${codeId.trim()}',
        ownerName: owner.isNotEmpty ? owner : codeId.trim(),
        avatarColorValue: color,
        isVisible: true,
        importedAt: updatedAt,
        entries: entries,
      );
    } catch (e) {
      debugPrint('ServerSyncService pullSharedSchedule error: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static String encodeServerConfig(AppSettings settings) {
    final map = <String, String>{
      'url': normalizeUrl(settings.serverUrl),
      'key': settings.serverApiKey.trim(),
      'workspace': settings.syncWorkspaceId.trim(),
      'secret': settings.syncWorkspaceSecret.trim(),
    };
    final b64 = base64UrlEncode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
    return '$configPrefix$b64';
  }

  static Map<String, String>? decodeServerConfig(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    try {
      String jsonText;
      if (trimmed.startsWith(configPrefix)) {
        final b64 = trimmed.substring(configPrefix.length).trim();
        if (b64.isEmpty) return null;
        jsonText = utf8.decode(base64Url.decode(base64Url.normalize(b64)));
      } else {
        jsonText = trimmed;
      }

      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);

      final url = (map['url'] ?? map['serverUrl'] ?? '').toString().trim();
      final key = (map['key'] ?? map['apiKey'] ?? map['serverApiKey'] ?? '')
          .toString()
          .trim();
      final workspace =
          (map['workspace'] ?? map['workspaceId'] ?? map['syncWorkspaceId'] ?? '')
              .toString()
              .trim();
      final secret =
          (map['secret'] ?? map['workspaceSecret'] ?? map['syncWorkspaceSecret'] ?? '')
              .toString()
              .trim();

      if (url.isEmpty && workspace.isEmpty && secret.isEmpty) return null;
      return {
        'url': normalizeUrl(url),
        'key': key,
        'workspace': workspace,
        'secret': secret,
      };
    } catch (_) {
      return null;
    }
  }

  // ---- Internal Helpers ----

  static Map<String, dynamic> _buildSyncData(SmenaStore store) {
    final data = store.toJson();
    final rawSettings = data['settings'];
    if (rawSettings is Map) {
      final cleanSettings = Map<String, dynamic>.from(rawSettings);
      // Keep device-local sync credentials & version metadata off the server blob.
      cleanSettings.remove('serverUrl');
      cleanSettings.remove('serverApiKey');
      cleanSettings.remove('syncWorkspaceId');
      cleanSettings.remove('syncWorkspaceSecret');
      cleanSettings.remove('autoSyncEnabled');
      cleanSettings.remove('lastSyncedAt');
      cleanSettings.remove('lastSyncedVersion');
      data['settings'] = cleanSettings;
    }
    return data;
  }

  static Future<void> _applyRemoteData(
    SmenaStore store,
    Map<String, dynamic> remoteData,
    int remoteVersion,
    DateTime remoteUpdatedAt,
  ) async {
    final local = store.settings;
    final merged = Map<String, dynamic>.from(remoteData);
    final rawSettings = merged['settings'];
    final settingsMap = rawSettings is Map
        ? Map<String, dynamic>.from(rawSettings)
        : local.toJson();

    settingsMap['serverUrl'] = local.serverUrl;
    settingsMap['serverApiKey'] = local.serverApiKey;
    settingsMap['syncWorkspaceId'] = local.syncWorkspaceId;
    settingsMap['syncWorkspaceSecret'] = local.syncWorkspaceSecret;
    settingsMap['autoSyncEnabled'] = local.autoSyncEnabled;
    settingsMap['lastSyncedVersion'] = remoteVersion;
    settingsMap['lastSyncedAt'] = remoteUpdatedAt.toUtc().toIso8601String();
    settingsMap.putIfAbsent(
      'widgetShowSharedSchedules',
      () => local.widgetShowSharedSchedules,
    );
    settingsMap.putIfAbsent(
      'widgetBackgroundOpacity',
      () => local.widgetBackgroundOpacity,
    );
    merged['settings'] = settingsMap;

    store.loadFromJson(
      merged,
      persist: true,
      clearUndo: false,
      notifyDataChanged: false,
    );
    await store.updateSyncMetadata(
      version: remoteVersion,
      syncedAt: remoteUpdatedAt,
    );
  }

  static Future<_WorkspaceFetch> _getWorkspace(
    AppSettings settings, {
    int? sinceVersion,
    required Duration timeout,
  }) async {
    final base = normalizeUrl(settings.serverUrl);
    final workspace = Uri.encodeComponent(settings.syncWorkspaceId.trim());
    final query = sinceVersion != null ? '?sinceVersion=$sinceVersion' : '';

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$base/api/v1/sync/$workspace$query');
      final req = await client.getUrl(uri).timeout(timeout);
      _applyAuthHeaders(req, settings, includeWorkspaceSecret: true);
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');

      final resp = await req.close().timeout(timeout);
      if (resp.statusCode == 304) {
        return const _WorkspaceFetch(status: ServerSyncStatus.upToDate);
      }

      final body = await _readResponseText(resp).timeout(timeout);
      final map = _tryDecodeMap(body);

      if (resp.statusCode == 404) {
        return _WorkspaceFetch(
          status: ServerSyncStatus.notFound,
          message: _extractError(body),
        );
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return _WorkspaceFetch(
          status: ServerSyncStatus.unauthorized,
          message: _extractError(body),
        );
      }
      if (resp.statusCode != 200) {
        return _WorkspaceFetch(
          status: ServerSyncStatus.error,
          message: 'HTTP ${resp.statusCode}: ${_extractError(body)}',
        );
      }

      final dataRaw = map?['data'];
      final data = dataRaw is Map ? Map<String, dynamic>.from(dataRaw) : null;
      return _WorkspaceFetch(
        status: ServerSyncStatus.ok,
        version: (map?['version'] as num?)?.toInt(),
        updatedAt: _parseDate(map?['updatedAt']),
        data: data,
      );
    } catch (e) {
      return _WorkspaceFetch(
        status: ServerSyncStatus.error,
        message: e.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  static void _applyAuthHeaders(
    HttpClientRequest req,
    AppSettings settings, {
    required bool includeWorkspaceSecret,
  }) {
    if (settings.serverApiKey.trim().isNotEmpty) {
      req.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${settings.serverApiKey.trim()}',
      );
    }
    if (includeWorkspaceSecret) {
      req.headers.set(
        'X-Workspace-Secret',
        settings.syncWorkspaceSecret.trim(),
      );
    }
  }

  static Future<String> _readResponseText(HttpClientResponse resp) async {
    final chunks = <int>[];
    await for (final chunk in resp) {
      chunks.addAll(chunk);
    }
    if (chunks.isEmpty) return '';
    // HttpClient automatically decompresses gzip unless autoUncompress is false,
    // so check gzip magic bytes as a safe fallback.
    final isGzipMagic =
        chunks.length >= 2 && chunks[0] == 0x1F && chunks[1] == 0x8B;
    final bytes = isGzipMagic ? gzip.decode(chunks) : chunks;
    return utf8.decode(bytes, allowMalformed: true);
  }

  static Map<String, dynamic>? _tryDecodeMap(String text) {
    if (text.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  static String _extractError(String body) {
    final map = _tryDecodeMap(body);
    if (map != null && map['error'] != null) {
      return map['error'].toString();
    }
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 'Unknown error';
    return trimmed.length > 180 ? '${trimmed.substring(0, 180)}...' : trimmed;
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    return null;
  }
}

class _WorkspaceFetch {
  const _WorkspaceFetch({
    required this.status,
    this.version,
    this.updatedAt,
    this.data,
    this.message,
  });

  final ServerSyncStatus status;
  final int? version;
  final DateTime? updatedAt;
  final Map<String, dynamic>? data;
  final String? message;

  ServerSyncResult toSyncResult() => ServerSyncResult(
        status: status,
        version: version,
        updatedAt: updatedAt,
        serverVersion: version,
        message: message,
      );
}
