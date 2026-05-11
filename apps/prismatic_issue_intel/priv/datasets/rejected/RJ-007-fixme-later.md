# RJ-007 — "FIXME later"

**ID**: RJ-007
**Synthetic** (illustrative)
**Severity**: P3
**Type**: bug
**Pattern**: fix
**Quality score**: 12 / 100
**Verdict**: rejected

---

## Description

FIXME

(Title is literally "FIXME later" with no body.)

---

## Why this is rejected

* Lowest possible specificity
* Empty body
* No timeline
* No owner
* "later" is the canonical M5M violation
* "FIXME" belongs in source comments → caught by NMND grep scan

## Failures

* Lowest score in the corpus — sets the absolute floor
* No information for AI agent or human to act on
* M5M + NMND + IINTEL all triggered

## Remediation steps

1. Delete this issue
2. If real concern exists: open a new, properly-formed issue
3. Use the gold-standard examples (GS-001 to GS-007) as templates

## What score would be after remediation

N/A — this issue should not exist. If the underlying concern is real,
the remediation is to create a new gold-standard issue from scratch.
