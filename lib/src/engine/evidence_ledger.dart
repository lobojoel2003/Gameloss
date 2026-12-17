/// Tamper-evident evidence ledger.
///
/// Each photo's bytes are hashed with SHA-256 when it is captured. The
/// ledger entry hash covers that file hash, the capture time, the GPS fix,
/// the guided step and the previous entry's hash, so the entries form a
/// chain: changing a photo, a time stamp or a location, or deleting an
/// entry, breaks every hash after it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../domain/models.dart';

/// The hash that starts every loss's chain.
const genesisHash =
    '0000000000000000000000000000000000000000000000000000000000000000';

/// Fields covered by an entry hash.
class LedgerFields {
  const LedgerFields({
    required this.lossId,
    required this.seq,
    required this.step,
    required this.sha256,
    required this.sizeBytes,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.accuracyM,
    required this.source,
    required this.prevHash,
  });

  final int lossId;
  final int seq;
  final String step;
  final String sha256;
  final int sizeBytes;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;
  final double? accuracyM;
  final String source;
  final String prevHash;

  factory LedgerFields.of(Evidence e) => LedgerFields(
    lossId: e.lossId,
    seq: e.seq,
    step: e.step,
    sha256: e.sha256,
    sizeBytes: e.sizeBytes,
    capturedAt: e.capturedAt,
    latitude: e.latitude,
    longitude: e.longitude,
    accuracyM: e.accuracyM,
    source: e.source.id,
    prevHash: e.prevHash,
  );

  /// The canonical string that is hashed. Documented in the packet's
  /// VERIFY.txt so anyone can recompute it.
  String canonical() {
    String n(double? v) => v == null ? '' : v.toStringAsFixed(6);
    return [
      'gameloss-evidence-v1',
      '$lossId',
      '$seq',
      step,
      sha256,
      '$sizeBytes',
      capturedAt.toUtc().toIso8601String(),
      n(latitude),
      n(longitude),
      accuracyM == null ? '' : accuracyM!.toStringAsFixed(1),
      source,
      prevHash,
    ].join('|');
  }

  String entryHash() => sha256Hex(utf8.encode(canonical()));
}

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// SHA-256 of a file, streamed so large photos never sit in memory twice.
Future<String> sha256OfFile(File file) async {
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString();
}

/// The result of re-checking a ledger.
class LedgerCheck {
  const LedgerCheck({required this.checked, required this.problems});

  final int checked;

  /// Human-readable problems; empty when the whole chain verifies.
  final List<String> problems;

  bool get ok => problems.isEmpty;
}

/// Re-hashes every file and every entry.
///
/// [readFile] returns the file for an entry, so tests can supply fakes.
Future<LedgerCheck> verifyLedger(
  List<Evidence> entries,
  Future<File?> Function(Evidence e) readFile,
) async {
  final sorted = [...entries]..sort((a, b) => a.seq.compareTo(b.seq));
  final problems = <String>[];
  var prev = genesisHash;
  var expectedSeq = 1;
  for (final e in sorted) {
    if (e.seq != expectedSeq) {
      problems.add(
        'Entry ${e.seq}: expected entry $expectedSeq here; an entry is missing.',
      );
      expectedSeq = e.seq;
    }
    expectedSeq++;
    if (e.prevHash != prev) {
      problems.add('Entry ${e.seq}: does not link to the entry before it.');
    }
    final recomputed = LedgerFields.of(e).entryHash();
    if (recomputed != e.entryHash) {
      problems.add(
        'Entry ${e.seq}: its time, place or file record was changed.',
      );
    }
    final file = await readFile(e);
    if (file == null || !await file.exists()) {
      problems.add('Entry ${e.seq}: the photo file is missing.');
    } else {
      final h = await sha256OfFile(file);
      if (h != e.sha256) {
        problems.add('Entry ${e.seq}: the photo was altered after capture.');
      }
    }
    prev = e.entryHash;
  }
  return LedgerCheck(checked: sorted.length, problems: problems);
}

/// The latest entry hash, which fingerprints the whole ledger.
String ledgerHead(List<Evidence> entries) {
  if (entries.isEmpty) return genesisHash;
  final sorted = [...entries]..sort((a, b) => a.seq.compareTo(b.seq));
  return sorted.last.entryHash;
}
