/// Builds the claim packet: a PDF summary plus the original photos, a JSON
/// manifest and a SHA256SUMS file that anyone can check with standard
/// tools (`sha256sum -c SHA256SUMS`).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/format.dart' as f;
import '../domain/enums.dart';
import '../domain/evidence_steps.dart';
import '../domain/models.dart';
import '../engine/claim_file.dart';
import '../engine/deadlines.dart';
import '../engine/evidence_ledger.dart';
import '../engine/herd_ledger.dart';
import 'storage.dart';

/// Fonts embedded in the PDF.
class PacketFonts {
  const PacketFonts({required this.regular, required this.bold});
  final ByteData regular;
  final ByteData bold;
}

/// The finished packet.
class Packet {
  const Packet({
    required this.zip,
    required this.pdf,
    required this.manifestSha256,
    required this.fileCount,
  });

  final File zip;
  final File pdf;

  /// SHA-256 of manifest.json, printed on the PDF as the packet fingerprint.
  final String manifestSha256;
  final int fileCount;
}

class PacketService {
  PacketService({
    required this.storage,
    required this.fonts,
    required this.appVersion,
  });

  final StorageLocations storage;
  final PacketFonts fonts;
  final String appVersion;

  String _baseName(ClaimFile c, DateTime now) {
    final d = now.toLocal();
    final stamp =
        '${d.year}${d.month.toString().padLeft(2, '0')}'
        '${d.day.toString().padLeft(2, '0')}';
    return 'gameloss-${c.loss.stateCode.toLowerCase()}-'
        'loss${c.loss.id}-$stamp';
  }

  static String evidenceName(Evidence e) {
    final ext = p.extension(e.filePath).toLowerCase();
    return 'evidence/${e.seq.toString().padLeft(3, '0')}-${e.step}'
        '${ext.isEmpty ? '.jpg' : ext}';
  }

