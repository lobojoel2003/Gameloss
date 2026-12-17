/// Where Gameloss keeps its database, photos and packets.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

class StorageLocations {
  StorageLocations(this.root);

  /// The app's private documents folder.
  final Directory root;

  Directory get evidenceDir => Directory(p.join(root.path, 'evidence'));
  Directory get packetsDir => Directory(p.join(root.path, 'packets'));
  String get databasePath => p.join(root.path, 'gameloss.db');

  Future<void> ensure() async {
    await evidenceDir.create(recursive: true);
    await packetsDir.create(recursive: true);
  }

  /// Absolute file for a ledger path such as `12/0003_bite_marks.jpg`.
  File evidenceFile(String relativePath) =>
      File(p.join(evidenceDir.path, relativePath));

  Directory lossEvidenceDir(int lossId) =>
      Directory(p.join(evidenceDir.path, '$lossId'));

  Future<void> deleteLossFiles(int lossId) async {
    final dir = lossEvidenceDir(lossId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
