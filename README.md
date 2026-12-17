<p align="center">
  <img src="docs/brand/banner.jpg" alt="Gameloss: wildlife damage claims for farmers and ranchers" width="100%">
</p>

<p align="center">
  <a href="https://github.com/lobojoel2003/Gameloss/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/lobojoel2003/Gameloss/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/lobojoel2003/Gameloss/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/lobojoel2003/Gameloss?label=release&color=3D5A40"></a>
  <a href="LICENSE"><img alt="App license: GPL-3.0" src="https://img.shields.io/badge/app-GPL--3.0-B5652B"></a>
  <a href="assets/rules/LICENSE"><img alt="Rule data license: Apache-2.0" src="https://img.shields.io/badge/rule%20data-Apache--2.0-4F7A94"></a>
  <img alt="Flutter 3.50" src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter">
  <img alt="Platforms" src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-8FA58A">
</p>

# Gameloss

**Gameloss keeps the evidence and the clock for each wildlife damage claim,
from the first carcass photo to the payment.**

Western states pay farmers and ranchers for crops eaten by elk and deer and
for livestock killed by wolves and grizzlies, but only when a claim meets
strict deadlines and proof rules. In Wyoming the owner must report damage
within 15 days, file a verified claim within 60 days and appeal within 30,
and a missed deadline cannot be appealed
([Wyoming rule](https://www.law.cornell.edu/regulations/wyoming/040-28-Wyo-Code-R-SS-28-5)).
Gameloss guides the photos at the carcass, keeps every deadline in front of
you, backs missing-animal claims with head counts, works out the claim's
value under the state's price rules, and builds a packet the agency can
verify.

<p align="center">
  <img src="docs/screenshots/showcase.jpg" alt="The clock, guided evidence, value worksheet, head counts and timeline screens" width="100%">
</p>

## Contents

- [Why it exists](#why-it-exists)
- [What it does](#what-it-does)
- [From the carcass to the check](#from-the-carcass-to-the-check)
- [Supported states](#supported-states)
- [The claim packet](#the-claim-packet)
- [Install](#install)
- [Build from source](#build-from-source)
- [How the code is organised](#how-the-code-is-organised)
- [Versions, releases and CI/CD](#versions-releases-and-cicd)
- [Privacy](#privacy)
- [Contributing](#contributing)
- [License](#license)

## Why it exists

- Wyoming paid **$958,484** for grizzly kills in fiscal 2025 against a
  $500,000 base damage budget, and its whole damage program cost
  $3.29 million
  ([Cowboy State Daily](https://cowboystatedaily.com/2026/09/17/grizzly-predation-cost-nearly-1-million-in-25-double-fish-and-games-budget/)).
- Colorado's wolf damage for 2025 came to about **$1.07 million** against a
  $350,000 yearly appropriation
  ([Colorado Politics](https://www.coloradopolitics.com/2026/05/06/colorado-wolf-depredation-claims-exceed-1-07-million-far-exceeding-budget-estimates/)).
  Claims cover missing cattle presumed taken, low weights and necropsies,
  and several were reduced or settled for less than filed
  ([Colorado Politics, 2025](https://www.coloradopolitics.com/2025/06/06/colorado-ranchers-claim-nearly-650k-in-wolf-attacks-but-cpw-data-shows-discrepancies-2113c8e1-c9c1-42f8-b6ac-50c4a729c8eb/)).
- Claims go to the state on its own forms, and Wyoming's rule warns that
  postal services "are not agents of the Department", so delivery is the
  owner's problem. We found no app that tracks a loss through a state
  claim; GitHub has only research code on depredation, such as
  [Wolf_Depredation_Hotspots](https://github.com/oksanagrente/Wolf_Depredation_Hotspots).

The money is there, but it goes to the claims with the best evidence, filed
on time, valued by the rules. That is what Gameloss is for.

## What it does

| | |
| --- | --- |
| **Guided evidence** | At the carcass, step-by-step prompts for the scene, the whole carcass, ear tag or brand, bite marks, bleeding under the hide, tracks and drag marks, each with tips an investigator would give. In a damaged field: the field, damaged plants, tracks and beds, an undamaged comparison and the animals. |
| **Tamper-evident ledger** | Each photo is stamped with time and GPS and hashed with **SHA-256** the moment it is saved. Each ledger entry hashes the file hash, time, position and the previous entry, so a changed photo, a moved time stamp or a removed entry breaks the chain. *Check integrity* re-hashes everything. |
| **The clock** | Every deadline in the state's rules, counting down, coloured by urgency, with the rule's citation. The first photo prompts you to call the warden while the evidence is fresh. Reminders arrive a week, two days and one day before each deadline. |
| **Proof of delivery** | Log how the claim was sent. Untracked mail gets a warning, and the filing deadline is only met when the agency's receipt is logged. |
| **Head counts** | A count book per herd from turnout to shipping: removed animals, known deaths, range counts and the shipping count with weights. Gameloss shows the animals unaccounted for, the share beyond your normal loss, and the pounds lost to lighter calves. |
| **Value worksheet** | Lines for confirmed kills, missing animals, injuries, vet costs, reduced weights, crops, forage and repairs, using the state's price rules: per-head caps, missing-animal multipliers, and the date prices must be taken from. Every price wants a source. |
| **Claim packet** | A PDF summary with the original photos, a manifest, `SHA256SUMS` and `VERIFY.txt`, zipped together, with a fingerprint you can quote on the cover letter. |
| **Offline and private** | Everything lives in SQLite on the device. No account, no server, no signal needed. |

## From the carcass to the check

1. **Record a loss.** Pick what happened and where; Gameloss suggests the
   state program, takes a GPS fix and starts the clock.
2. **Work through the photo steps.** Each photo is hashed and chained as it
   is saved.
3. **Call the warden.** The call card shows the deadline and calls your
   saved contact. Log the call, the notice form and the investigation.
4. **Keep counting.** Turnout, range counts and the shipping count build
   the case for missing animals and lighter calves.
5. **Value the claim.** Suggested lines come from the loss and the herd;
   the state's multipliers and caps are applied for you.
6. **Build the packet and deliver it** with proof of receipt; log the
   delivery, the decision and the payment.

## Supported states

Rule packs are plain JSON under [`assets/rules/`](assets/rules), one file per
state, with a citation and a source link for every rule. They are licensed
Apache-2.0 so anyone can reuse them.

| State | Program | Report | Claim | Dispute | Valuation |
| --- | --- | --- | --- | --- | --- |
| Wyoming | WGFD game damage (big game, trophy game, game birds) | 15 days after discovery | Delivered within 60 days after the last damage is discovered | Appeal received within 30 days of the decision | Fair market value on the date the claim is filed; calves at weaning weight; missing calves and sheep ×3.5 (grizzly, black bear, mountain lion) or ×7 (wolf) |
| Colorado | CPW wolf depredation compensation | Notice of Loss form within 10 days | Within 90 days (C.R.S. 33-3-107(2)) | Arbitration or written waiver within 10 days; judicial review within 30 days of the panel's decision | Fair market value up to $15,000 per animal; ratio claims for missing calves, sheep and yearlings |
| Colorado | CPW game damage (elk, deer, pronghorn, moose, bear, lion) | Notice of Loss form within 10 days | Within 90 days | As above | Crops and forage against historic yields |

> [!IMPORTANT]
> Gameloss keeps records; it does not give legal advice. The summaries were
> reviewed on 2026-12-17 from the rule texts, court opinions and agency
> material linked in each pack. Rules marked as taken from a secondary
> source (such as the missing-animal multipliers) show a *confirm with the
> agency* note in the app. Always confirm dates with the agency.

Missing your state? See [docs/rule-packs.md](docs/rule-packs.md) for the
format and [CONTRIBUTING.md](CONTRIBUTING.md) for how to add one.

## The claim packet

<p align="center">
  <img src="docs/sample/packet-preview.jpg" alt="Pages of a sample claim packet: claimant, loss, deadlines, timeline, worksheet, herd counts, evidence ledger and photos" width="100%">
</p>

The packet is one ZIP file:

```text
gameloss-wy-loss12-20261021.zip
├── claim-summary.pdf    claimant, loss, deadlines, timeline, worksheet,
│                        herd counts, evidence ledger, photos, signature
├── manifest.json        every record above, machine-readable
├── evidence/            the original photos, exactly as captured
├── SHA256SUMS           a hash for every file
└── VERIFY.txt           how to check it
```

Anyone can check it with standard tools:

```bash
sha256sum -c SHA256SUMS
```

The fingerprint printed on every page of the PDF is the SHA-256 of
`manifest.json`, and `VERIFY.txt` explains how to recompute the ledger
chain. Download the [sample packet](docs/sample/sample-claim-packet.zip)
([PDF only](docs/sample/sample-claim-packet.pdf)) built from the demo season
used in the screenshots.

## Install

Download the latest build from the
[**Releases page**](https://github.com/lobojoel2003/Gameloss/releases/latest).
Every release lists the SHA-256 of each file in `SHA256SUMS.txt`.

| Platform | File | Notes |
| --- | --- | --- |
| Android 7.0+ | `gameloss-X.Y.Z-android.apk` | Allow installs from your browser or file manager. Smaller per-CPU APKs are attached too (`arm64-v8a` fits most phones). |
| Windows 10/11 | `gameloss-X.Y.Z-windows-x64.zip` | Unzip and run `gameloss.exe`. |
| macOS 11+ | `gameloss-X.Y.Z-macos.zip` | Unsigned: right-click *Gameloss* and choose *Open* the first time. |
| Linux x64 | `gameloss-X.Y.Z-linux-x64.tar.gz` | Unpack and run `./gameloss` (needs GTK 3). |
| iOS | `gameloss-X.Y.Z-ios-unsigned.ipa` | Unsigned; sign and sideload it yourself, or build from source with Xcode. |

## Build from source

You need [Flutter 3.50](https://docs.flutter.dev/get-started/install)
(Dart 3.14) and the toolchain for your target platform.

```bash
git clone https://github.com/lobojoel2003/Gameloss.git
```

```bash
cd Gameloss && flutter pub get
```

```bash
flutter run
```

Useful commands:

```bash
flutter analyze --fatal-infos
```

```bash
flutter test --coverage
```

```bash
flutter test --tags screenshots --run-skipped --update-goldens
```

The last one regenerates the screenshots in [`docs/screenshots`](docs/screenshots)
and the sample packet in [`docs/sample`](docs/sample) from a demo season.

Release builds for Android are signed with your key when
`android/key.properties` exists (see [docs/RELEASING.md](docs/RELEASING.md));
otherwise they fall back to the debug key so anyone can build and sideload.

## How the code is organised

```text
lib/
├── main.dart                 start-up
└── src/
    ├── app.dart              MaterialApp, theme, start-up error screen
    ├── app_services.dart     wires database, rules and services together
    ├── core/                 formatting helpers
    ├── domain/               enums, records, rule-pack parser, photo steps
    ├── data/                 SQLite schema and repository
    ├── engine/               pure logic: deadlines, worksheet, herd ledger,
    │                         evidence hash chain, claim file loader
    ├── services/             camera and GPS capture, reminders, packet builder
    └── ui/                   screens and widgets
assets/rules/                 state rule packs (Apache-2.0)
test/                         unit, repository, packet and widget tests
docs/                         rule-pack format, releasing, screenshots, sample
tool/                         version bump and release-notes scripts
```

The deadline, worksheet, herd and ledger engines are pure functions over
plain records, so the rules, multipliers and hash chain are covered by fast
unit tests without a device.

## Versions, releases and CI/CD

- **Semantic versioning.** The version name (`1.0.0`) and the build number
  (`+1`) live in [`pubspec.yaml`](pubspec.yaml). The build number goes up by
  one on every release, so Android and iOS always accept the update.
- **Changelog.** [CHANGELOG.md](CHANGELOG.md) follows Keep a Changelog; the
  release notes are taken from it.
- **Tags.** Each release is an annotated tag `vX.Y.Z`.
  [`tool/bump_version.sh patch|minor|major`](tool/bump_version.sh) bumps both
  numbers, dates the changelog, commits and tags.
- **CI** ([`ci.yml`](.github/workflows/ci.yml)) runs on every push and pull
  request: formatting, `flutter analyze --fatal-infos`, the test suite with
  coverage, then release builds for Android, Linux, Windows, macOS and iOS.
- **Release** ([`release.yml`](.github/workflows/release.yml)) runs when a
  `v*` tag is pushed, or from **Actions → Release → Run workflow** (which
  creates the tag for you): it checks the tag matches `pubspec.yaml`, runs
  the tests, builds every platform, and publishes a GitHub release with
  `SHA256SUMS.txt` and the changelog notes.
- **Dependabot** keeps actions and packages up to date.

See [docs/RELEASING.md](docs/RELEASING.md) for the step-by-step.

## Privacy

Gameloss has no account, no analytics and no server. Photos, counts and
claims stay in the app's private folder on your device until you share a
packet. Location is read only when you record a loss or take a photo.

## Contributing

Bug reports, rule-pack corrections and new states are welcome. Read
[CONTRIBUTING.md](CONTRIBUTING.md) first; for security issues see
[SECURITY.md](SECURITY.md).

## License

- The app is free software under the
  [GNU General Public License v3.0](LICENSE).
- The state rule packs in [`assets/rules/`](assets/rules) are licensed under
  the [Apache License 2.0](assets/rules/LICENSE).
- The bundled Roboto font is licensed under the Apache License 2.0
  ([assets/fonts/LICENSE-Roboto.txt](assets/fonts/LICENSE-Roboto.txt)).