  /// Machine-readable record of the claim.
  Map<String, Object?> manifest(
    ClaimFile c,
    RanchProfile profile,
    DateTime now,
  ) {
    final loss = c.loss;
    return {
      'format': 'gameloss-packet',
      'formatVersion': 1,
      'generator': 'Gameloss $appVersion',
      'generatedAt': now.toUtc().toIso8601String(),
      'claimant': {
        'name': profile.ownerName,
        'operation': profile.operationName,
        'address': profile.address,
        'phone': profile.phone,
        'email': profile.email,
        'brand': profile.brand,
      },
      'program': c.program == null
          ? null
          : {
              'id': c.program!.id,
              'state': c.program!.stateCode,
              'agency': c.program!.agency,
              'name': c.program!.name,
              'authority': c.program!.authority,
              'rulesReviewedOn': c.program!.reviewedOn
                  .toIso8601String()
                  .substring(0, 10),
            },
      'loss': {
        'id': loss.id,
        'title': loss.title,
        'kind': loss.kind.id,
        'cause': loss.cause.id,
        'state': loss.stateCode,
        'discoveredAt': loss.discoveredAt.toUtc().toIso8601String(),
        'lastDamageAt': loss.lastDamageAt?.toUtc().toIso8601String(),
        'latitude': loss.latitude,
        'longitude': loss.longitude,
        'locationNote': loss.locationNote,
        'livestockClass': loss.livestockClass?.id,
        'headDead': loss.headDead,
        'headInjured': loss.headInjured,
        'cropType': loss.cropType,
        'acresAffected': loss.acresAffected,
        'description': loss.description,
        'finding': loss.finding.id,
      },
      'deadlines': [
        for (final d in c.deadlines)
          {
            'id': d.rule.id,
            'title': d.rule.title,
            'days': d.rule.days,
            'anchor': d.rule.anchor.id,
            'strict': d.rule.strict,
            'citation': d.rule.citation,
            'dueAt': d.dueAt?.toUtc().toIso8601String(),
            'satisfiedAt': d.satisfiedAt?.toUtc().toIso8601String(),
            'state': d.state.name,
          },
      ],
      'timeline': [
        for (final e in c.events)
          {
            'type': e.type.id,
            'at': e.occurredAt.toUtc().toIso8601String(),
            'method': e.method?.id,
            'party': e.party,
            'reference': e.reference,
            'amount': e.amount,
            'outcome': e.outcome,
            'notes': e.notes,
          },
      ],
      'worksheet': {
        'total': c.worksheet.total,
        'lines': [
          for (final r in c.worksheet.lines)
            {
              'kind': r.line.kind.id,
              'description': r.line.description,
              'class': r.line.livestockClass?.id,
              'quantity': r.line.quantity,
              'factor': r.line.factor,
              'factorMode': r.line.factorMode?.id,
              'confirmedBasis': r.line.basisCount,
              'paidQuantity': r.effectiveQuantity,
              'unit': r.line.unit.id,
              'unitPrice': r.effectiveUnitPrice,
              'priceSource': r.line.priceSource,
              'priceDate': r.line.priceDate?.toIso8601String().substring(0, 10),
              'total': r.total,
            },
        ],
      },
      'herd': c.herd == null
          ? null
          : {
              'name': c.herd!.herd.name,
              'species': c.herd!.herd.species.id,
              'season': c.herd!.herd.seasonYear,
              'allotment': c.herd!.herd.allotment,
              'openRange': c.herd!.herd.openRange,
              'turnout': _pair(c.herd!.turnout),
              'removed': _pair(c.herd!.removed),
              'knownDeaths': _pair(c.herd!.knownDeaths),
              'confirmedLosses': _pair(c.herd!.confirmedLosses),
              'lastCount': c.herd!.lastCount == null
                  ? null
                  : _pair(c.herd!.lastCount!),
              'missing': _pair(c.herd!.missing),
              'counts': [
                for (final k in c.herd!.counts)
                  {
                    'on': k.countedOn.toIso8601String().substring(0, 10),
                    'kind': k.kind.id,
                    'adults': k.adults,
                    'young': k.young,
                    'youngAvgWeightLb': k.youngAvgWeightLb,
                    'adultAvgWeightLb': k.adultAvgWeightLb,
                  },
              ],
            },
      'evidence': {
        'hashAlgorithm': 'SHA-256',
        'entryHashFormat':
            'sha256 of "gameloss-evidence-v1|lossId|seq|step|fileSha256|'
            'sizeBytes|capturedAtUtc|lat(6dp)|lon(6dp)|accuracy(1dp)|'
            'source|prevEntryHash"',
        'genesisHash': genesisHash,
        'ledgerHead': ledgerHead(c.evidence),
        'entries': [
          for (final e in c.evidence)
            {
              'seq': e.seq,
              'file': e.retracted ? null : evidenceName(e),
              'step': e.step,
              'sha256': e.sha256,
              'sizeBytes': e.sizeBytes,
              'capturedAt': e.capturedAt.toUtc().toIso8601String(),
              'latitude': e.latitude,
              'longitude': e.longitude,
              'accuracyM': e.accuracyM,
              'altitudeM': e.altitudeM,
              'source': e.source.id,
              'note': e.note,
              'prevHash': e.prevHash,
              'entryHash': e.entryHash,
              'retractedAt': e.retractedAt?.toUtc().toIso8601String(),
              'retractReason': e.retractReason,
            },
        ],
      },
    };
  }

  static Map<String, int> _pair(HeadPair h) => {
    'adults': h.adults,
    'young': h.young,
  };

