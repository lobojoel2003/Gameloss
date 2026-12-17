/// State rule packs: deadlines and valuation rules loaded from
/// `assets/rules/*.json` (Apache-2.0 licensed data).
library;

import 'dart:convert';

import 'enums.dart';

/// Thrown when a rule pack does not match the schema.
class RulePackFormatException implements Exception {
  RulePackFormatException(this.message);
  final String message;
  @override
  String toString() => 'RulePackFormatException: $message';
}

T _req<T>(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v is! T) {
    throw RulePackFormatException('$where: "$key" must be a $T');
  }
  return v;
}

List<String> _strings(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null) return const [];
  if (v is! List || v.any((e) => e is! String)) {
    throw RulePackFormatException('$where: "$key" must be a list of strings');
  }
  return List.unmodifiable(v.cast<String>());
}

/// The event a deadline counts from.
///
/// `discovered` and `lastDamage` come from the loss itself; anything else
/// is an [EventType] id on the loss's timeline.
class Anchor {
  const Anchor._(this.id);

  static const discovered = Anchor._('discovered');
  static const lastDamage = Anchor._('lastDamage');

  factory Anchor.parse(String id, String where) {
    if (id == discovered.id) return discovered;
    if (id == lastDamage.id) return lastDamage;
    if (EventType.tryFromId(id) == null) {
      throw RulePackFormatException('$where: unknown anchor "$id"');
    }
    return Anchor._(id);
  }

  final String id;

  EventType? get eventType => EventType.tryFromId(id);

  String get label => switch (id) {
    'discovered' => 'discovery',
    'lastDamage' => 'the last damage was discovered',
    _ => eventType!.label.toLowerCase(),
  };

  @override
  bool operator ==(Object other) => other is Anchor && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// A deadline such as "report within 15 days of discovery".
class DeadlineRule {
  const DeadlineRule({
    required this.id,
    required this.title,
    required this.action,
    required this.anchor,
    required this.days,
    required this.satisfiedBy,
    required this.strict,
    required this.optional,
    required this.consequence,
    required this.citation,
    required this.sourceUrl,
  });

  factory DeadlineRule.fromJson(Map<String, Object?> j, String where) {
    final id = _req<String>(j, 'id', where);
    final w = '$where.deadlines[$id]';
    final days = _req<num>(j, 'days', w);
    if (days <= 0 || days != days.roundToDouble()) {
      throw RulePackFormatException('$w: "days" must be a positive integer');
    }
    final satisfied = _strings(j, 'satisfiedBy', w);
    if (satisfied.isEmpty) {
      throw RulePackFormatException('$w: "satisfiedBy" must not be empty');
    }
    final types = <EventType>[];
    for (final s in satisfied) {
      final t = EventType.tryFromId(s);
      if (t == null) {
        throw RulePackFormatException('$w: unknown event type "$s"');
      }
      types.add(t);
    }
    return DeadlineRule(
      id: id,
      title: _req<String>(j, 'title', w),
      action: _req<String>(j, 'action', w),
      anchor: Anchor.parse(_req<String>(j, 'anchor', w), w),
      days: days.toInt(),
      satisfiedBy: List.unmodifiable(types),
      strict: j['strict'] as bool? ?? true,
      optional: j['optional'] as bool? ?? false,
      consequence: _req<String>(j, 'consequence', w),
      citation: _req<String>(j, 'citation', w),
      sourceUrl: _req<String>(j, 'sourceUrl', w),
    );
  }

  final String id;
  final String title;
  final String action;
  final Anchor anchor;

  /// Consecutive calendar days after the anchor date.
  final int days;
  final List<EventType> satisfiedBy;

  /// A legal deadline (true) or a best-practice reminder (false).
  final bool strict;

  /// Only applies if the claimant chooses to act (e.g. an appeal).
  final bool optional;
  final String consequence;
  final String citation;
  final String sourceUrl;
}

/// A missing-animal multiplier, such as Wyoming's 3.5 for grizzly kills.
class MissingFactor {
  const MissingFactor({
    required this.id,
    required this.label,
    required this.causes,
    required this.classes,
    required this.factor,
    required this.mode,
    required this.conditions,
    required this.citation,
    required this.sourceUrl,
    required this.confidence,
  });

