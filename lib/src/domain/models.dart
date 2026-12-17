/// Plain data records stored in SQLite.
///
/// Times are stored as UTC ISO-8601 strings and exposed as local [DateTime]s.
library;

import 'enums.dart';

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toLocal();
String? _iso(DateTime? d) => d?.toUtc().toIso8601String();
double? _double(Object? v) => (v as num?)?.toDouble();
int? _int(Object? v) => (v as num?)?.toInt();
String? _blank(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

/// The claimant: who owns the animals and fields.
class RanchProfile {
  const RanchProfile({
    this.ownerName,
    this.operationName,
    this.address,
    this.phone,
    this.email,
    this.brand,
    this.defaultState,
    this.remindersEnabled = true,
  });

  final String? ownerName;
  final String? operationName;
  final String? address;
  final String? phone;
  final String? email;
  final String? brand;
  final String? defaultState;
  final bool remindersEnabled;

  bool get isEmpty => ownerName == null && operationName == null;

  String get displayName => operationName ?? ownerName ?? 'Your operation';

  RanchProfile copyWith({
    String? ownerName,
    String? operationName,
    String? address,
    String? phone,
    String? email,
    String? brand,
    String? defaultState,
    bool? remindersEnabled,
  }) => RanchProfile(
    ownerName: ownerName ?? this.ownerName,
    operationName: operationName ?? this.operationName,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    brand: brand ?? this.brand,
    defaultState: defaultState ?? this.defaultState,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
  );

  Map<String, Object?> toMap() => {
    'id': 1,
    'owner_name': _blank(ownerName),
    'operation_name': _blank(operationName),
    'address': _blank(address),
    'phone': _blank(phone),
    'email': _blank(email),
    'brand': _blank(brand),
    'default_state': defaultState,
    'reminders_enabled': remindersEnabled ? 1 : 0,
  };

  factory RanchProfile.fromMap(Map<String, Object?> m) => RanchProfile(
    ownerName: m['owner_name'] as String?,
    operationName: m['operation_name'] as String?,
    address: m['address'] as String?,
    phone: m['phone'] as String?,
    email: m['email'] as String?,
    brand: m['brand'] as String?,
    defaultState: m['default_state'] as String?,
    remindersEnabled: (m['reminders_enabled'] as int? ?? 1) == 1,
  );
}

/// Somebody at the agency: the local warden, damage biologist or office.
class AgencyContact {
  const AgencyContact({
    this.id,
    required this.stateCode,
    required this.name,
    this.role,
    this.phone,
    this.email,
  });

  final int? id;
  final String stateCode;
  final String name;
  final String? role;
  final String? phone;
  final String? email;

  Map<String, Object?> toMap() => {
    'id': id,
    'state_code': stateCode,
    'name': name.trim(),
    'role': _blank(role),
    'phone': _blank(phone),
    'email': _blank(email),
  };

  factory AgencyContact.fromMap(Map<String, Object?> m) => AgencyContact(
    id: m['id'] as int?,
    stateCode: m['state_code'] as String,
    name: m['name'] as String,
    role: m['role'] as String?,
    phone: m['phone'] as String?,
    email: m['email'] as String?,
  );
}

/// A group of animals tracked from turnout to shipping.
class Herd {
  const Herd({
    this.id,
    required this.name,
    required this.species,
    required this.seasonYear,
    this.stateCode,
    this.allotment,
    this.openRange = true,
    this.normalLossPct,
    this.referenceWeightLb,
    this.notes,
    this.archived = false,
  });

  final int? id;
  final String name;
  final HerdSpecies species;
  final int seasonYear;
  final String? stateCode;

  /// Allotment, pasture or range name.
  final String? allotment;

  /// Open range or rough country where carcasses are hard to find.
  final bool openRange;

  /// Typical yearly death loss from causes other than wildlife, in percent.
  final double? normalLossPct;

  /// Typical shipping weight of the young (or the adults when the herd has
  /// no young), averaged over prior years, in pounds.
  final double? referenceWeightLb;
  final String? notes;
  final bool archived;

  Herd copyWith({int? id}) => Herd(
    id: id ?? this.id,
    name: name,
    species: species,
    seasonYear: seasonYear,
    stateCode: stateCode,
    allotment: allotment,
    openRange: openRange,
    normalLossPct: normalLossPct,
    referenceWeightLb: referenceWeightLb,
    notes: notes,
    archived: archived,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name.trim(),
    'species': species.id,
    'season_year': seasonYear,
    'state_code': stateCode,
    'allotment': _blank(allotment),
    'open_range': openRange ? 1 : 0,
    'normal_loss_pct': normalLossPct,
    'reference_weight_lb': referenceWeightLb,
    'notes': _blank(notes),
    'archived': archived ? 1 : 0,
  };

  factory Herd.fromMap(Map<String, Object?> m) => Herd(
    id: m['id'] as int?,
    name: m['name'] as String,
    species: HerdSpecies.fromId(m['species'] as String?),
    seasonYear: m['season_year'] as int,
    stateCode: m['state_code'] as String?,
    allotment: m['allotment'] as String?,
    openRange: (m['open_range'] as int? ?? 1) == 1,
    normalLossPct: _double(m['normal_loss_pct']),
    referenceWeightLb: _double(m['reference_weight_lb']),
    notes: m['notes'] as String?,
    archived: (m['archived'] as int? ?? 0) == 1,
  );
}

/// One entry in a herd's count book.
class HerdCount {
  const HerdCount({
    this.id,
    required this.herdId,
    required this.countedOn,
    required this.kind,
    this.adults = 0,
    this.young = 0,
    this.youngAvgWeightLb,
    this.adultAvgWeightLb,
    this.notes,
  });

  final int? id;
  final int herdId;
  final DateTime countedOn;
  final CountKind kind;
  final int adults;
  final int young;
  final double? youngAvgWeightLb;
  final double? adultAvgWeightLb;
  final String? notes;

  Map<String, Object?> toMap() => {
    'id': id,
    'herd_id': herdId,
    'counted_on': _iso(countedOn),
    'kind': kind.id,
    'adults': adults,
    'young': young,
    'young_avg_weight_lb': youngAvgWeightLb,
    'adult_avg_weight_lb': adultAvgWeightLb,
    'notes': _blank(notes),
  };

  factory HerdCount.fromMap(Map<String, Object?> m) => HerdCount(
    id: m['id'] as int?,
    herdId: m['herd_id'] as int,
    countedOn: _date(m['counted_on'])!,
    kind: CountKind.fromId(m['kind'] as String?),
    adults: _int(m['adults']) ?? 0,
    young: _int(m['young']) ?? 0,
    youngAvgWeightLb: _double(m['young_avg_weight_lb']),
    adultAvgWeightLb: _double(m['adult_avg_weight_lb']),
    notes: m['notes'] as String?,
  );
}

/// A single loss: one or more carcasses, or one damaged field.
class Loss {
  const Loss({
    this.id,
    required this.title,
    required this.kind,
    required this.cause,
    required this.stateCode,
    this.programId,
    required this.discoveredAt,
    this.lastDamageAt,
    this.latitude,
    this.longitude,
    this.locationNote,
    this.herdId,
    this.livestockClass,
    this.headDead = 0,
    this.headInjured = 0,
    this.cropType,
    this.acresAffected,
    this.description,
    this.finding = Finding.pending,
    this.closed = false,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final LossKind kind;
  final Cause cause;
  final String stateCode;

  /// Rule-pack program the claim is filed under; null when none applies.
  final String? programId;
  final DateTime discoveredAt;

  /// When the last item of damage was discovered (continuing crop damage).
  final DateTime? lastDamageAt;
  final double? latitude;
  final double? longitude;
  final String? locationNote;
  final int? herdId;
  final LivestockClass? livestockClass;
  final int headDead;
  final int headInjured;
  final String? cropType;
  final double? acresAffected;
  final String? description;
  final Finding finding;
  final bool closed;
  final DateTime createdAt;

  bool get hasLocation => latitude != null && longitude != null;

  Loss copyWith({
    int? id,
    String? programId,
    Finding? finding,
    bool? closed,
    DateTime? lastDamageAt,
  }) => Loss(
    id: id ?? this.id,
    title: title,
    kind: kind,
    cause: cause,
    stateCode: stateCode,
    programId: programId ?? this.programId,
    discoveredAt: discoveredAt,
    lastDamageAt: lastDamageAt ?? this.lastDamageAt,
    latitude: latitude,
    longitude: longitude,
    locationNote: locationNote,
    herdId: herdId,
    livestockClass: livestockClass,
    headDead: headDead,
    headInjured: headInjured,
    cropType: cropType,
    acresAffected: acresAffected,
    description: description,
    finding: finding ?? this.finding,
    closed: closed ?? this.closed,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title.trim(),
    'kind': kind.id,
    'cause': cause.id,
    'state_code': stateCode,
    'program_id': programId,
    'discovered_at': _iso(discoveredAt),
    'last_damage_at': _iso(lastDamageAt),
    'latitude': latitude,
    'longitude': longitude,
    'location_note': _blank(locationNote),
    'herd_id': herdId,
    'livestock_class': livestockClass?.id,
    'head_dead': headDead,
    'head_injured': headInjured,
    'crop_type': _blank(cropType),
    'acres_affected': acresAffected,
    'description': _blank(description),
    'finding': finding.id,
    'closed': closed ? 1 : 0,
    'created_at': _iso(createdAt),
  };

  factory Loss.fromMap(Map<String, Object?> m) => Loss(
    id: m['id'] as int?,
    title: m['title'] as String,
    kind: LossKind.fromId(m['kind'] as String?),
    cause: Cause.fromId(m['cause'] as String?),
    stateCode: m['state_code'] as String,
    programId: m['program_id'] as String?,
    discoveredAt: _date(m['discovered_at'])!,
    lastDamageAt: _date(m['last_damage_at']),
    latitude: _double(m['latitude']),
    longitude: _double(m['longitude']),
    locationNote: m['location_note'] as String?,
    herdId: m['herd_id'] as int?,
    livestockClass: LivestockClass.tryFromId(m['livestock_class'] as String?),
    headDead: _int(m['head_dead']) ?? 0,
    headInjured: _int(m['head_injured']) ?? 0,
    cropType: m['crop_type'] as String?,
    acresAffected: _double(m['acres_affected']),
    description: m['description'] as String?,
    finding: Finding.fromId(m['finding'] as String?),
    closed: (m['closed'] as int? ?? 0) == 1,
    createdAt: _date(m['created_at'])!,
  );
}

/// A photo or file in a loss's evidence ledger.
///
/// Entries are append-only. Each one stores the SHA-256 of the file and an
/// [entryHash] that chains it to the previous entry, so a changed file, a
/// changed time or location, or a deleted entry can all be detected.
class Evidence {
  const Evidence({
    this.id,
    required this.lossId,
    required this.seq,
    required this.step,
    required this.filePath,
    required this.sha256,
    required this.sizeBytes,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.accuracyM,
    this.altitudeM,
    required this.source,
    this.note,
    required this.prevHash,
    required this.entryHash,
    this.retractedAt,
    this.retractReason,
  });

  final int? id;
  final int lossId;

  /// 1-based position in this loss's ledger.
  final int seq;

  /// Guided step key, e.g. `bite_marks`.
  final String step;

  /// Path relative to the app's evidence directory.
  final String filePath;
  final String sha256;
  final int sizeBytes;
  final DateTime capturedAt;
  final double? latitude;
  final double? longitude;
  final double? accuracyM;
  final double? altitudeM;
  final EvidenceSource source;
  final String? note;
  final String prevHash;
  final String entryHash;
  final DateTime? retractedAt;
  final String? retractReason;

  bool get hasLocation => latitude != null && longitude != null;
  bool get retracted => retractedAt != null;

  Map<String, Object?> toMap() => {
    'id': id,
    'loss_id': lossId,
    'seq': seq,
    'step': step,
    'file_path': filePath,
    'sha256': sha256,
    'size_bytes': sizeBytes,
    'captured_at': _iso(capturedAt),
    'latitude': latitude,
    'longitude': longitude,
    'accuracy_m': accuracyM,
    'altitude_m': altitudeM,
    'source': source.id,
    'note': _blank(note),
    'prev_hash': prevHash,
    'entry_hash': entryHash,
    'retracted_at': _iso(retractedAt),
    'retract_reason': _blank(retractReason),
  };

  factory Evidence.fromMap(Map<String, Object?> m) => Evidence(
    id: m['id'] as int?,
    lossId: m['loss_id'] as int,
    seq: m['seq'] as int,
    step: m['step'] as String,
    filePath: m['file_path'] as String,
    sha256: m['sha256'] as String,
    sizeBytes: m['size_bytes'] as int,
    capturedAt: _date(m['captured_at'])!,
    latitude: _double(m['latitude']),
    longitude: _double(m['longitude']),
    accuracyM: _double(m['accuracy_m']),
    altitudeM: _double(m['altitude_m']),
    source: EvidenceSource.fromId(m['source'] as String?),
    note: m['note'] as String?,
    prevHash: m['prev_hash'] as String,
    entryHash: m['entry_hash'] as String,
    retractedAt: _date(m['retracted_at']),
    retractReason: m['retract_reason'] as String?,
  );
}

/// One step on the timeline from report to payment.
class LossEvent {
  const LossEvent({
    this.id,
    required this.lossId,
    required this.type,
    required this.occurredAt,
    this.method,
    this.party,
    this.reference,
    this.amount,
    this.outcome,
    this.notes,
  });

  final int? id;
  final int lossId;
  final EventType type;
  final DateTime occurredAt;
  final ContactMethod? method;

  /// Who was contacted or who decided, e.g. "Warden J. Smith".
  final String? party;

  /// Case number, tracking number or check number.
  final String? reference;
  final double? amount;

  /// Investigation finding id or decision outcome.
  final String? outcome;
  final String? notes;

  Map<String, Object?> toMap() => {
    'id': id,
    'loss_id': lossId,
    'type': type.id,
    'occurred_at': _iso(occurredAt),
    'method': method?.id,
    'party': _blank(party),
    'reference': _blank(reference),
    'amount': amount,
    'outcome': _blank(outcome),
    'notes': _blank(notes),
  };

  factory LossEvent.fromMap(Map<String, Object?> m) => LossEvent(
    id: m['id'] as int?,
    lossId: m['loss_id'] as int,
    type: EventType.fromId(m['type'] as String?),
    occurredAt: _date(m['occurred_at'])!,
    method: ContactMethod.tryFromId(m['method'] as String?),
    party: m['party'] as String?,
    reference: m['reference'] as String?,
    amount: _double(m['amount']),
    outcome: m['outcome'] as String?,
    notes: m['notes'] as String?,
  );
}

/// A line on a claim's value worksheet.
class WorksheetLine {
  const WorksheetLine({
    this.id,
    required this.lossId,
    required this.kind,
    required this.description,
    this.livestockClass,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    this.factor,
    this.factorMode,
    this.basisCount,
    this.priceSource,
    this.priceDate,
    this.sortOrder = 0,
  });

  final int? id;
  final int lossId;
  final LineKind kind;
  final String description;
  final LivestockClass? livestockClass;

  /// For [LineKind.missing], the documented number of missing animals.
  final double quantity;
  final Unit unit;
  final double unitPrice;

  /// Missing-animal multiplier from the rule pack (missing lines only).
  final double? factor;
  final FactorMode? factorMode;

  /// Confirmed kills the multiplier is applied to (missing lines only).
  final int? basisCount;

  /// Where the price came from, e.g. a sale barn report.
  final String? priceSource;
  final DateTime? priceDate;
  final int sortOrder;

  bool get usesFactor =>
      kind == LineKind.missing && factor != null && basisCount != null;

  Map<String, Object?> toMap() => {
    'id': id,
    'loss_id': lossId,
    'kind': kind.id,
    'description': description.trim(),
    'livestock_class': livestockClass?.id,
    'quantity': quantity,
    'unit': unit.id,
    'unit_price': unitPrice,
    'factor': factor,
    'factor_mode': factorMode?.id,
    'basis_count': basisCount,
    'price_source': _blank(priceSource),
    'price_date': _iso(priceDate),
    'sort_order': sortOrder,
  };

  factory WorksheetLine.fromMap(Map<String, Object?> m) => WorksheetLine(
    id: m['id'] as int?,
    lossId: m['loss_id'] as int,
    kind: LineKind.fromId(m['kind'] as String?),
    description: m['description'] as String,
    livestockClass: LivestockClass.tryFromId(m['livestock_class'] as String?),
    quantity: _double(m['quantity']) ?? 0,
    unit: Unit.fromId(m['unit'] as String?),
    unitPrice: _double(m['unit_price']) ?? 0,
    factor: _double(m['factor']),
    factorMode: m['factor_mode'] == null
        ? null
        : FactorMode.fromId(m['factor_mode'] as String?),
    basisCount: _int(m['basis_count']),
    priceSource: m['price_source'] as String?,
    priceDate: _date(m['price_date']),
    sortOrder: _int(m['sort_order']) ?? 0,
  );
}
