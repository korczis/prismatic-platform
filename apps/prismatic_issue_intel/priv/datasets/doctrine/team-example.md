# Doctrine: TEAM — No Bypass Doctrine violation + remediation

> 🇨🇿 **Manažerské shrnutí**: Commit obsahuje `[skip-tach][--no-verify]` bez dokumentace. TEAM pilíř blokuje stacking bypass tokenů. Remediation: ostranit bypassy nebo dokumentovat výjimku v `.claude/worktrees/audit/`.

**Pillar**: TEAM (No Bypass Doctrine)
**Severity**: high
**Status**: violation + remediation
**Policy**: `.aiad/policies/team-no-bypass-doctrine.policy.md`

---

## Violation

```
commit message:

  fix(api): quick patch [skip-tach][skip-gitl][--no-verify]
```

Multiple bypass tokens stacked + `--no-verify` flag invoked.

## Evidence

* Pre-commit hook 47-bypass-counter v1.1: 3 bypass markers found
* commit-msg hook flags `[skip-*]` token without audit reference
* `--no-verify` flag in git log

## Remediation

**Path A — Remove bypasses (default)**:
1. Remove all `[skip-*]` tokens from commit message
2. Run `git commit --amend` (or new commit) WITHOUT `--no-verify`
3. Fix whatever the hooks flag

**Path B — Document emergency (rare)**:
1. Create audit file: `.claude/worktrees/audit/2026-05-11-<id>.md`
2. State: emergency rationale, narrow scope, rollback time
3. Use `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1` (single use)
4. Open follow-up issue to address bypass within 24h

## Validation

```bash
bash .githooks/pre-commit.d/47-bypass-counter
git log -1 --format=%B | grep -E "\[skip-|--no-verify"  # should match nothing post-fix
mix check.doctrines team
```

## Why this matters

Bypass stacking is the canonical doctrine-erosion pattern. Individual
markers such as `[skip-gitl]` are sometimes defensible; stacking signals intent to
escape governance entirely. TEAM pillar treats stacked bypasses as
high-severity.

## Severity rationale

* **high**: governance erosion
* **escalates to critical** if applied to: production deploy, schema
  migration, security boundary change