  factory MissingFactor.fromJson(Map<String, Object?> j, String where) {
    final id = _req<String>(j, 'id', where);
    final w = '$where.missingFactors[$id]';
    final causes = _strings(j, 'causes', w);
    for (final c in causes) {
      if (Cause.fromId(c).id != c) {
        throw RulePackFormatException('$w: unknown cause "$c"');
      }
    }
    final classes = <LivestockClass>[];
    for (final c in _strings(j, 'classes', w)) {
      final lc = LivestockClass.tryFromId(c);
      if (lc == null) {
        throw RulePackFormatException('$w: unknown class "$c"');
      }
      classes.add(lc);
    }
    final factor = _req<num>(j, 'factor', w).toDouble();
    if (factor < 1) {
      throw RulePackFormatException('$w: "factor" must be at least 1');
    }
    final mode = _req<String>(j, 'mode', w);
    if (mode != 'total' && mode != 'additional') {
      throw RulePackFormatException('$w: "mode" must be total or additional');
    }
    return MissingFactor(
      id: id,
      label: _req<String>(j, 'label', w),
      causes: List.unmodifiable(causes.map(Cause.fromId)),
      classes: List.unmodifiable(classes),
      factor: factor,
      mode: FactorMode.fromId(mode),
      conditions: _req<String>(j, 'conditions', w),
      citation: _req<String>(j, 'citation', w),
      sourceUrl: _req<String>(j, 'sourceUrl', w),
      confidence: j['confidence'] as String? ?? 'primary',
    );
  }

  final String id;
  final String label;
  final List<Cause> causes;
  final List<LivestockClass> classes;
  final double factor;
  final FactorMode mode;
  final String conditions;
  final String citation;
  final String sourceUrl;

  /// `primary` when read from the rule text itself, `secondary` when taken
  /// from court opinions, agency summaries or news reports.
  final String confidence;

  bool get needsVerification => confidence != 'primary';

  bool appliesTo(Cause cause, LivestockClass? cls) =>
      causes.contains(cause) && (cls == null || classes.contains(cls));
}

/// How a state values losses.
class ValuationRule {
  const ValuationRule({
    required this.livestock,
    required this.youngOfYear,
    required this.crops,
    required this.priceDate,
    required this.capPerHead,
    required this.missingFactors,
  });

  factory ValuationRule.fromJson(Map<String, Object?> j, String where) {
    final w = '$where.valuation';
    final priceDate = _req<String>(j, 'priceDate', w);
    if (priceDate != 'claim_filed' && priceDate != 'loss') {
      throw RulePackFormatException(
        '$w: "priceDate" must be claim_filed or loss',
      );
    }
    final factors = (j['missingFactors'] as List? ?? const [])
        .map((e) => MissingFactor.fromJson(e as Map<String, Object?>, w))
        .toList();
    return ValuationRule(
      livestock: _req<String>(j, 'livestock', w),
      youngOfYear: _req<String>(j, 'youngOfYear', w),
      crops: _req<String>(j, 'crops', w),
      priceDate: priceDate,
      capPerHead: (j['capPerHead'] as num?)?.toDouble(),
      missingFactors: List.unmodifiable(factors),
    );
  }

  final String livestock;
  final String youngOfYear;
  final String crops;

  /// `claim_filed`: prices as of the day the claim is filed.
  /// `loss`: prices as of the day of the loss.
  final String priceDate;
  final double? capPerHead;
  final List<MissingFactor> missingFactors;

  String get priceDateLabel => priceDate == 'claim_filed'
      ? 'Use prices as of the day the claim is filed'
      : 'Use prices as of the day of the loss';

  MissingFactor? factorFor(Cause cause, LivestockClass? cls) {
    for (final f in missingFactors) {
      if (f.appliesTo(cause, cls)) return f;
    }
    return null;
  }
}

/// A link to the rule text a program was summarized from.
class RuleSource {
  const RuleSource(this.title, this.url);
  final String title;
  final String url;
}

/// One compensation program, e.g. Colorado's wolf depredation program.
class Program {
  const Program({
    required this.id,
    required this.stateCode,
    required this.stateName,
    required this.name,
    required this.summary,
    required this.agency,
    required this.agencyShort,
    required this.authority,
    required this.reportTo,
    required this.causes,
    required this.lossKinds,
    required this.deadlines,
    required this.notices,
    required this.requiredDocuments,
    required this.valuation,
    required this.sources,
    required this.reviewedOn,
    required this.disclaimer,
  });

  final String id;
  final String stateCode;
  final String stateName;
  final String name;
  final String summary;
  final String agency;
  final String agencyShort;
  final List<String> authority;
  final String reportTo;
  final List<Cause> causes;
  final List<LossKind> lossKinds;
  final List<DeadlineRule> deadlines;
  final List<String> notices;
  final List<String> requiredDocuments;
  final ValuationRule valuation;
  final List<RuleSource> sources;
  final DateTime reviewedOn;
  final String disclaimer;

  bool covers(Cause cause, LossKind kind) =>
      causes.contains(cause) && lossKinds.contains(kind);

  DeadlineRule? deadline(String id) {
    for (final d in deadlines) {
      if (d.id == id) return d;
    }
    return null;
  }
}

/// All programs for one state.
class RulePack {
  const RulePack({
    required this.stateCode,
    required this.stateName,
    required this.reviewedOn,
    required this.disclaimer,
    required this.programs,
  });

