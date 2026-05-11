# RJ-003 — "Update dependency"

**ID**: RJ-003
**Synthetic** (illustrative)
**Severity**: unspecified
**Type**: chore
**Pattern**: build
**Quality score**: 28 / 100
**Verdict**: rejected

---

## Description

Update dependency to latest version.

Need to bump it because.

---

## Why this is rejected

* No dependency named
* No version delta (from X.Y.Z → A.B.C)
* No rationale ("because" is a placeholder)
* No CHANGELOG link
* No security advisory ID (if security-driven)
* No breaking-change inventory
* No regression test plan

## Failures

* Title is template-generic, not actionable
* "to latest" is a moving target — version not pinned
* No DEPS doctrine compliance (CVE check missing)
* No mention of whether deps subtree must be regenerated

## Remediation steps

1. Name the dependency (e.g. `phoenix_live_view`)
2. Specify version delta (e.g. `0.20.17 → 1.0.0`)
3. Link to upstream CHANGELOG
4. List breaking changes from CHANGELOG
5. Add CVE/GHSA ID if security-driven
6. Plan migration for breaking changes
7. Define regression test scope
8. Estimate review complexity

## What score would be after remediation

Estimated 70-80 (acceptable). To reach gold: add doctrine compliance
proof for DEPS pillar (CVE check), runtime-state for hot-reload during
hex re-fetch, and rollback playbook (deps.unlock + previous version).
