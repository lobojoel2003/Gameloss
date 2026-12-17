/// All reads and writes go through here. Every write bumps [changes] so
/// screens can reload.
library;

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../domain/models.dart';
import '../engine/evidence_ledger.dart';

/// Counter that changes after every write.
class ChangeSignal extends ChangeNotifier {
  int _revision = 0;
  int get revision => _revision;
  void bump() {
    _revision++;
    notifyListeners();
  }
}

class GamelossRepository {
  GamelossRepository(this.db);

  final Database db;
  final ChangeSignal changes = ChangeSignal();

  Future<void> close() => db.close();

  // ---------------------------------------------------------------- profile

  Future<RanchProfile> profile() async {
    final rows = await db.query('ranch_profile', where: 'id = 1');
    return rows.isEmpty
        ? const RanchProfile()
        : RanchProfile.fromMap(rows.first);
  }

  Future<void> saveProfile(RanchProfile p) async {
    await db.insert(
      'ranch_profile',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    changes.bump();
  }

  // ---------------------------------------------------------------- contacts

  Future<List<AgencyContact>> contacts({String? stateCode}) async {
    final rows = await db.query(
      'agency_contacts',
      where: stateCode == null ? null : 'state_code = ?',
      whereArgs: stateCode == null ? null : [stateCode],
      orderBy: 'state_code, name',
    );
    return rows.map(AgencyContact.fromMap).toList();
  }

  Future<int> saveContact(AgencyContact c) async {
    final id = await _upsert('agency_contacts', c.toMap());
    changes.bump();
    return id;
  }

  Future<void> deleteContact(int id) async {
    await db.delete('agency_contacts', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  // ---------------------------------------------------------------- herds

  Future<List<Herd>> herds({bool includeArchived = false}) async {
    final rows = await db.query(
      'herds',
      where: includeArchived ? null : 'archived = 0',
      orderBy: 'season_year DESC, name',
    );
    return rows.map(Herd.fromMap).toList();
  }

  Future<Herd?> herd(int id) async {
    final rows = await db.query('herds', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Herd.fromMap(rows.first);
  }

  Future<int> saveHerd(Herd h) async {
    final id = await _upsert('herds', h.toMap());
    changes.bump();
    return id;
  }

  Future<void> deleteHerd(int id) async {
    await db.delete('herds', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  Future<List<HerdCount>> counts(int herdId) async {
    final rows = await db.query(
      'herd_counts',
      where: 'herd_id = ?',
      whereArgs: [herdId],
      orderBy: 'counted_on',
    );
    return rows.map(HerdCount.fromMap).toList();
  }

  Future<int> saveCount(HerdCount c) async {
    final id = await _upsert('herd_counts', c.toMap());
    changes.bump();
    return id;
  }

  Future<void> deleteCount(int id) async {
    await db.delete('herd_counts', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  // ---------------------------------------------------------------- losses

  Future<List<Loss>> losses() async {
    final rows = await db.query('losses', orderBy: 'discovered_at DESC');
    return rows.map(Loss.fromMap).toList();
  }

  Future<List<Loss>> lossesForHerd(int herdId) async {
    final rows = await db.query(
      'losses',
      where: 'herd_id = ?',
      whereArgs: [herdId],
      orderBy: 'discovered_at',
    );
    return rows.map(Loss.fromMap).toList();
  }

  Future<Loss?> loss(int id) async {
    final rows = await db.query('losses', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Loss.fromMap(rows.first);
  }

  Future<int> saveLoss(Loss l) async {
    final id = await _upsert('losses', l.toMap());
    changes.bump();
    return id;
  }

  /// Deletes a loss and its timeline, worksheet and ledger rows. The caller
  /// removes the photo files.
  Future<void> deleteLoss(int id) async {
    await db.delete('losses', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  // ---------------------------------------------------------------- events

  Future<List<LossEvent>> events(int lossId) async {
    final rows = await db.query(
      'events',
      where: 'loss_id = ?',
      whereArgs: [lossId],
      orderBy: 'occurred_at, id',
    );
    return rows.map(LossEvent.fromMap).toList();
  }

  Future<Map<int, List<LossEvent>>> allEvents() async {
    final rows = await db.query('events', orderBy: 'occurred_at, id');
    final out = <int, List<LossEvent>>{};
    for (final r in rows) {
      final e = LossEvent.fromMap(r);
      out.putIfAbsent(e.lossId, () => []).add(e);
    }
    return out;
  }

  Future<int> saveEvent(LossEvent e) async {
    final id = await _upsert('events', e.toMap());
    changes.bump();
    return id;
  }

  Future<void> deleteEvent(int id) async {
    await db.delete('events', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  // ---------------------------------------------------------------- evidence

  Future<List<Evidence>> evidence(int lossId) async {
    final rows = await db.query(
      'evidence',
      where: 'loss_id = ?',
      whereArgs: [lossId],
      orderBy: 'seq',
    );
    return rows.map(Evidence.fromMap).toList();
  }

  Future<Map<int, int>> evidenceCounts() async {
    final rows = await db.rawQuery(
      'SELECT loss_id, COUNT(*) AS n FROM evidence '
      'WHERE retracted_at IS NULL GROUP BY loss_id',
    );
    return {for (final r in rows) r['loss_id'] as int: r['n'] as int};
  }

  /// Appends a ledger entry inside a transaction so two captures can never
  /// get the same sequence number or link to the same parent.
  Future<Evidence> appendEvidence({
    required int lossId,
    required String step,
    required String filePath,
    required String sha256,
    required int sizeBytes,
    required DateTime capturedAt,
    double? latitude,
    double? longitude,
    double? accuracyM,
    double? altitudeM,
    required String source,
    String? note,
  }) async {
    final entry = await db.transaction((txn) async {
      final last = await txn.query(
        'evidence',
        columns: ['seq', 'entry_hash'],
        where: 'loss_id = ?',
        whereArgs: [lossId],
        orderBy: 'seq DESC',
        limit: 1,
      );
      final seq = last.isEmpty ? 1 : (last.first['seq'] as int) + 1;
      final prev = last.isEmpty
          ? genesisHash
          : last.first['entry_hash'] as String;
      final fields = LedgerFields(
        lossId: lossId,
        seq: seq,
        step: step,
        sha256: sha256,
        sizeBytes: sizeBytes,
        capturedAt: capturedAt,
        latitude: latitude,
        longitude: longitude,
        accuracyM: accuracyM,
        source: source,
        prevHash: prev,
      );
      final map = <String, Object?>{
        'loss_id': lossId,
        'seq': seq,
        'step': step,
        'file_path': filePath,
        'sha256': sha256,
        'size_bytes': sizeBytes,
        'captured_at': capturedAt.toUtc().toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': accuracyM,
        'altitude_m': altitudeM,
        'source': source,
        'note': note,
        'prev_hash': prev,
        'entry_hash': fields.entryHash(),
      };
      final id = await txn.insert('evidence', map);
      return Evidence.fromMap({...map, 'id': id});
    });
    changes.bump();
    return entry;
  }

  /// Notes are not part of the hash, so they can be edited freely.
  Future<void> updateEvidenceNote(int id, String? note) async {
    await db.update(
      'evidence',
      {'note': (note == null || note.trim().isEmpty) ? null : note.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.bump();
  }

  /// Evidence is never deleted, only retracted, so the chain stays whole.
  Future<void> retractEvidence(int id, String reason, DateTime at) async {
    await db.update(
      'evidence',
      {'retracted_at': at.toUtc().toIso8601String(), 'retract_reason': reason},
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.bump();
  }

  // ---------------------------------------------------------------- worksheet

  Future<List<WorksheetLine>> lines(int lossId) async {
    final rows = await db.query(
      'worksheet_lines',
      where: 'loss_id = ?',
      whereArgs: [lossId],
      orderBy: 'sort_order, id',
    );
    return rows.map(WorksheetLine.fromMap).toList();
  }

  Future<int> saveLine(WorksheetLine l) async {
    final id = await _upsert('worksheet_lines', l.toMap());
    changes.bump();
    return id;
  }

  Future<void> deleteLine(int id) async {
    await db.delete('worksheet_lines', where: 'id = ?', whereArgs: [id]);
    changes.bump();
  }

  // ---------------------------------------------------------------- helpers

  Future<int> _upsert(String table, Map<String, Object?> map) async {
    final id = map['id'] as int?;
    if (id == null) {
      final copy = Map<String, Object?>.of(map)..remove('id');
      return db.insert(table, copy);
    }
    await db.update(table, map, where: 'id = ?', whereArgs: [id]);
    return id;
  }
}