  factory RulePack.parse(String source, {String where = 'rule pack'}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw RulePackFormatException('$where: invalid JSON (${e.message})');
    }
    if (decoded is! Map<String, Object?>) {
      throw RulePackFormatException('$where: top level must be an object');
    }
    return RulePack.fromJson(decoded, where: where);
  }

  factory RulePack.fromJson(Map<String, Object?> j, {String where = 'pack'}) {
    final version = _req<num>(j, 'schemaVersion', where);
    if (version != 1) {
      throw RulePackFormatException('$where: unsupported schemaVersion');
    }
    final state = _req<String>(j, 'state', where);
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(state)) {
      throw RulePackFormatException('$where: "state" must be a 2-letter code');
    }
    final stateName = _req<String>(j, 'stateName', where);
    final reviewed = DateTime.tryParse(_req<String>(j, 'reviewedOn', where));
    if (reviewed == null) {
      throw RulePackFormatException('$where: "reviewedOn" must be a date');
    }
    final disclaimer = _req<String>(j, 'disclaimer', where);
    final programs = <Program>[];
    for (final raw in _req<List<Object?>>(j, 'programs', where)) {
      final p = raw as Map<String, Object?>;
      final id = _req<String>(p, 'id', where);
      final w = '$where.programs[$id]';
      final causes = _strings(p, 'causes', w);
      for (final c in causes) {
        if (Cause.fromId(c).id != c) {
          throw RulePackFormatException('$w: unknown cause "$c"');
        }
      }
      final kinds = _strings(p, 'lossKinds', w);
      for (final k in kinds) {
        if (LossKind.fromId(k).id != k) {
          throw RulePackFormatException('$w: unknown loss kind "$k"');
        }
      }
      final deadlines = _req<List<Object?>>(p, 'deadlines', w)
          .map((e) => DeadlineRule.fromJson(e as Map<String, Object?>, w))
          .toList();
      final ids = <String>{};
      for (final d in deadlines) {
        if (!ids.add(d.id)) {
          throw RulePackFormatException('$w: duplicate deadline "${d.id}"');
        }
      }
      final sources = _req<List<Object?>>(p, 'sources', w).map((e) {
        final s = e as Map<String, Object?>;
        return RuleSource(
          _req<String>(s, 'title', '$w.sources'),
          _req<String>(s, 'url', '$w.sources'),
        );
      }).toList();
      programs.add(
        Program(
          id: id,
          stateCode: state,
          stateName: stateName,
          name: _req<String>(p, 'name', w),
          summary: _req<String>(p, 'summary', w),
          agency: _req<String>(p, 'agency', w),
          agencyShort: _req<String>(p, 'agencyShort', w),
          authority: _strings(p, 'authority', w),
          reportTo: _req<String>(p, 'reportTo', w),
          causes: List.unmodifiable(causes.map(Cause.fromId)),
          lossKinds: List.unmodifiable(kinds.map(LossKind.fromId)),
          deadlines: List.unmodifiable(deadlines),
          notices: _strings(p, 'notices', w),
          requiredDocuments: _strings(p, 'requiredDocuments', w),
          valuation: ValuationRule.fromJson(
            _req<Map<String, Object?>>(p, 'valuation', w),
            w,
          ),
          sources: List.unmodifiable(sources),
          reviewedOn: reviewed,
          disclaimer: disclaimer,
        ),
      );
    }
    if (programs.isEmpty) {
      throw RulePackFormatException('$where: no programs');
    }
    return RulePack(
      stateCode: state,
      stateName: stateName,
      reviewedOn: reviewed,
      disclaimer: disclaimer,
      programs: List.unmodifiable(programs),
    );
  }

  final String stateCode;
  final String stateName;
  final DateTime reviewedOn;
  final String disclaimer;
  final List<Program> programs;
}

/// Every loaded rule pack, keyed by state.
class RuleCatalog {
  RuleCatalog(Iterable<RulePack> packs)
    : packs = List.unmodifiable(
        packs.toList()..sort((a, b) => a.stateName.compareTo(b.stateName)),
      );

  final List<RulePack> packs;

  RulePack? pack(String stateCode) {
    for (final p in packs) {
      if (p.stateCode == stateCode) return p;
    }
    return null;
  }

  Program? program(String? id) {
    if (id == null) return null;
    for (final pack in packs) {
      for (final p in pack.programs) {
        if (p.id == id) return p;
      }
    }
    return null;
  }

  /// Programs in [stateCode] that cover [cause] and [kind].
  List<Program> programsFor(String stateCode, Cause cause, LossKind kind) => [
    for (final p in pack(stateCode)?.programs ?? const <Program>[])
      if (p.covers(cause, kind)) p,
  ];

  /// The best program for a new loss, or null when no rule pack covers it.
  Program? suggest(String stateCode, Cause cause, LossKind kind) {
    final matches = programsFor(stateCode, cause, kind);
    return matches.isEmpty ? null : matches.first;
  }
}
