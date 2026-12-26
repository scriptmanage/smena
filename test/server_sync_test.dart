import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/models/models.dart';
import 'package:smena/services/services.dart';
import 'package:smena/state/smena_store.dart';

class _MockWorkspace {
  _MockWorkspace({
    required this.secret,
    required this.version,
    required this.updatedAt,
    required this.data,
  });

  final String secret;
  int version;
  String updatedAt;
  Map<String, dynamic> data;
}

class _MockShared {
  _MockShared({
    required this.secret,
    required this.ownerName,
    required this.updatedAt,
    required this.data,
  });

  final String secret;
  String ownerName;
  String updatedAt;
  Map<String, dynamic> data;
}

void main() {
  late HttpServer server;
  late String baseUrl;
  const apiKey = 'test-bearer-key-123';
  final workspaces = <String, _MockWorkspace>{};
  final shared = <String, _MockShared>{};

  Future<Map<String, dynamic>> readJsonBody(HttpRequest req) async {
    final raw = await req.fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
    final enc = req.headers.value('content-encoding') ?? '';
    final bytes = enc.contains('gzip') ? gzip.decode(raw) : raw;
    return Map<String, dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);
  }

  Future<void> writeJson(HttpRequest req, int status, Map<String, dynamic> body) async {
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.json;
    final bytes = utf8.encode(jsonEncode(body));
    final accept = req.headers.value(HttpHeaders.acceptEncodingHeader) ?? '';
    if (accept.contains('gzip')) {
      req.response.headers.set('Content-Encoding', 'gzip');
      req.response.add(gzip.encode(bytes));
    } else {
      req.response.add(bytes);
    }
    await req.response.close();
  }

  bool checkBearer(HttpRequest req) {
    return req.headers.value(HttpHeaders.authorizationHeader) == 'Bearer $apiKey';
  }

  setUp(() async {
    workspaces.clear();
    shared.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';

    server.listen((req) async {
      final path = req.uri.path;
      if (path == '/api/v1/health' && req.method == 'GET') {
        await writeJson(req, 200, {
          'ok': true,
          'app': 'smena-sync',
          'version': '1.1.0',
          'authRequired': true,
        });
        return;
      }

      if (!checkBearer(req)) {
        await writeJson(req, 401, {'error': 'unauthorized'});
        return;
      }

      if (path.startsWith('/api/v1/sync/')) {
        final wsId = path.substring('/api/v1/sync/'.length);
        final secret = req.headers.value('x-workspace-secret') ?? '';

        if (req.method == 'GET') {
          final ws = workspaces[wsId];
          if (ws == null) {
            await writeJson(req, 404, {'error': 'workspace_not_found'});
            return;
          }
          if (ws.secret != secret) {
            await writeJson(req, 401, {'error': 'invalid_workspace_secret'});
            return;
          }
          final since = req.uri.queryParameters['sinceVersion'];
          if (since != null && int.tryParse(since) == ws.version) {
            req.response.statusCode = 304;
            await req.response.close();
            return;
          }
          await writeJson(req, 200, {
            'version': ws.version,
            'updatedAt': ws.updatedAt,
            'checksum': 'abc123',
            'data': ws.data,
          });
          return;
        }

        if (req.method == 'PUT') {
          final body = await readJsonBody(req);
          final data = Map<String, dynamic>.from(body['data'] as Map);
          final force = body['force'] == true;
          final baseVersion = body['baseVersion'];
          final nowIso = DateTime.now().toUtc().toIso8601String();
          final existing = workspaces[wsId];
          if (existing == null) {
            workspaces[wsId] = _MockWorkspace(
              secret: secret,
              version: 1,
              updatedAt: nowIso,
              data: data,
            );
            await writeJson(req, 200, {
              'ok': true,
              'version': 1,
              'updatedAt': nowIso,
              'checksum': 'v1',
            });
            return;
          }
          if (existing.secret != secret) {
            await writeJson(req, 401, {'error': 'invalid_workspace_secret'});
            return;
          }
          if (baseVersion != null && !force && (baseVersion as num).toInt() != existing.version) {
            await writeJson(req, 409, {
              'error': 'version_conflict',
              'serverVersion': existing.version,
              'updatedAt': existing.updatedAt,
            });
            return;
          }
          existing.version += 1;
          existing.updatedAt = nowIso;
          existing.data = data;
          await writeJson(req, 200, {
            'ok': true,
            'version': existing.version,
            'updatedAt': nowIso,
            'checksum': 'v${existing.version}',
          });
          return;
        }
      }

      if (path.startsWith('/api/v1/shared/')) {
        final codeId = path.substring('/api/v1/shared/'.length);
        if (req.method == 'PUT') {
          final secret = req.headers.value('x-share-secret') ?? '';
          final body = await readJsonBody(req);
          final nowIso = DateTime.now().toUtc().toIso8601String();
          final existing = shared[codeId];
          if (existing != null && existing.secret != secret) {
            await writeJson(req, 401, {'error': 'invalid_share_secret'});
            return;
          }
          shared[codeId] = _MockShared(
            secret: secret,
            ownerName: body['ownerName']?.toString() ?? '',
            updatedAt: nowIso,
            data: body,
          );
          await writeJson(req, 200, {'ok': true, 'updatedAt': nowIso});
          return;
        }
        if (req.method == 'GET') {
          final item = shared[codeId];
          if (item == null) {
            await writeJson(req, 404, {'error': 'not_found'});
            return;
          }
          await writeJson(req, 200, {
            'codeId': codeId,
            'ownerName': item.ownerName,
            'updatedAt': item.updatedAt,
            'data': item.data,
          });
          return;
        }
      }

      await writeJson(req, 404, {'error': 'not_found'});
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  SmenaStore configuredStore({bool seedDemo = true}) {
    final store = SmenaStore.inMemory(seedDemo: seedDemo);
    store.updateSettings(
      store.settings.copyWith(
        serverUrl: baseUrl,
        serverApiKey: apiKey,
        syncWorkspaceId: 'family-ws',
        syncWorkspaceSecret: 'super-secret-1',
        autoSyncEnabled: true,
      ),
    );
    return store;
  }

  test('normalizeUrl and SMENA_SRV1 config encode/decode roundtrip', () {
    expect(ServerSyncService.normalizeUrl('example.com:8420/'), 'http://example.com:8420');
    expect(ServerSyncService.normalizeUrl('https://sync.smena.dev///'), 'https://sync.smena.dev');

    final store = configuredStore(seedDemo: false);
    final encoded = ServerSyncService.encodeServerConfig(store.settings);
    expect(encoded.startsWith('SMENA_SRV1:'), isTrue);

    final decoded = ServerSyncService.decodeServerConfig(encoded);
    expect(decoded, isNotNull);
    expect(decoded!['url'], baseUrl);
    expect(decoded['key'], apiKey);
    expect(decoded['workspace'], 'family-ws');
    expect(decoded['secret'], 'super-secret-1');
  });

  test('testConnection checks health endpoint', () async {
    final health = await ServerSyncService.testConnection(baseUrl, apiKey: apiKey);
    expect(health.ok, isTrue);
    expect(health.version, '1.1.0');
    expect(health.authRequired, isTrue);
  });

  test('push, pull (preserving local creds), conflict 409, force overwrite, and syncNow', () async {
    final storeA = configuredStore(seedDemo: true);
    // Initial syncNow on empty server (404) -> pushes v1
    final sync1 = await ServerSyncService.syncNow(storeA);
    expect(sync1.status, ServerSyncStatus.ok);
    expect(sync1.version, 1);
    expect(storeA.settings.lastSyncedVersion, 1);

    // Stripped sync credentials from server payload
    final storedSettings = workspaces['family-ws']!.data['settings'] as Map;
    expect(storedSettings['serverApiKey'] ?? '', isEmpty);
    expect(storedSettings['syncWorkspaceSecret'] ?? '', isEmpty);

    // Second syncNow with no changes -> 304 upToDate
    final sync2 = await ServerSyncService.syncNow(storeA);
    expect(sync2.status, ServerSyncStatus.upToDate);

    // Pull onto fresh device B -> receives shifts & preserves B's local sync creds
    final storeB = configuredStore(seedDemo: false);
    final pullB = await ServerSyncService.pullFromServer(storeB);
    expect(pullB.status, ServerSyncStatus.ok);
    expect(pullB.version, 1);
    expect(storeB.shiftEntries.length, storeA.shiftEntries.length);
    expect(storeB.settings.serverUrl, baseUrl);
    expect(storeB.settings.serverApiKey, apiKey);
    expect(storeB.settings.syncWorkspaceSecret, 'super-secret-1');
    expect(storeB.settings.lastSyncedVersion, 1);

    // Push from A with wrong baseVersion -> 409 conflict
    final conflict = await ServerSyncService.pushToServer(storeA, baseVersion: 99);
    expect(conflict.status, ServerSyncStatus.conflict);
    expect(conflict.serverVersion, 1);

    // Mutate A and force push -> v2
    storeA.addShiftEntry(
      ShiftEntry(
        id: 'new_sync_shift',
        dateKey: '2027-02-14',
        templateId: DefaultSeed.dayTemplateId,
        jobId: DefaultSeed.defaultJobId,
        createdAt: DateTime.utc(2027, 2, 14),
      ),
    );
    final forced = await ServerSyncService.pushToServer(storeA, force: true);
    expect(forced.status, ServerSyncStatus.ok);
    expect(forced.version, 2);

    // Sync B -> pulls v2 cleanly
    final syncB = await ServerSyncService.syncNow(storeB);
    expect(syncB.status, ServerSyncStatus.ok);
    expect(syncB.version, 2);
    expect(storeB.shiftsForDate('2027-02-14').length, 1);

    // Wrong API key -> unauthorized
    final badStore = SmenaStore.inMemory(seedDemo: false);
    badStore.updateSettings(
      badStore.settings.copyWith(
        serverUrl: baseUrl,
        serverApiKey: 'wrong-key',
        syncWorkspaceId: 'family-ws',
        syncWorkspaceSecret: 'super-secret-1',
      ),
    );
    final unauth = await ServerSyncService.pullFromServer(badStore);
    expect(unauth.status, ServerSyncStatus.unauthorized);
  });

  test('shared schedule PUT and GET roundtrip', () async {
    final store = configuredStore(seedDemo: false);
    final schedule = SharedSchedule(
      id: 'shr_srv',
      ownerName: 'Мария',
      avatarColorValue: 0xFF00BCD4,
      isVisible: true,
      importedAt: DateTime.utc(2026, 12, 26),
      entries: const [
        SharedScheduleEntry(
          dateKey: '2027-01-10',
          label: 'Д',
          colorValue: 0xFF00BCD4,
          startMinutes: 8 * 60,
          endMinutes: 20 * 60,
        ),
      ],
    );

    final pushed = await ServerSyncService.pushSharedSchedule(
      store.settings,
      'maria-2027',
      'share-secret-42',
      schedule,
    );
    expect(pushed, isTrue);

    final pulled = await ServerSyncService.pullSharedSchedule(
      store.settings,
      'maria-2027',
    );
    expect(pulled, isNotNull);
    expect(pulled!.ownerName, 'Мария');
    expect(pulled.entries.length, 1);
    expect(pulled.entries.single.dateKey, '2027-01-10');
  });
}
