import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/evidence.dart';

/// Offline cache: last-known JSON payloads plus an evidence metadata mirror.
///
/// Every method degrades gracefully — if the database cannot be opened (e.g. a
/// headless test environment) reads return null/empty and writes become no-ops, so
/// the app keeps running while remaining honest that nothing was persisted.
class LocalCache {
  LocalCache();

  Database? _db;
  bool _initFailed = false;

  Future<Database?> _database() async {
    if (_db != null) return _db;
    if (_initFailed) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final path = p.join(dir.path, 'nirvika_cache.db');
      _db = await openDatabase(
        path,
        version: 1,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE kv_cache (key TEXT PRIMARY KEY, value TEXT, updated_at INTEGER)',
          );
          await db.execute(
            'CREATE TABLE evidence_meta ('
            'id TEXT PRIMARY KEY, incident_id TEXT, type TEXT, '
            'upload_status TEXT, payload TEXT, updated_at INTEGER)',
          );
        },
      );
      return _db;
    } catch (e) {
      debugPrint('LocalCache unavailable: $e');
      _initFailed = true;
      return null;
    }
  }

  Future<void> putJson(String key, Object? value) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert(
        'kv_cache',
        {
          'key': key,
          'value': jsonEncode(value),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('LocalCache.putJson failed: $e');
    }
  }

  Future<Map<String, dynamic>?> getJson(String key) async {
    final db = await _database();
    if (db == null) return null;
    try {
      final rows = await db.query('kv_cache', where: 'key = ?', whereArgs: [key], limit: 1);
      if (rows.isEmpty) return null;
      final raw = rows.first['value'] as String?;
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e) {
      debugPrint('LocalCache.getJson failed: $e');
      return null;
    }
  }

  Future<void> putEvidence(EvidenceItem item) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert(
        'evidence_meta',
        {
          'id': item.id,
          'incident_id': item.incidentId,
          'type': item.type,
          'upload_status': item.uploadStatus,
          'payload': jsonEncode({
            'id': item.id,
            'incidentId': item.incidentId,
            'type': item.type,
            'mimeType': item.mimeType,
            'sizeBytes': item.sizeBytes,
            'durationSeconds': item.durationSeconds,
            'capturedAt': item.capturedAt,
            'latitude': item.latitude,
            'longitude': item.longitude,
            'uploadStatus': item.uploadStatus,
            'createdAt': item.createdAt,
          }),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('LocalCache.putEvidence failed: $e');
    }
  }

  Future<List<EvidenceItem>> listEvidence() async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query('evidence_meta', orderBy: 'updated_at DESC');
      return [
        for (final row in rows)
          if (row['payload'] is String)
            EvidenceItem.fromJson(
              jsonDecode(row['payload'] as String) as Map<String, dynamic>,
            ),
      ];
    } catch (e) {
      debugPrint('LocalCache.listEvidence failed: $e');
      return const [];
    }
  }

  Future<void> deleteEvidence(String id) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete('evidence_meta', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('LocalCache.deleteEvidence failed: $e');
    }
  }

  Future<void> clear() async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete('kv_cache');
      await db.delete('evidence_meta');
    } catch (e) {
      debugPrint('LocalCache.clear failed: $e');
    }
  }
}
