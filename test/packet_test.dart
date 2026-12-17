import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/services/location_service.dart';
import 'package:image/image.dart' as img;

import 'support/fixtures.dart';

void main() {
  test('builds a packet whose hashes check out', () async {
    final root = Directory.systemTemp.createTempSync('packet_');
    addTearDown(() => root.deleteSync(recursive: true));
    final services = await testServices(now: demoNow, root: root);
    final ids = await seedDemo(services.repository);

    // Two small photos, one retracted.
    final loss = (await services.repository.loss(ids.grizzlyId))!;
    for (final (i, step) in ['scene', 'bite_marks'].indexed) {
      final photo = img.Image(width: 64, height: 48);
      img.fill(photo, color: img.ColorRgb8(90 + i * 40, 110, 70));
      final f = File('${root.path}/p$i.jpg')
        ..writeAsBytesSync(img.encodeJpg(photo));
      await services.evidence.record(
        loss: loss,
        step: step,
        sourceFile: f,
        capturedAt: demoNow.subtract(Duration(days: 9, minutes: 10 - i)),
        fix: const GpsFix(
          latitude: 43.0871,
          longitude: -109.8843,
          accuracyM: 4,
        ),
        source: EvidenceSource.camera,
      );
    }
    final first = (await services.repository.evidence(ids.grizzlyId)).first;
    await services.repository.retractEvidence(first.id!, 'Blurred', demoNow);

    final file = (await services.claims.load(ids.grizzlyId))!;
    final packet = await services.packets.build(
      file,
      await services.repository.profile(),
      now: demoNow,
    );

    expect(packet.zip.existsSync(), isTrue);
    expect(
      packet.zip.path,
      endsWith('gameloss-wy-loss${ids.grizzlyId}-20261021.zip'),
    );
    final archive = ZipDecoder().decodeBytes(packet.zip.readAsBytesSync());
    final names = archive.files.map((f) => f.name).toSet();
    expect(
      names,
      containsAll([
        'claim-summary.pdf',
        'manifest.json',
        'SHA256SUMS',
        'VERIFY.txt',
        'evidence/002-bite_marks.jpg',
      ]),
    );
    expect(
      names.contains('evidence/001-scene.jpg'),
      isFalse,
      reason: 'retracted photos are left out',
    );

    // Every line of SHA256SUMS matches the file it names.
    final sums = utf8.decode(archive.findFile('SHA256SUMS')!.content);
    final lines = const LineSplitter().convert(sums);
    expect(lines, hasLength(3));
    for (final line in lines) {
      final hash = line.substring(0, 64);
      final name = line.substring(66);
      final bytes = archive.findFile(name)!.content;
      expect(sha256.convert(bytes).toString(), hash, reason: name);
    }

    // The fingerprint is the manifest hash, and the manifest is complete.
    final manifestBytes = archive.findFile('manifest.json')!.content;
    expect(sha256.convert(manifestBytes).toString(), packet.manifestSha256);
    final manifest =
        jsonDecode(utf8.decode(manifestBytes)) as Map<String, Object?>;
    expect(manifest['format'], 'gameloss-packet');
    final evidence = manifest['evidence']! as Map<String, Object?>;
    final entries = evidence['entries']! as List<Object?>;
    expect(entries, hasLength(2));
    expect(
      (entries.first! as Map<String, Object?>)['retractReason'],
      'Blurred',
    );
    final worksheet = manifest['worksheet']! as Map<String, Object?>;
    expect(worksheet['total'], closeTo(file.worksheet.total, 0.001));
    final herd = manifest['herd']! as Map<String, Object?>;
    expect((herd['missing']! as Map<String, Object?>)['young'], 22);

    final pdf = archive.findFile('claim-summary.pdf')!.content;
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
    expect(packet.pdf.readAsBytesSync(), pdf);
  });
}
