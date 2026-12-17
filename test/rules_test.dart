import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gameloss/src/domain/enums.dart';
import 'package:gameloss/src/domain/rules.dart';

import 'support/fixtures.dart';

void main() {
  group('bundled rule packs', () {
    final catalog = loadRulesFromDisk();

    test('load and cover Wyoming and Colorado', () {
      expect(catalog.packs.map((p) => p.stateCode), containsAll(['WY', 'CO']));
    });

    test('program ids are unique across all packs', () {
      final ids = [
        for (final pack in catalog.packs)
          for (final p in pack.programs) p.id,
      ];
      expect(ids.toSet().length, ids.length);
    });

    test('every rule cites an https source', () {
      for (final pack in catalog.packs) {
        for (final p in pack.programs) {
          expect(p.sources, isNotEmpty, reason: p.id);
          for (final s in p.sources) {
            expect(s.url, startsWith('https://'), reason: p.id);
          }
          for (final d in p.deadlines) {
            expect(d.sourceUrl, startsWith('https://'), reason: d.id);
            expect(d.citation, isNotEmpty, reason: d.id);
          }
          for (final m in p.valuation.missingFactors) {
            expect(m.sourceUrl, startsWith('https://'), reason: m.id);
          }
        }
      }
    });

    test('every pack is licensed Apache-2.0', () {
      for (final f in Directory('assets/rules').listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
        expect(json['license'], 'Apache-2.0', reason: f.path);
      }
      expect(File('assets/rules/LICENSE').existsSync(), isTrue);
    });

    test('Wyoming: report 15 days, claim 60 days, appeal 30 days', () {
      final wy = catalog.program('wy-wgfd-game-damage')!;
      expect(wy.deadline('report')!.days, 15);
      expect(wy.deadline('report')!.anchor, Anchor.discovered);
      expect(wy.deadline('claim')!.days, 60);
      expect(wy.deadline('claim')!.anchor, Anchor.lastDamage);
      expect(wy.deadline('claim')!.satisfiedBy, [EventType.claimReceived]);
      expect(wy.deadline('appeal')!.days, 30);
      expect(wy.deadline('appeal')!.anchor.eventType, EventType.decision);
      expect(wy.valuation.priceDate, 'claim_filed');
    });

    test('Wyoming missing-animal factors: 3.5 grizzly, 7 wolf', () {
      final v = catalog.program('wy-wgfd-game-damage')!.valuation;
      expect(v.factorFor(Cause.grizzlyBear, LivestockClass.calf)!.factor, 3.5);
      expect(v.factorFor(Cause.wolf, LivestockClass.lamb)!.factor, 7);
      expect(v.factorFor(Cause.elk, LivestockClass.calf), isNull);
      expect(v.factorFor(Cause.grizzlyBear, LivestockClass.cow), isNull);
    });

    test('Colorado: notice 10 days, claim 90 days, wolf cap \$15,000', () {
      final wolf = catalog.program('co-cpw-wolf')!;
      expect(wolf.deadline('notice')!.days, 10);
      expect(wolf.deadline('claim')!.days, 90);
      expect(wolf.valuation.capPerHead, 15000);
      expect(
        wolf.valuation.factorFor(Cause.wolf, LivestockClass.calf)!.mode,
        FactorMode.additional,
      );
    });

    test('suggests the right program for a loss', () {
      expect(
        catalog.suggest('CO', Cause.wolf, LossKind.livestock)!.id,
        'co-cpw-wolf',
      );
      expect(
        catalog.suggest('CO', Cause.elk, LossKind.crop)!.id,
        'co-cpw-game-damage',
      );
      expect(
        catalog.suggest('WY', Cause.grizzlyBear, LossKind.livestock)!.id,
        'wy-wgfd-game-damage',
      );
      expect(catalog.suggest('MT', Cause.wolf, LossKind.livestock), isNull);
      expect(catalog.suggest('CO', Cause.wolf, LossKind.crop), isNull);
    });
  });

  group('rule pack validation', () {
    Map<String, Object?> minimal() => {
      'schemaVersion': 1,
      'state': 'MT',
      'stateName': 'Montana',
      'reviewedOn': '2026-01-01',
      'disclaimer': 'Test',
      'programs': [
        {
          'id': 'mt-test',
          'name': 'Test',
          'summary': 'Test',
          'agency': 'Agency',
          'agencyShort': 'AG',
          'reportTo': 'the office',
          'causes': ['wolf'],
          'lossKinds': ['livestock'],
          'deadlines': [
            {
              'id': 'report',
              'title': 'Report',
              'action': 'Call',
              'anchor': 'discovered',
              'days': 1,
              'satisfiedBy': ['report'],
              'consequence': 'Late',
              'citation': 'Sec. 1',
              'sourceUrl': 'https://example.org',
            },
          ],
          'valuation': {
            'livestock': 'FMV',
            'youngOfYear': 'Weaning',
            'crops': 'n/a',
            'priceDate': 'loss',
            'missingFactors': <Object?>[],
          },
          'sources': [
            {'title': 'Rule', 'url': 'https://example.org'},
          ],
        },
      ],
    };

    Map<String, Object?> deadline(Map<String, Object?> pack) {
      final programs = pack['programs']! as List<Object?>;
      final program = programs.first! as Map<String, Object?>;
      final deadlines = program['deadlines']! as List<Object?>;
      return deadlines.first! as Map<String, Object?>;
    }

    test('accepts a minimal pack', () {
      final pack = RulePack.fromJson(minimal());
      expect(pack.programs.single.deadlines.single.days, 1);
    });

    test('rejects an unknown anchor', () {
      final p = minimal();
      deadline(p)['anchor'] = 'sunrise';
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
    });

    test('rejects an unknown satisfying event', () {
      final p = minimal();
      deadline(p)['satisfiedBy'] = ['phoned_a_friend'];
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
    });

    test('rejects zero or fractional days', () {
      final p = minimal();
      deadline(p)['days'] = 0;
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
      deadline(p)['days'] = 1.5;
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
    });

    test('rejects a bad state code and bad JSON', () {
      final p = minimal()..['state'] = 'Montana';
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
      expect(
        () => RulePack.parse('{not json'),
        throwsA(isA<RulePackFormatException>()),
      );
    });

    test('rejects an unknown cause', () {
      final p = minimal();
      ((p['programs']! as List)[0] as Map<String, Object?>)['causes'] = [
        'dragon',
      ];
      expect(
        () => RulePack.fromJson(p),
        throwsA(isA<RulePackFormatException>()),
      );
    });
  });
}
