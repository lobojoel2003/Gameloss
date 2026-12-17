# Contributing to Gameloss

Thanks for helping ranchers and farmers get paid for wildlife losses. Bug
reports, rule corrections, new states, translations and code are all
welcome.

## The most valuable contribution: rule packs

Each state's deadlines and price rules live in a JSON file under
[`assets/rules/`](assets/rules). If you know a state's damage program, or
spot a rule that has changed:

1. Read [docs/rule-packs.md](docs/rule-packs.md).
2. Cite the rule text itself (statute, regulation or agency rule) for every
   deadline and multiplier. Mark anything from a secondary source with
   `"confidence": "secondary"`.
3. Add a test for the state's key deadlines in `test/rules_test.dart`.
4. Open a pull request using the *Rule pack* checklist.

Rule packs are licensed Apache-2.0, so they can be reused outside this app.
By contributing one you agree to that license for your contribution.

## Reporting a bug

Open an issue with the *Bug report* template: what you did, what you
expected, what happened, your platform and the app version from
*Settings → About*. Please never attach real claim packets, photos or
personal details; use the demo data or redact them.

## Working on the code

You need Flutter 3.50 (Dart 3.14).

```bash
flutter pub get
```

```bash
flutter analyze --fatal-infos
```

```bash
flutter test
```

Before you open a pull request:

- [ ] `dart format lib test` leaves no changes.
- [ ] `flutter analyze --fatal-infos` reports no issues.
- [ ] `flutter test` passes, with tests for new logic. The engines in
      `lib/src/engine` are pure and easy to test; keep them that way.
- [ ] User-facing changes are listed under `## [Unreleased]` in
      [CHANGELOG.md](CHANGELOG.md).
- [ ] If the UI changed, regenerate the screenshots:
      `flutter test --tags screenshots --run-skipped --update-goldens`.

### Ground rules for the code

- **Never break evidence.** The ledger's canonical record
  (`LedgerFields.canonical`) and the packet format are a promise to every
  claim already filed. Changing them needs a new version string
  (`gameloss-evidence-v2`, `formatVersion: 2`) and code that still verifies
  the old one.
- **Never lose data.** Schema changes go in a new migration step in
  `lib/src/data/database.dart`; never edit the version 1 schema.
- **Stay offline.** No network calls, analytics or accounts.
- **Plain language.** Screens are read at a carcass in the wind. Short
  sentences, no jargon, the important number first.

## Commit messages and pull requests

Write commit subjects in the imperative ("Add Montana rule pack"), under 72
characters. Keep pull requests focused; CI must be green before review.

## Code of conduct

This project follows the [Code of Conduct](CODE_OF_CONDUCT.md). Be kind,
assume good faith, and remember that many users have lost animals they
raised.
