# TX-003-after — Repository hygiene BATCH 5/8: untrack 162 files in 13 generated zones

> 🇨🇿 **Manažerské shrnutí**: BATCH 5/8 v 8-fázové hygienické sérii. 162 souborů untrackováno ve 13 zónách generovaných artefaktů, 44 844 řádků smazáno, commit `282057f0c6`. Spojeno s instalací `scripts/audit_garbage.sh` + `.garbage-audit-allowlist.yml` z BATCH 0.

**Source commit**: `282057f0c6` — `chore(hygiene): untrack 162 files in 13 generated zones (BATCH 5/8)`
**Severity**: P2
**Type**: infrastructure (hygiene)
**Pattern**: chore
**Quality score**: 84 / 100
**Verdict**: acceptable

---

## Description

### What

BATCH 5 of 8-phase repository-hygiene mission. Untracks 162 files
spanning 13 generated-artifact zones: `_build/`, `deps/`, `.elixir_ls/`,
`cover/`, `priv/static/cache/`, `tmp/`, `priv/generated/`, etc.
Cumulative deletion: 44 844 lines.

### Why

Repository accumulated generated artifacts over 18 months as
`.gitignore` patterns lagged behind tool output paths. Each artifact
zone added: (a) clone-time bytes, (b) `git status` noise, (c) merge
conflict surface, (d) hygiene-audit false-positive count.

### Current behavior

* Pre-batch: 162 unwanted tracked files in 13 zones
* Post-batch: 0 tracked in those zones; `.gitignore` patterns added
* Cumulative across batches 4-8: ~2.0 GB reclaimed, ~1200+ files untracked

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `.gitignore` (root) | `.gitignore` (50+ patterns added across batches) | high |
| `scripts/audit_garbage.sh` | `scripts/audit_garbage.sh:1` | high |
| `.garbage-audit-allowlist.yml` | `.garbage-audit-allowlist.yml:1` | high |
| Per-app `.gitignore` | various | medium |

## Blast radius

* **Affected systems**: git history, CI clone time, hygiene audit script
* **Worst case**: untrack accidentally removes legitimate generated file required at build time
* **Mitigation**: `audit_garbage.sh` allowlist + `.garbage-audit-allowlist.yml`
* **Transitive count**: 13 zones
* **External impact**: enhanced (faster CI clone)
* **Data at risk**: in-tree generated files no longer in history (but reproducible from source)

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | No runtime impact (build artifacts) | low |
| Hot reload | Generated paths re-created on demand | low |
| Missing config | `.gitignore` checked in | low |
| Partial outage | N/A (compile-time) | low |

## Recovery playbook

```bash
# If a build needs an untracked file:
git revert 282057f0c6
mix deps.get && mix compile  # regenerate
# Then determine if the file should stay untracked + .gitignore'd or be tracked
```

* **Estimated recovery**: 5 min
* **Manual intervention**: true (verify which file is needed)

## Explicit non-goals

* Delete the same files from git history (separate effort: git-filter-repo)
* Untrack `garden/` (submodule — excluded from hygiene)
* Touch `data/reference` (submodule — excluded from hygiene)

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true
* `requires_production_validation`: false
* `requires_migration_supervision`: false

## Linked context

* **Memory**: `2026-05-09-batch-4-root-md-eradication.md`
* **Related commits**: `44d808249a`, `1e30950793`, `ab584fb487`, `4840226e59`, `fb99c30f95`, `a29c66a5d7`, `cd5644fc00`, `a0ce025dbe`, `9cc615690b`, `4a5061ba24`, `5f7975b4f9` (BATCH 4-8)
* **Script**: `scripts/audit_garbage.sh`
* **Policy**: `.garbage-audit-allowlist.yml` + `.aiad/policies/repository-hygiene.md`
* **Garden exclusion**: feedback_garden_submodules_excluded.md

## Doctrine compliance

* HYGIENE: violating → compliant (no junk in tracked tree)
* DEPS: compliant (no deps disruption)
* NWB: compliant (no rollback for archived content; reproducible from source)
* TEAM: compliant (no bypass)
