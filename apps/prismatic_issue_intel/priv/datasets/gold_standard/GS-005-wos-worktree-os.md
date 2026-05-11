# GS-005 — Worktree Operating System (WOS) introduction

> 🇨🇿 **Manažerské shrnutí**: Zavedení Worktree Operating System (WOS) pro paralelní session bez kolizí. 17 `just wt-*` příkazů, policy, pre-commit/commit-msg/post-checkout hooks, dokumentace. Žádná netriviální práce už neběží v sdílené root copy.

**ID**: GS-005
**Source commits**: `5c4c25515f` + `ca482203f5` + `e97b9a2be1` (WOS triad)
**Severity**: P1
**Type**: infrastructure
**Pattern**: feat
**Quality score**: 92 / 100
**Verdict**: gold

---

## Description

### What

Introduce git-worktree-based execution isolation for Claude / Codex /
ChatGPT / human / autoheal sessions. Each session creates its own
`git worktree` with a dedicated branch under `wt/<agent>/<purpose>/<ts>`,
declares `claimed_paths` in `.claude/worktrees/active/<id>.json`, and
runs against an isolated `MIX_BUILD_PATH` + `PHX_PORT`.

### Why

Parallel agent sessions on a shared working copy caused: (a) `mix compile`
build-lock contention, (b) file-edit collisions, (c) Phoenix dev-server
port conflicts, (d) silent corruption when two agents edited the same
LiveView module. Cost: re-runs, lost work, false-positive regressions.

### Current behavior

* `just wt-new <agent> <purpose>` creates worktree + branch + metadata
* `just wt-claim <path>` updates claimed_paths array
* Pre-commit hook 53 + 54 validates worktree integrity
* `just wt-doctor` reports stale / orphaned / conflicting worktrees
* 17 `just wt-*` commands cover full lifecycle

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `justfile` (root) | `justfile:wt-*` (17 recipes) | high |
| `scripts/worktree-env.sh` | `scripts/worktree-env.sh:1` | high |
| `.githooks/pre-commit.d/53-wos-claimed-paths` | `.githooks/pre-commit.d/53-wos-claimed-paths` | high |
| `.githooks/commit-msg.d/wos-branch-discipline` | `.githooks/commit-msg.d/wos-branch-discipline` | high |
| `docs/development/git-worktree-operating-system.md` | docs | high |

## Blast radius

* **Affected systems**: all parallel agent sessions, CI pre-commit, dev-server orchestration, Mix build cache
* **Worst case**: WOS pre-commit blocks legitimate commits (mitigated via `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1`)
* **Transitive count**: 92 apps (any can be edited from a worktree)
* **External impact**: enhanced (zero cross-session contamination)
* **Data at risk**: none

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | `just wt-new` creates clean worktree | low |
| Hot reload | Each worktree has its own dev-server port | low |
| Missing config | No active worktree JSON → MAIN root allowed for trivial paths | medium |
| Partial outage | Worktree metadata stale → `just wt-doctor` flags | low |

* **Supervision**: hook-driven, no runtime processes
* **Distributed**: per-worktree isolation (filesystem-level)

## Recovery playbook

```bash
# If WOS hook blocks emergency hotfix:
PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1 git commit -m "fix(emergency): ..."
# Then audit trail required in .claude/worktrees/audit/<date>.md

# If worktree corrupted:
just wt-status
just wt-prune <id>
just wt-new <agent> <purpose>  # fresh start
```

* **Estimated recovery**: 3 min
* **Manual intervention**: false (under normal conditions)

## Explicit non-goals

* Replace `git` workflow (still pure git underneath)
* Per-worktree database isolation (planned, separate ADR)
* Cross-worktree branch coordination (manual via `git rebase` for now)

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true
* `requires_production_validation`: false (dev infrastructure)
* `requires_migration_supervision`: false

## Linked context

* **Memory**: implicit in all 2026-05-08+ session entries
* **ADR**: ADR-0152 — Worktree Operating System doctrine
* **Policy**: `.aiad/policies/wos-worktree-os-doctrine.policy.md`
* **Doc**: `docs/development/git-worktree-operating-system.md`
* **Hooks**: `.githooks/pre-commit.d/53-wos-claimed-paths`, `.githooks/pre-commit.d/54-wos-doctor`
* **Just recipes**: 17 in root `justfile`

## Doctrine compliance

* TEAM: compliant (WOS is no-bypass infrastructure)
* HYGIENE: compliant (eliminates root pollution)
* DOCS: compliant (full operator guide)
* RDME: compliant (root README updated)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 10 | 17 recipes + 5 affected files enumerated |
| evidence_density | 9 | Failure modes named (build-lock, port conflicts) |
| architecture_awareness | 10 | Hook-driven enforcement boundary |
| operational_awareness | 10 | Emergency override + audit trail |
| implementation_precision | 9 | Files + recipes + hooks itemized |
| rollback_clarity | 8 | Doctor + prune commands |
| runtime_intelligence | 9 | All 4 quadrants + supervision |
| traceability_richness | 10 | ADR + policy + doc + hooks |
| linked_context_density | 10 | 6 cross-links |
| ai_agent_execution_readiness | 9 | Self-applies to AI sessions by design |
| **Total (weighted)** | **92** | gold |
