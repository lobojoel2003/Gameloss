/// Fixed vocabularies shared by the database, the rule packs and the UI.
///
/// Every value has a stable [id] that is written to SQLite and used in the
/// rule-pack JSON files, so renaming a Dart identifier never breaks stored
/// data.
library;

/// What kind of loss a record describes.
enum LossKind {
  livestock('livestock', 'Livestock'),
  crop('crop', 'Crops & forage'),
  property('property', 'Property');

  const LossKind(this.id, this.label);
  final String id;
  final String label;

  static LossKind fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => livestock);
}

/// The wild animal believed to have caused a loss.
enum Cause {
  wolf('wolf', 'Gray wolf', true),
  grizzlyBear('grizzly_bear', 'Grizzly bear', true),
  blackBear('black_bear', 'Black bear', true),
  mountainLion('mountain_lion', 'Mountain lion', true),
  elk('elk', 'Elk', false),
  deer('deer', 'Deer', false),
  pronghorn('pronghorn', 'Pronghorn', false),
  moose('moose', 'Moose', false),
  bison('bison', 'Bison', false),
  bighornSheep('bighorn_sheep', 'Bighorn sheep', false),
  gameBird('game_bird', 'Game birds', false),
  other('other', 'Other or unknown', false);

  const Cause(this.id, this.label, this.isPredator);
  final String id;
  final String label;

  /// Predators kill livestock; the others mostly eat crops and forage.
  final bool isPredator;

  static Cause fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => other);
}

/// Age and sex class of an animal, used to pick the valuation rule.
enum LivestockClass {
  calf('calf', 'Calf', 'Calves', true),
  yearling('yearling', 'Yearling', 'Yearlings', false),
  cow('cow', 'Cow', 'Cows', false),
  bull('bull', 'Bull', 'Bulls', false),
  lamb('lamb', 'Lamb', 'Lambs', true),
  ewe('ewe', 'Ewe', 'Ewes', false),
  ram('ram', 'Ram', 'Rams', false),
  kid('kid', 'Kid', 'Kids', true),
  goat('goat', 'Goat', 'Goats', false),
  foal('foal', 'Foal', 'Foals', true),
  horse('horse', 'Horse', 'Horses', false),
  workingDog('working_dog', 'Working dog', 'Working dogs', false),
  other('other', 'Other', 'Other', false);

  const LivestockClass(this.id, this.label, this.plural, this.isYoung);
  final String id;
  final String label;
  final String plural;

  /// Young of the year (valued at weaning weight in most states).
  final bool isYoung;

  static LivestockClass? tryFromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// The kind of herd being tracked from turnout to shipping.
enum HerdSpecies {
  cowCalf(
    'cow_calf',
    'Cow-calf pairs',
    'Cows',
    'Calves',
    [LivestockClass.cow, LivestockClass.bull],
    [LivestockClass.calf],
  ),
  yearlings('yearlings', 'Yearling cattle', 'Yearlings', null, [
    LivestockClass.yearling,
  ], []),
  sheep(
    'sheep',
    'Ewe-lamb pairs',
    'Ewes',
    'Lambs',
    [LivestockClass.ewe, LivestockClass.ram],
    [LivestockClass.lamb],
  ),
  goats(
    'goats',
    'Goats',
    'Does',
    'Kids',
    [LivestockClass.goat],
    [LivestockClass.kid],
  ),
  horses(
    'horses',
    'Horses',
    'Horses',
    'Foals',
    [LivestockClass.horse],
    [LivestockClass.foal],
  );

  const HerdSpecies(
    this.id,
    this.label,
    this.adultLabel,
    this.youngLabel,
    this.adultClasses,
    this.youngClasses,
  );
  final String id;
  final String label;
  final String adultLabel;

  /// Null when the herd has no young of the year (e.g. yearlings).
  final String? youngLabel;
  final List<LivestockClass> adultClasses;
  final List<LivestockClass> youngClasses;

  bool get hasYoung => youngLabel != null;

  static HerdSpecies fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => cowCalf);
}

/// Entries in a herd's count book.
enum CountKind {
  turnout('turnout', 'Turnout', 'Animals put out on the allotment or pasture'),
  tally('tally', 'Range count', 'A count taken during the season'),
  removed('removed', 'Removed early', 'Sold, moved or brought home early'),
  knownDeath(
    'known_death',
    'Known death (not wildlife)',
    'Disease, poison plants, lightning, calving losses',
  ),
  shipping(
    'shipping',
    'Gather / shipping',
    'The count at the end of the season',
  );

  const CountKind(this.id, this.label, this.help);
  final String id;
  final String label;
  final String help;

  static CountKind fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => tally);
}

