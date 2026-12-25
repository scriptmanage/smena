import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

abstract class StorageService {
  Future<Map<String, dynamic>?> readState();
  Future<void> writeState(Map<String, dynamic> data);
  Future<void> clear();
}

class FileStorageService implements StorageService {
  FileStorageService({this.fileName = 'smena_data.json'});

  final String fileName;

  Future<File> _resolveFile() async {
    final dir = await getApplicationDocumentsDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  @override
  Future<Map<String, dynamic>?> readState() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return null;
      final content = await file.readAsString();
      if (content.trim().isEmpty) return null;
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeState(Map<String, dynamic> data) async {
    final file = await _resolveFile();
    final tmpFile = File('${file.path}.tmp');
    final encoded = jsonEncode(data);
    await tmpFile.writeAsString(encoded, flush: true);
    try {
      await tmpFile.rename(file.path);
    } on FileSystemException {
      // Fallback for filesystems where rename cannot overwrite an existing file.
      await file.writeAsString(encoded, flush: true);
      if (await tmpFile.exists()) {
        await tmpFile.delete();
      }
    }
  }

  @override
  Future<void> clear() async {
    final file = await _resolveFile();
    if (await file.exists()) {
      await file.delete();
    }
    final tmpFile = File('${file.path}.tmp');
    if (await tmpFile.exists()) {
      await tmpFile.delete();
    }
  }
}

class InMemoryStorageService implements StorageService {
  Map<String, dynamic>? _snapshot;

  @override
  Future<Map<String, dynamic>?> readState() async {
    if (_snapshot == null) return null;
    return Map<String, dynamic>.from(
      jsonDecode(jsonEncode(_snapshot)) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> writeState(Map<String, dynamic> data) async {
    _snapshot = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(data)) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> clear() async {
    _snapshot = null;
  }
}
