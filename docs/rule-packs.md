# Rule packs

A rule pack describes one state's wildlife damage compensation programs:
the deadlines, what satisfies them, how losses are valued, and where each
rule comes from. Packs live in [`assets/rules/`](../assets/rules), one JSON
file per state, and are licensed under the
[Apache License 2.0](../assets/rules/LICENSE) so anyone can reuse them.

The app loads every `assets/rules/*.json` file at start-up and validates it;
`test/rules_test.dart` runs the same validation in CI, so a broken pack
fails the build.

## File layout

```jsonc
{
  "schemaVersion": 1,
  "state": "WY",                      // two-letter code
  "stateName": "Wyoming",
  "license": "Apache-2.0",
  "reviewedOn": "2026-12-17",         // when a person last checked the rules
  "disclaimer": "…shown under every deadline list…",
  "programs": [ /* one or more programs */ ]
}
```

### Program

| Field | Meaning |
| --- | --- |
| `id` | Unique across all packs, e.g. `co-cpw-wolf`. Stored with each loss: never rename it. |
| `name`, `summary` | Shown in the app. |
| `agency`, `agencyShort` | e.g. `Colorado Parks and Wildlife`, `CPW`. |
| `authority` | Statutes and rules, e.g. `["W.S. 23-1-901", "…Chapter 28"]`. |
| `reportTo` | Who to call, used in "Call … while the evidence is fresh". |
| `causes` | Species covered: `wolf`, `grizzly_bear`, `black_bear`, `mountain_lion`, `elk`, `deer`, `pronghorn`, `moose`, `bison`, `bighorn_sheep`, `game_bird`, `other`. |
| `lossKinds` | `livestock`, `crop`, `property`. |
| `deadlines` | See below. |
| `notices` | Things a claimant must know (e.g. mail carriers are not agents). |
| `requiredDocuments` | What the agency will ask for. |
| `valuation` | See below. |
| `sources` | `[{ "title", "url" }]`: the texts the program was summarised from. |

### Deadline

```json
{
  "id": "report",
  "title": "Report the damage",
  "action": "Report the damage to the nearest game warden…",
  "anchor": "discovered",
  "days": 15,
  "satisfiedBy": ["report", "notice_form"],
  "strict": true,
  "optional": false,
  "consequence": "Damage reported more than 15 consecutive days after it was discovered is excluded from the claim.",
  "citation": "Ch. 28, Sec. 5",
  "sourceUrl": "https://www.law.cornell.edu/regulations/wyoming/040-28-Wyo-Code-R-SS-28-5"
}
```

- **`anchor`** is what the deadline counts from: `discovered`, `lastDamage`
  (the last item of damage, for continuing crop damage), or any timeline
  event id below, such as `decision`. When an event happens more than once,
  the latest counts.
- **`days`** are consecutive calendar days. The deadline ends at 23:59:59 on
  the device's local date, *anchor date + days*.
- **`satisfiedBy`** lists the timeline events that meet the deadline. For
  event anchors, only events on or after the anchor's date count.
- **`strict`**: `true` for a legal deadline (missing it shows *Missed*),
  `false` for best practice (it shows *Passed*).
- **`optional`**: the step only applies if the claimant chooses it, such as
  an appeal.

Timeline event ids: `report`, `notice_form`, `investigation`, `contact`,
`claim_sent`, `claim_received`, `decision`, `appeal_sent`,
`appeal_received`, `arbitration_requested`, `arbitration_decision`,
`payment`, `note`.

Where a rule says a document must be *received* or *presented*, satisfy it
with the `…_received` event, not `…_sent`: the app then warns until receipt
is logged.

### Valuation

```json
{
  "livestock": "Fair market value of like livestock on the date the verified claim is filed…",
  "youngOfYear": "Calves and other young of the year are valued at their expected weaning weight.",
  "crops": "Itemize the quantity lost…",
  "priceDate": "claim_filed",
  "capPerHead": null,
  "missingFactors": [
    {
      "id": "wy-trophy-game-3.5",
      "label": "Missing calves and sheep: grizzly bear, black bear or mountain lion",
      "causes": ["grizzly_bear", "black_bear", "mountain_lion"],
      "classes": ["calf", "lamb", "ewe", "ram"],
      "factor": 3.5,
      "mode": "total",
      "conditions": "Needs at least one confirmed kill…",
      "citation": "Ch. 28; In re Longwell (Wyo. 2022)",
      "sourceUrl": "https://…",
      "confidence": "secondary"
    }
  ]
}
```

- **`priceDate`**: `claim_filed` or `loss`. The worksheet warns when a price
  is dated more than two weeks away from that date.
- **`capPerHead`**: a dollar cap per animal, or `null`.
- **`missingFactors[].mode`**:
  - `total`: confirmed × factor head are paid *in all*, including the
    confirmed animals, never more than confirmed + documented missing
    (Wyoming).
  - `additional`: up to confirmed × factor missing head are paid *on top of*
    the confirmed animals, never more than the documented missing
    (Colorado ratio claims).
- **`confidence`**: `primary` when read from the rule text itself;
  `secondary` when taken from a court opinion, agency summary or news
  report. Secondary factors show a *confirm with the agency* note.

Livestock classes: `calf`, `yearling`, `cow`, `bull`, `lamb`, `ewe`, `ram`,
`kid`, `goat`, `foal`, `horse`, `working_dog`, `other`.

## Checklist for a new or updated pack

- [ ] Every deadline, factor and cap has a `citation` and an `https`
      `sourceUrl` to the rule text, not to a news story, wherever possible.
- [ ] Anything taken from a secondary source has `"confidence": "secondary"`.
- [ ] `reviewedOn` is today's date.
- [ ] Program ids are new and unique; existing ids are unchanged.
- [ ] `flutter test test/rules_test.dart` passes, with a test for the new
      state's key deadlines.
- [ ] The README's *Supported states* table is updated.
