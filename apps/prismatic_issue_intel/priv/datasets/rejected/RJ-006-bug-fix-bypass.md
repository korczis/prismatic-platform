# RJ-006 — "Bug fix [skip-cze][skip-tach][--no-verify]"

**ID**: RJ-006
**Synthetic** (drawn from doctrine-bypass anti-patterns)
**Severity**: P2
**Type**: bug
**Pattern**: fix
**Quality score**: 35 / 100
**Verdict**: rejected

---

## Description

Bug fix. Quick patch. Skipping checks because it's urgent.

```
[skip-cze][skip-tach][skip-gitl][--no-verify]
```

CI doesn't matter for hotfixes.

---

## Why this is rejected

This issue is structurally OK but violates TEAM doctrine catastrophically:
multiple bypass tokens stacked + `--no-verify` invoked. Every individual
bypass might be defensible in narrow circumstances; together they signal
intentional doctrine erosion.

## Failures

* **TEAM violation**: stacking bypasses is the canonical anti-pattern
* **TACH violation**: skipping tests on a "quick patch" is how regressions ship
* **GITL violation**: `[skip-gitl]` removes traceability
* **CZE violation**: documents are still required to have CZ summary
* **NMND violation**: "Quick patch" without root-cause is a placeholder fix
* **NWB violation**: hotfix without follow-up forward-only path

## Remediation steps

1. Remove ALL bypass tokens
2. Add root-cause analysis (NMND)
3. Add regression test (NCLB)
4. Add CZ manažerské shrnutí (CZE)
5. Link GitLab milestone (GITL)
6. Run full pre-commit + CI (TEAM)
7. If truly emergency: use `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1` + audit trail (single, narrow, documented)

## What score would be after remediation

Estimated 70-85 (acceptable/gold) once doctrine compliance is restored
and root-cause is documented. The original failure was governance, not
technical inadequacy.
