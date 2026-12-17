# Security policy

Gameloss stores claim evidence that people may rely on for payment, so we
treat anything that could let a photo, time stamp, position or packet be
changed without detection as a security issue, as well as the usual
vulnerabilities.

## Supported versions

| Version | Supported |
| --- | --- |
| 1.x (latest release) | Yes |
| Older | No: please update |

## Reporting a vulnerability

Please **do not open a public issue**. Report it privately through
[GitHub private vulnerability reporting](https://github.com/lobojoel2003/Gameloss/security/advisories/new)
with:

- what is affected (app version, platform),
- how to reproduce it,
- what an attacker could do with it.

You will get an answer within a week. Once a fix is released, the advisory
is published with credit to you unless you prefer otherwise.

## Scope notes

- The evidence ledger is tamper-*evident*, not tamper-*proof*: someone with
  full access to the device could rebuild a consistent chain before a
  packet is shared. Once a packet's fingerprint has been given to an
  agency, any later change is detectable. Reports that strengthen this
  (for example, anchoring ledger heads externally) are very welcome.
- Rule-pack inaccuracies are not security issues; please open a normal
  issue with the *Rule pack* template.