  /// Builds the packet into the packets folder.
  Future<Packet> build(
    ClaimFile c,
    RanchProfile profile, {
    DateTime? now,
  }) async {
    final when = now ?? DateTime.now();
    await storage.ensure();
    final base = _baseName(c, when);
    final manifestJson = const JsonEncoder.withIndent('  ')
        .convert(manifest(c, profile, when));
    final manifestBytes = utf8.encode(manifestJson);
    final manifestHash = sha256.convert(manifestBytes).toString();

    final photos = <Evidence, Uint8List>{};
    for (final e in c.evidence.where((e) => !e.retracted)) {
      final file = storage.evidenceFile(e.filePath);
      if (await file.exists()) {
        photos[e] = await _thumbnail(await file.readAsBytes());
      }
    }

    final pdfBytes = await _pdf(c, profile, when, manifestHash, photos);
    final pdfFile = File(p.join(storage.packetsDir.path, '$base.pdf'));
    await pdfFile.writeAsBytes(pdfBytes, flush: true);

    final sums = <String, String>{
      'claim-summary.pdf': sha256.convert(pdfBytes).toString(),
      'manifest.json': manifestHash,
    };
    final zipFile = File(p.join(storage.packetsDir.path, '$base.zip'));
    final encoder = ZipFileEncoder()..create(zipFile.path);
    encoder.addArchiveFile(ArchiveFile.bytes('claim-summary.pdf', pdfBytes));
    encoder.addArchiveFile(ArchiveFile.bytes('manifest.json', manifestBytes));
    var count = 2;
    for (final e in c.evidence.where((e) => !e.retracted)) {
      final file = storage.evidenceFile(e.filePath);
      if (!await file.exists()) continue;
      final name = evidenceName(e);
      await encoder.addFile(file, name);
      sums[name] = e.sha256;
      count++;
    }
    final sumsText =
        '${sums.entries.map((e) => '${e.value}  ${e.key}').join('\n')}\n';
    encoder.addArchiveFile(ArchiveFile.string('SHA256SUMS', sumsText));
    encoder.addArchiveFile(
      ArchiveFile.string('VERIFY.txt', _verifyText(manifestHash)),
    );
    await encoder.close();
    return Packet(
      zip: zipFile,
      pdf: pdfFile,
      manifestSha256: manifestHash,
      fileCount: count + 2,
    );
  }

  String _verifyText(String manifestHash) =>
      '''
How to check this Gameloss claim packet
=======================================

1. Every file is listed in SHA256SUMS with its SHA-256 hash. The hash of
   each photo was recorded on the phone at the moment the photo was taken,
   before the packet was made. To check that no file was changed:

     Linux / macOS:  sha256sum -c SHA256SUMS      (or shasum -a 256 -c)
     Windows:        certutil -hashfile <file> SHA256

   Every line should report OK.

2. manifest.json lists the evidence ledger. Each entry's "entryHash" is the
   SHA-256 of the text described in "entryHashFormat", and each entry's
   "prevHash" is the entryHash of the entry before it (the first one uses
   the all-zero genesis hash). Recomputing the chain shows that no photo,
   time stamp or GPS position was changed, and that no entry was removed,
   after capture.

3. The fingerprint printed on claim-summary.pdf is the SHA-256 of
   manifest.json:

     $manifestHash

Retracted entries stay in the ledger (so the chain is unbroken) but their
photos are not included.
''';

  Future<Uint8List> _thumbnail(Uint8List bytes) async {
    try {
      return await Isolate.run(() {
        final decoded = img.decodeImage(bytes);
        if (decoded == null) return bytes;
        final oriented = img.bakeOrientation(decoded);
        final resized = oriented.width > 1000
            ? img.copyResize(oriented, width: 1000)
            : oriented;
        return Uint8List.fromList(img.encodeJpg(resized, quality: 78));
      });
    } catch (_) {
      return bytes;
    }
  }

  Future<Uint8List> _pdf(
    ClaimFile c,
    RanchProfile profile,
    DateTime now,
    String fingerprint,
    Map<Evidence, Uint8List> photos,
  ) async {
    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(fonts.regular),
      bold: pw.Font.ttf(fonts.bold),
    );
    final doc = pw.Document(
      theme: theme,
      title: 'Wildlife damage claim: ${c.loss.title}',
      author: profile.ownerName ?? profile.operationName,
      creator: 'Gameloss $appVersion',
    );
    const ink = PdfColor.fromInt(0xFF1F2A1E);
    const muted = PdfColor.fromInt(0xFF5C6656);
    const accent = PdfColor.fromInt(0xFF3D5A40);
    const line = PdfColor.fromInt(0xFFD8DCCF);
    const tint = PdfColor.fromInt(0xFFF1F3EC);

