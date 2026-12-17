# Changelog

All notable changes to Gameloss are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). Each release also
carries a build number (the `+N` in `pubspec.yaml`) that goes up by one with
every release.

## [Unreleased]

## [1.0.0] - 2026-12-17

The first release: the evidence and the clock for wildlife damage claims,
from the first carcass photo to the payment.

### Added

- **Losses** for livestock killed or injured by wolves, grizzly and black
  bears and mountain lions, and for crops, forage and property damaged by
  elk, deer, pronghorn, moose, bison, bighorn sheep and game birds.
- **Guided evidence capture**: step-by-step photo prompts at the carcass
  (scene, whole carcass, ear tag or brand, bite marks, bleeding under the
  hide, tracks, struggle and drag marks) and in the field (field, damaged
  plants, sign, undamaged comparison, animals).
- **Tamper-evident evidence ledger**: every photo is stamped with time and
  GPS, hashed with SHA-256 on capture and chained to the entry before it.
  An integrity check re-hashes every file. Photos are retracted, never
  deleted, so the chain stays whole.
- **Deadline clock** for every loss, driven by state rule packs: a countdown
  to each deadline, a prompt to call the warden while the scene is fresh,
  and warnings when a claim was mailed without proof of delivery.
- **Deadline reminders** a week, two days and one day before each deadline
  and on the morning it is due (Android, iOS, macOS and Windows).
- **Timeline** of reports, notices, investigations, deliveries, decisions,
  appeals, arbitration and payments, which also drives the deadlines.
- **Head counts** from turnout to shipping: removed animals, known deaths,
  range counts and shipping counts with weights, showing missing animals,
  missing beyond normal loss, and pounds lost to lighter calves.
- **Value worksheet** using each state's price rules: per-head caps,
  missing-animal multipliers (Wyoming 3.5 and 7, Colorado ratio claims),
  a weight × price-per-hundredweight calculator, and warnings for prices
  without a source or with the wrong date.
- **Claim packet**: a PDF summary plus the original photos, a JSON manifest,
  `SHA256SUMS` and `VERIFY.txt` in one ZIP, so an agency can check with
  standard tools that nothing changed since capture.
- **Rule packs** for Wyoming (WGFD game damage, Chapter 28) and Colorado
  (CPW wolf depredation and game damage, Chapter W-17), as Apache-2.0 JSON
  data with a citation and source link for every rule.
- Claimant profile and agency contacts with one-tap calling.
- Offline-first storage in SQLite on the device; nothing is sent anywhere.
- Builds for Android, iOS, macOS, Windows and Linux.
- CI on every push (format, analyze, test, five platform builds) and a
  tag-driven release pipeline with checksums.

[Unreleased]: https://github.com/lobojoel2003/Gameloss/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/lobojoel2003/Gameloss/releases/tag/v1.0.0
