/// Guided photo capture: take or import a photo, fix its location, hash it
/// and append it to the loss's ledger.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../data/repository.dart';
import '../domain/enums.dart';
import '../domain/models.dart';
import '../engine/evidence_ledger.dart';
import 'location_service.dart';
import 'storage.dart';

class EvidenceService {
  EvidenceService({
    required this.repository,
    required this.storage,
    required this.location,
    ImagePicker? picker,
    DateTime Function()? now,
    @visibleForTesting bool? cameraAvailable,
  }) : _picker = picker ?? ImagePicker(),
       _now = now ?? DateTime.now,
       _cameraOverride = cameraAvailable;

  final GamelossRepository repository;
  final StorageLocations storage;
  final LocationService location;
  final ImagePicker _picker;
  final DateTime Function() _now;
  final bool? _cameraOverride;

  /// Whether this device can take a photo directly.
  bool get canUseCamera {
    if (_cameraOverride != null) return _cameraOverride;
    if (kIsWeb) return false;
    if (!(Platform.isAndroid || Platform.isIOS)) return false;
    return _picker.supportsImageSource(ImageSource.camera);
  }

  /// Opens the camera (or a file picker when [fromLibrary]) and records the
  /// photo. Returns null when the user cancels.
  Future<Evidence?> capture({
    required Loss loss,
    required String step,
    bool fromLibrary = false,
    String? note,
  }) async {
    // Start the GPS fix while the camera is open so it is ready when the
    // shutter is pressed.
    final fixFuture = location.currentFix();
    final XFile? picked = await _picker.pickImage(
      source: fromLibrary ? ImageSource.gallery : ImageSource.camera,
      requestFullMetadata: true,
    );
    if (picked == null) return null;
    final capturedAt = _now();
    final fix = await fixFuture;
    return record(
      loss: loss,
      step: step,
      sourceFile: File(picked.path),
      originalName: picked.name,
      capturedAt: capturedAt,
      fix: fix,
      source: fromLibrary ? EvidenceSource.library : EvidenceSource.camera,
      note: note,
    );
  }

  /// Copies [sourceFile] into the evidence store, hashes the stored copy
  /// and appends a ledger entry.
  Future<Evidence> record({
    required Loss loss,
    required String step,
    required File sourceFile,
    required DateTime capturedAt,
    required GpsFix fix,
    required EvidenceSource source,
    String? originalName,
    String? note,
  }) async {
    final dir = storage.lossEvidenceDir(loss.id!);
    await dir.create(recursive: true);
    var ext = p.extension(originalName ?? sourceFile.path).toLowerCase();
    if (ext.isEmpty) ext = '.jpg';
    final stamp = capturedAt
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp(r'[-:]'), '')
        .replaceAll('.', '_');
    final name = '${stamp}_$step$ext';
    final dest = File(p.join(dir.path, name));
    await sourceFile.copy(dest.path);
    final hash = await sha256OfFile(dest);
    final size = await dest.length();
    final relative = p.join('${loss.id}', name);
    final noteText = [
      if (fix.isLastKnown) 'GPS: last known position, not a fresh fix.',
      if (!fix.ok && fix.error != null) 'GPS: ${fix.error}',
      if (note != null && note.trim().isNotEmpty) note.trim(),
    ].join(' ');
    return repository.appendEvidence(
      lossId: loss.id!,
      step: step,
      filePath: relative,
      sha256: hash,
      sizeBytes: size,
      capturedAt: capturedAt,
      latitude: fix.latitude,
      longitude: fix.longitude,
      accuracyM: fix.accuracyM,
      altitudeM: fix.altitudeM,
      source: source.id,
      note: noteText.isEmpty ? null : noteText,
    );
  }

  Future<LedgerCheck> verify(List<Evidence> entries) =>
      verifyLedger(entries, (e) async => storage.evidenceFile(e.filePath));
}