/// Something that happened on the way from the carcass to the payment.
enum EventType {
  report('report', 'Reported to the agency'),
  noticeForm('notice_form', 'Written notice of loss filed'),
  investigation('investigation', 'Agency investigation'),
  contact('contact', 'Other contact'),
  claimSent('claim_sent', 'Claim sent'),
  claimReceived('claim_received', 'Claim received by the agency'),
  decision('decision', 'Decision received'),
  appealSent('appeal_sent', 'Appeal sent'),
  appealReceived('appeal_received', 'Appeal received by the agency'),
  arbitrationRequested('arbitration_requested', 'Arbitration requested'),
  arbitrationDecision('arbitration_decision', 'Arbitration decision'),
  payment('payment', 'Payment received'),
  note('note', 'Note');

  const EventType(this.id, this.label);
  final String id;
  final String label;

  /// Events that carry a dollar amount.
  bool get hasAmount =>
      this == decision || this == payment || this == arbitrationDecision;

  /// Events that are a contact with somebody at the agency.
  bool get isContact =>
      this == report ||
      this == noticeForm ||
      this == investigation ||
      this == contact;

  /// Events that are a delivery that should carry a tracking number.
  bool get isDelivery =>
      this == claimSent || this == appealSent || this == noticeForm;

  static EventType fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => note);

  static EventType? tryFromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// How a report or delivery was made.
enum ContactMethod {
  phone('phone', 'Phone call'),
  inPerson('in_person', 'In person'),
  voicemail('voicemail', 'Voicemail'),
  text('text', 'Text message'),
  email('email', 'Email'),
  portal('portal', 'Online portal'),
  certifiedMail('certified_mail', 'Certified mail'),
  trackedCourier('tracked_courier', 'Tracked courier'),
  handDelivery('hand_delivery', 'Hand delivery'),
  firstClassMail('first_class_mail', 'First-class mail (untracked)'),
  other('other', 'Other');

  const ContactMethod(this.id, this.label);
  final String id;
  final String label;

  /// Whether the method leaves proof that the agency received it.
  bool get provesReceipt =>
      this == certifiedMail ||
      this == trackedCourier ||
      this == handDelivery ||
      this == portal ||
      this == email;

  static ContactMethod? tryFromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// The agency's finding about the cause of a loss.
enum Finding {
  pending('pending', 'Awaiting investigation'),
  confirmed('confirmed', 'Confirmed'),
  probable('probable', 'Probable'),
  possible('possible', 'Possible'),
  unconfirmed('unconfirmed', 'Unconfirmed'),
  notWildlife('not_wildlife', 'Not wildlife');

  const Finding(this.id, this.label);
  final String id;
  final String label;

  static Finding fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => pending);
}

/// Where a loss stands, derived from its timeline.
enum LossStage {
  documenting('Documenting'),
  reported('Reported'),
  claimFiled('Claim filed'),
  decided('Decision received'),
  disputed('Under appeal'),
  paid('Paid'),
  closed('Closed');

  const LossStage(this.label);
  final String label;
}

/// Kinds of line on the value worksheet.
enum LineKind {
  confirmed('confirmed', 'Confirmed loss'),
  missing('missing', 'Missing animals'),
  injured('injured', 'Injured animals'),
  veterinary('veterinary', 'Veterinary & necropsy'),
  weightLoss('weight_loss', 'Reduced weights'),
  crop('crop', 'Crops'),
  forage('forage', 'Forage & pasture'),
  property('property', 'Property & fences'),
  other('other', 'Other');

  const LineKind(this.id, this.label);
  final String id;
  final String label;

  static LineKind fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => other);
}

/// Units used on worksheet lines.
enum Unit {
  head('head', 'head'),
  lb('lb', 'lb'),
  cwt('cwt', 'cwt'),
  ton('ton', 'ton'),
  bushel('bu', 'bu'),
  acre('acre', 'acre'),
  aum('aum', 'AUM'),
  each('each', 'each'),
  hour('hour', 'hour'),
  dollars('usd', r'$');

  const Unit(this.id, this.label);
  final String id;
  final String label;

  static Unit fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => each);
}

/// How a missing-animal multiplier is applied.
enum FactorMode {
  /// Paid head = confirmed x factor, including the confirmed animals
  /// themselves (Wyoming).
  total('total'),

  /// Paid missing head = confirmed x factor, on top of the confirmed animals
  /// (Colorado ratio claims).
  additional('additional');

  const FactorMode(this.id);
  final String id;

  static FactorMode fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => total);
}

/// Where a piece of evidence came from.
enum EvidenceSource {
  camera('camera', 'Taken in Gameloss'),
  library('library', 'Imported from the photo library'),
  file('file', 'Imported file');

  const EvidenceSource(this.id, this.label);
  final String id;
  final String label;

  static EvidenceSource fromId(String? id) =>
      values.firstWhere((v) => v.id == id, orElse: () => file);
}
