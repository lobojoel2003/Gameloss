/// The guided photo steps shown at a carcass or a damaged field.
library;

import 'enums.dart';

/// One guided photo step.
class EvidenceStep {
  const EvidenceStep({
    required this.key,
    required this.title,
    required this.prompt,
    required this.tips,
    this.required = false,
  });

  final String key;
  final String title;

  /// What to photograph.
  final String prompt;

  /// How to photograph it so an investigator can use it.
  final List<String> tips;

  /// Steps an investigator will almost always ask for.
  final bool required;
}

const _scale =
    'Put something of known size in the frame: a pocketknife, glove, '
    'ear tag or a ruler.';

const livestockSteps = <EvidenceStep>[
  EvidenceStep(
    key: 'scene',
    title: 'The scene',
    prompt:
        'Stand 10 to 15 paces back and show the carcass in its '
        'surroundings, with a landmark or the skyline.',
    tips: [
      'Take this first, before anyone walks around the carcass.',
      'Turn slowly and take one photo in each direction.',
    ],
    required: true,
  ),
  EvidenceStep(
    key: 'carcass',
    title: 'Whole carcass',
    prompt: 'The whole animal from both sides, with nothing cropped off.',
    tips: [
      'Do not move or skin the carcass before the warden arrives unless '
          'they ask you to.',
      'Cover it with a tarp and weigh the edges down to keep scavengers '
          'and sun off.',
    ],
    required: true,
  ),
  EvidenceStep(
    key: 'identity',
    title: 'Ear tag or brand',
    prompt:
        'Ear tag, brand, tattoo or any mark that ties the animal to '
        'your herd.',
    tips: ['Get close enough that the number can be read.'],
    required: true,
  ),
  EvidenceStep(
    key: 'bite_marks',
    title: 'Bite marks and wounds',
    prompt:
        'Every bite mark, tooth puncture and claw mark: throat, '
        'hindquarters, flanks and head.',
    tips: [_scale, 'Shoot straight on and fill the frame with the wound.'],
    required: true,
  ),
  EvidenceStep(
    key: 'hemorrhage',
    title: 'Bleeding under the hide',
    prompt:
        'If the investigator skins the carcass, photograph the bruising '
        'and bleeding under each bite. It shows the animal was alive when '
        'attacked.',
    tips: [_scale],
  ),
  EvidenceStep(
    key: 'tracks',
    title: 'Tracks and scat',
    prompt: 'Tracks, scat and hair near the carcass and along the trail.',
    tips: [
      _scale,
      'Shoot from directly above with the light coming from the side.',
    ],
    required: true,
  ),
  EvidenceStep(
    key: 'struggle',
    title: 'Struggle and drag marks',
    prompt:
        'Trampled ground, blood trail, drag marks, scattered hair and '
        'where the animal was cached or buried.',
    tips: ['Show where the struggle started and where it ended.'],
  ),
  EvidenceStep(
    key: 'other',
    title: 'Anything else',
    prompt:
        'Other animals hurt, damaged fences, the herd scattered, or the '
        'predator itself.',
    tips: ['Add a note to say what each photo shows.'],
  ),
];

const cropSteps = <EvidenceStep>[
  EvidenceStep(
    key: 'field',
    title: 'The field',
    prompt:
        'The damaged field from its edge, with a landmark so the field '
        'can be identified.',
    tips: ['Take one photo from each side of the damage.'],
    required: true,
  ),
  EvidenceStep(
    key: 'damage',
    title: 'Damaged plants',
    prompt:
        'Close-ups of browsed, trampled or bedded-down plants and '
        'damaged stacks or bales.',
    tips: [_scale],
    required: true,
  ),
  EvidenceStep(
    key: 'sign',
    title: 'Tracks, droppings and beds',
    prompt: 'Tracks, droppings and beds that show which animal did it.',
    tips: [_scale],
    required: true,
  ),
  EvidenceStep(
    key: 'comparison',
    title: 'Undamaged comparison',
    prompt: 'An undamaged part of the same field, for comparing the yield.',
    tips: ['Use the same distance and angle as the damaged photos.'],
    required: true,
  ),
  EvidenceStep(
    key: 'animals',
    title: 'Animals in the field',
    prompt: 'The animals themselves, in or near the field.',
    tips: ['A count of the animals in a note helps the damage estimate.'],
  ),
  EvidenceStep(
    key: 'other',
    title: 'Anything else',
    prompt:
        'Fences, irrigation equipment, stackyards or anything else '
        'damaged.',
    tips: ['Add a note to say what each photo shows.'],
  ),
];

const propertySteps = <EvidenceStep>[
  EvidenceStep(
    key: 'overview',
    title: 'Overview',
    prompt: 'The damaged property and where it is.',
    tips: ['Include a landmark.'],
    required: true,
  ),
  EvidenceStep(
    key: 'damage',
    title: 'The damage',
    prompt: 'Close-ups of each item that was damaged.',
    tips: [_scale],
    required: true,
  ),
  EvidenceStep(
    key: 'sign',
    title: 'Tracks and hair',
    prompt: 'Tracks, hair or droppings that show which animal did it.',
    tips: [_scale],
  ),
  EvidenceStep(
    key: 'other',
    title: 'Anything else',
    prompt: 'Repairs, receipts or anything else that supports the claim.',
    tips: ['Add a note to say what each photo shows.'],
  ),
];

List<EvidenceStep> stepsFor(LossKind kind) => switch (kind) {
  LossKind.livestock => livestockSteps,
  LossKind.crop => cropSteps,
  LossKind.property => propertySteps,
};

EvidenceStep stepByKey(LossKind kind, String key) =>
    stepsFor(kind)
        .firstWhere((s) => s.key == key, orElse: () => stepsFor(kind).last);