    pw.Widget heading(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
          color: accent,
        ),
      ),
    );

    pw.Widget kv(String k, String? v) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(k, style: const pw.TextStyle(color: muted)),
          ),
          pw.Expanded(child: pw.Text(v == null || v.isEmpty ? '-' : v)),
        ],
      ),
    );

    pw.Widget table(
      List<String> headers,
      List<List<String>> rows, {
      Map<int, pw.TableColumnWidth>? widths,
      Set<int> right = const {},
    }) {
      return pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        border: const pw.TableBorder(
          horizontalInside: pw.BorderSide(color: line, width: 0.5),
          bottom: pw.BorderSide(color: line, width: 0.5),
        ),
        headerStyle: pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
          fontSize: 9,
          color: ink,
        ),
        headerDecoration: const pw.BoxDecoration(color: tint),
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        columnWidths: widths,
        cellAlignments: {for (final i in right) i: pw.Alignment.centerRight},
      );
    }

    final loss = c.loss;
    final program = c.program;
    final steps = stepsFor(loss.kind);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.fromLTRB(42, 40, 42, 40),
        // One page per photo or two is normal; leave room for big losses.
        maxPages: 500,
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(
                  '${loss.title} - wildlife damage claim',
                  style: const pw.TextStyle(fontSize: 8, color: muted),
                ),
              ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Packet fingerprint (SHA-256 of manifest.json): ${fingerprint.substring(0, 16)}...',
              style: const pw.TextStyle(fontSize: 7, color: muted),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 7, color: muted),
            ),
          ],
        ),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: const pw.BoxDecoration(
              color: accent,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'WILDLIFE DAMAGE CLAIM PACKET',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 9,
                    letterSpacing: 1.2,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  loss.title,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  [
                    if (program != null) '${program.agency} - ${program.name}',
                    'Prepared ${f.dateTime(now)} with Gameloss $appVersion',
                  ].join('\n'),
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          heading('Claimant'),
          kv('Name', profile.ownerName),
          kv('Operation', profile.operationName),
          kv('Address', profile.address),
          kv('Phone', profile.phone),
          kv('Email', profile.email),
          kv('Brand', profile.brand),
          heading('Loss'),
          kv('Type', '${loss.kind.label} - ${loss.cause.label}'),
          kv('Discovered', f.dateTime(loss.discoveredAt)),
          if (loss.lastDamageAt != null)
            kv('Last damage found', f.dateTime(loss.lastDamageAt!)),
          kv(
            'Location',
            [
              if (loss.hasLocation) f.latLon(loss.latitude!, loss.longitude!),
              if (loss.locationNote != null) loss.locationNote!,
            ].join(' - '),
          ),
          if (loss.kind == LossKind.livestock)
            kv(
              'Animals',
              '${loss.headDead} dead, ${loss.headInjured} injured'
                  '${loss.livestockClass == null ? '' : ' (${loss.livestockClass!.plural.toLowerCase()})'}',
            ),
          if (loss.kind == LossKind.crop)
            kv(
              'Crop',
              [
                if (loss.cropType != null) loss.cropType!,
                if (loss.acresAffected != null)
                  '${f.quantity(loss.acresAffected!)} acres affected',
              ].join(', '),
            ),
          kv('Agency finding', loss.finding.label),
          if (loss.description != null) kv('Description', loss.description),
          if (program != null) ...[
            heading('Deadlines (${program.stateName})'),
            table(
              ['Step', 'Rule', 'Due', 'Done', 'Status'],
              [
                for (final d in c.deadlines.where((d) => d.rule.strict))
                  [
                    d.rule.title,
                    '${d.rule.days} days after ${d.rule.anchor.label} '
                        '(${d.rule.citation})',
                    d.dueAt == null ? '-' : f.date(d.dueAt!),
                    d.satisfiedAt == null ? '-' : f.date(d.satisfiedAt!),
                    _stateLabel(d.state),
                  ],
              ],
              widths: const {
                0: pw.FlexColumnWidth(2.2),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(1.4),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.2),
              },
            ),
          ],
          if (c.events.isNotEmpty) ...[
            heading('Timeline'),
            table(
              ['Date', 'Event', 'How / who', 'Reference', 'Amount'],
              [
                for (final e in c.events)
                  [
                    f.dateTime(e.occurredAt),
                    e.type.label +
                        (e.outcome == null ? '' : ' (${_outcome(e.outcome!)})'),
                    [
                      if (e.method != null) e.method!.label,
                      if (e.party != null) e.party!,
                    ].join(' - '),
                    e.reference ?? '',
                    e.amount == null ? '' : f.money(e.amount!),
                  ],
              ],
              widths: const {
                0: pw.FlexColumnWidth(1.8),
                1: pw.FlexColumnWidth(2.2),
                2: pw.FlexColumnWidth(2.4),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.1),
              },
              right: const {4},
            ),
          ],
          heading('Value worksheet'),
          if (c.worksheet.lines.isEmpty)
            pw.Text('No worksheet lines yet.')
          else ...[
            table(
              ['Item', 'Qty', 'Unit price', 'Price source', 'Total'],
              [
                for (final r in c.worksheet.lines)
                  [
                    r.line.description +
                        (r.explanation == null ? '' : '\n${r.explanation}'),
                    '${f.quantity(r.effectiveQuantity)} ${r.line.unit.label}',
                    f.money(r.effectiveUnitPrice) + (r.capped ? ' (cap)' : ''),
                    [
                      if (r.line.priceSource != null) r.line.priceSource!,
                      if (r.line.priceDate != null) f.date(r.line.priceDate!),
                    ].join(', '),
                    f.money(r.total),
                  ],
                ['Total claimed', '', '', '', f.money(c.worksheet.total)],
              ],
              widths: const {
                0: pw.FlexColumnWidth(3.4),
                1: pw.FlexColumnWidth(1),
                2: pw.FlexColumnWidth(1.2),
                3: pw.FlexColumnWidth(2),
                4: pw.FlexColumnWidth(1.1),
              },
              right: const {1, 2, 4},
            ),
            if (program != null) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Valuation basis: ${program.valuation.livestock} '
                '${program.valuation.youngOfYear}',
                style: const pw.TextStyle(fontSize: 8, color: muted),
              ),
            ],
          ],
          if (c.herd != null) ...[
            heading(
              'Herd counts: ${c.herd!.herd.name} (${c.herd!.herd.seasonYear})',
            ),
            table(
              [
                'Date',
                'Entry',
                c.herd!.herd.species.adultLabel,
                c.herd!.herd.species.youngLabel ?? '',
                'Avg weight (lb)',
              ],
              [
                for (final k in c.herd!.counts)
                  [
                    f.date(k.countedOn),
                    k.kind.label,
                    '${k.adults}',
                    c.herd!.herd.species.hasYoung ? '${k.young}' : '',
                    (c.herd!.herd.species.hasYoung
                                ? k.youngAvgWeightLb
                                : k.adultAvgWeightLb) ==
                            null
                        ? ''
                        : f.quantity(
                            (c.herd!.herd.species.hasYoung
                                ? k.youngAvgWeightLb
                                : k.adultAvgWeightLb)!,
                          ),
                  ],
                [
                  '',
                  'Unaccounted for',
                  '${c.herd!.missing.adults}',
                  c.herd!.herd.species.hasYoung
                      ? '${c.herd!.missing.young}'
                      : '',
                  '',
                ],
              ],
              right: const {2, 3, 4},
            ),
          ],
          heading('Evidence ledger'),
          pw.Text(
            'Each photo was hashed (SHA-256) when it was taken. Each entry '
            'hash chains to the one before it, so any change to a photo, '
            'time or position breaks the chain. Ledger head: '
            '${ledgerHead(c.evidence)}',
            style: const pw.TextStyle(fontSize: 8, color: muted),
          ),
          pw.SizedBox(height: 6),
          table(
            ['#', 'Step', 'Taken', 'GPS', 'SHA-256 of file'],
            [
              for (final e in c.evidence)
                [
                  '${e.seq}',
                  stepByKey(loss.kind, e.step).title +
                      (e.retracted ? ' (retracted)' : ''),
                  f.dateTime(e.capturedAt),
                  e.hasLocation
                      ? '${f.latLon(e.latitude!, e.longitude!)}'
                            '${e.accuracyM == null ? '' : ' +/-${e.accuracyM!.round()} m'}'
                      : 'none',
                  e.sha256,
                ],
            ],
            widths: const {
              0: pw.FixedColumnWidth(18),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.6),
              3: pw.FlexColumnWidth(2),
              4: pw.FlexColumnWidth(3.6),
            },
          ),
          for (final entry in photos.entries) ...[
            pw.SizedBox(height: 12),
            // Keep each photo with its caption on one page.
            pw.Inseparable(
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: line, width: 0.7),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(4),
                  ),
                ),
                padding: const pw.EdgeInsets.all(8),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '#${entry.key.seq}  ${stepByKey(loss.kind, entry.key.step).title}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Center(
                      child: pw.Image(
                        pw.MemoryImage(entry.value),
                        height: 250,
                        fit: pw.BoxFit.contain,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      [
                        f.dateTime(entry.key.capturedAt),
                        if (entry.key.hasLocation)
                          f.latLon(entry.key.latitude!, entry.key.longitude!),
                        entry.key.source.label,
                        'file ${PacketService.evidenceName(entry.key)}',
                      ].join('  |  '),
                      style: const pw.TextStyle(fontSize: 8, color: muted),
                    ),
                    if (entry.key.note != null)
                      pw.Text(
                        entry.key.note!,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (steps.any(
            (s) => s.required && !c.activeEvidence.any((e) => e.step == s.key),
          )) ...[
            heading('Photo steps not recorded'),
            for (final s in steps.where(
              (s) =>
                  s.required && !c.activeEvidence.any((e) => e.step == s.key),
            ))
              pw.Bullet(text: s.title),
          ],
          if (program != null) ...[
            heading('Program and sources'),
            pw.Text(
              '${program.agency}: ${program.name}. Authority: '
              '${program.authority.join('; ')}. Rule summary reviewed '
              '${f.date(program.reviewedOn)}.',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 4),
            for (final s in program.sources)
              pw.Bullet(
                text: '${s.title}: ${s.url}',
                style: const pw.TextStyle(fontSize: 8),
              ),
          ],
          heading('How to verify this packet'),
          pw.Text(
            'The ZIP that holds this PDF contains the original photos, '
            'manifest.json and SHA256SUMS. Run "sha256sum -c SHA256SUMS" '
            '(Linux, macOS) to confirm no file was altered; VERIFY.txt '
            'explains how to recompute the ledger chain. Full packet '
            'fingerprint (SHA-256 of manifest.json):',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            fingerprint,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 18),
          pw.Inseparable(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'I declare that the information in this packet is true and '
                  'complete to the best of my knowledge.',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.SizedBox(height: 28),
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Container(
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: ink)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 3),
                        child: pw.Text(
                          'Signature',
                          style: const pw.TextStyle(fontSize: 8, color: muted),
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 30),
                    pw.SizedBox(
                      width: 140,
                      child: pw.Container(
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: ink)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 3),
                        child: pw.Text(
                          'Date',
                          style: const pw.TextStyle(fontSize: 8, color: muted),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static String _stateLabel(DeadlineState s) => switch (s) {
    DeadlineState.waiting => 'Not started',
    DeadlineState.open => 'Open',
    DeadlineState.met => 'Met',
    DeadlineState.late => 'Late',
    DeadlineState.missed => 'Missed',
    DeadlineState.lapsed => 'Not used',
  };

  static String _outcome(String id) {
    final finding = Finding.values.where((f) => f.id == id);
    if (finding.isNotEmpty) return finding.first.label.toLowerCase();
    return id.replaceAll('_', ' ');
  }
}
