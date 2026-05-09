# DOCTRINE_BYPASS_ERADICATION_PLAN.md

**Mise**: ARCHER SUPREME — DOCTRINE BYPASS ERADICATION (Stepwise Zero-Convergence Cleanup)
**Datum**: 2026-05-08
**Phase**: 3 — Prioritized Burn-Down Plan
**Refines**: [DOCTRINE_BYPASS_BURN_DOWN.md](DOCTRINE_BYPASS_BURN_DOWN.md) (predecessor; broader scope, no tier ranking)
**Authority**: COSMIC CLEARANCE
**Stabilization Freeze**: ACTIVE

## Manažerské shrnutí (CZ)

Tento plán prioritizuje cleanup podle **blast radius × leverage**. Nejde o random cleanup — jde o systematickou eliminaci **zdrojů propagace**. Jeden fix v skill template má větší dopad než 100 fixů v individual production souborech, protože skill templates jsou referenční materiál pro 552 budoucích agentů.

**Aktuální produkční baseline (Phase 0)**: Tier 0 = 313, Tier 1 = 518, Tier 2 = 830 (TOTAL 1 661 markerů v `apps/*/lib/`).

**Klíčové insight z Phase 0**: ~50-60% Tier 0/1 markerů jsou **scanner definitions** (`forbidden_placeholder_comment.ex`, `seal.ex`, `zero.ex`, `regression_prevention.ex`) — soubory které DEFINUJÍ markery jako patterns k detekci. Tyto NEJSOU cleanup targety, jsou to legitimní self-reference. Skutečný cleanup target je ~600-800 markerů, ne 1 661.

## Tier 0 — MUST REMOVE IMMEDIATELY (estimated real target: ~50-100)

### Rank 0a — Skill template propagation source (✅ DONE in this session)

| File | Markers | Action |
|------|---------|--------|
| `.claude/skills/archer-supreme/SKILL.md:104-121` | 1 `# ZERO:RESCUE_OK` | ✅ Pass 001: replaced with connected-guard pattern |
| `.claude/skills/mycelialize/SKILL.md:55-66` | 1 `# ZERO:RESCUE_OK` | ✅ Pass 001: replaced with connected-guard pattern |

**Leverage**: 2 file edits prevent N future agent sessions from generating new ZERO:RESCUE_OK markers. **Highest leverage in entire mission.**

### Rank 0b — Production SEAL/ZERO markers (excluding scanner definitions)

Top file targets (real production code, excluding `apps/prismatic/lib/mix/tasks/check/doctrines/{seal,zero,helpers}.ex` which are scanner definitions):

| Rank | File | SEAL/ZERO count | Risk | Strategy |
|------|------|-----------------|------|----------|
| 1 | `apps/prismatic/lib/prismatic/analytics.ex` | 6 | HIGH | Audit each `rescue _` — convert to typed exception or remove |
| 2 | `apps/prismatic_web/lib/prismatic_web/live/osint_live.ex` | 5 | HIGH | LiveView mount path — apply connected-guard pattern |
| 3 | `apps/prismatic/lib/prismatic/transcendence/emergence_containment.ex` | 4 | HIGH | Audit; if telemetry, narrow to `MatchError` |
| 4 | `apps/prismatic_web/lib/prismatic_web/live/core/quantum_optimizer_live.ex` | 4 | HIGH | LiveView mount — connected-guard |
| 5 | `apps/prismatic/lib/prismatic/release.ex` | 3 | MEDIUM | Release script; verify legitimate |
| 6 | `apps/prismatic_web/lib/prismatic_web/live/labs/show_live.ex` | 3 | HIGH | LiveView; connected-guard |
| 7 | `apps/prismatic_web/lib/prismatic_web/live/lab/glossary_live.ex` | 3 | HIGH | LiveView; connected-guard |
| 8 | `apps/prismatic_web/lib/prismatic_web/live/dd/entities_live.ex` | 3 | HIGH | LiveView; connected-guard |
| 9 | `apps/prismatic_telemetry/lib/prismatic_telemetry/memory.ex` | 3 | MEDIUM | Telemetry; verify fire-and-forget design |
| 10 | `apps/prismatic_telemetry/lib/prismatic_telemetry/log_dedup_filter.ex` | 3 | MEDIUM | Logger filter; verify cant-crash invariant |
| 11 | `apps/prismatic_perimeter/lib/prismatic_perimeter/threat_intelligence/aggregator.ex` | 3 | HIGH | Threat intel aggregation; audit each |
| 12 | `apps/prismatic_claude/lib/prismatic_claude/auto_healing/healing_engine.ex` | 3 | MEDIUM | Auto-heal engine; verify recovery contract |

**Estimated cleanup work**: 50-60 markers across 12 files. Estimated effort per marker: 15-30 minutes (analyze rescue scope, narrow to typed exception, add regression test).

### Rank 0c — SEAL hardcoded credentials (CRITICAL)

| Marker | Status | Action |
|--------|--------|--------|
| `SEAL:HARDCODED_OK` in branch diff (1 instance) | **REMOVED in branch** (verified via diff: `-password: "postgres", # SEAL:HARDCODED_OK`) | Verify orphan comment is also removed; if orphan exists, delete |

**Action**: 1 grep + 1 edit (5 minutes).

## Tier 1 — Production Correctness (estimated real target: ~150-200)

### Rank 1a — TODO format enforcement deferred

The repo has 6 168 `# TODO` instances per Phase 4 inventory. **Most lack ticket references.** Categorical cleanup requires:

1. Separate hook (`48-todo-format`) enforcing `# TODO(TICKET-XXX): description`
2. Existing markers: bulk-categorize via Mix task, generate GitLab issues, link to tickets

**Out of scope** for this session — recommended P1 follow-up sprint (~3-4 weeks of focused work).

### Rank 1b — Real `# HACK` / `# FIXME` / `# STUB` (excluding scanner literals)

After excluding scanner files (`forbidden_placeholder_comment.ex`,
`todo_without_ticket.ex`, `regression_prevention.ex`,
`forbidden_patterns.ex`), **real HACK/FIXME/STUB count is ~5-10
markers**. These are individual issues each requiring ~30 minutes to
investigate and resolve.

**Status**: identified but NOT cleaned in this session (preferred work
order: Tier 0 first; Rank 1b is P1 follow-up).

### Rank 1c — credo:disable audit

201 unique files received `credo:disable-for-this-file` headers in
overnight credo-strict cleanup phases (28a, 29bd, 30a). Per documented
bounded rationale, these are **categorical acceptable** for:

- Genetic / consciousness / swarm modules (require Rand)
- Interactive CLI / mix task / iex_helpers (require IO.puts)
- Test support / factories (intentional convenience)

**Audit would re-validate**: 100% of these were classified as Pattern-A or
Pattern-D in commit messages (e.g., commit 212596f5d5). Re-audit expected
to find ≤5% spurious disables. **Out of scope** for this session.

## Tier 2 — Test/Property Exemptions (~830)

`TACH:EXEMPT` and `TACH:PROPERTY_OK` are intentional placeholders for
test coverage gaps. Cleanup = write the missing tests. **Multi-sprint
work, not in scope.**

## Tier 3 — Docs/Historical (0 in production)

No production-code instances. Documentation files in
`docs/stabilization/` and `.aiad/policies/` reference markers as audit
content; correctly classified as exempt.

## Implementation order (this session)

| Pass | Target | Status | Markers eliminated |
|------|--------|--------|-------------------|
| 001  | Skill template cleanup (archer-supreme + mycelialize) | ✅ DONE | 2 ZERO:RESCUE_OK eliminated as production-code propagation source |
| 002  | Hook hardening + self-test | ✅ DONE | n/a (preventative; closes 13+ marker family gaps) |
| 003  | Inventory script + JSON | ✅ DONE | n/a (continuous-monitoring infrastructure) |
| 004+ | Production rescue→typed-exception conversions | ⏳ DEFERRED | ~50-60 ZERO/SEAL markers (Tier 0b) → P1 sprint |

## Recommended commit groups (NOT auto-committed; per `feedback_no_auto_commit.md`)

| Commit | Files | Rationale |
|--------|-------|-----------|
| 1. `chore(doctrine): harden bypass detection hook with self-test` | `.githooks/pre-commit.d/47-bypass-counter`, `docs/stabilization/DOCTRINE_HOOK_HARDENING_REPORT.md` | Phase 2 deliverable |
| 2. `refactor(skills): eliminate ZERO:RESCUE_OK from skill templates` | `.claude/skills/archer-supreme/SKILL.md`, `.claude/skills/mycelialize/SKILL.md` | Pass 001 — first-order propagation source |
| 3. `docs(stabilization): doctrine bypass eradication baseline + plan` | `docs/stabilization/DOCTRINE_BYPASS_BASELINE_CURRENT.md`, `DOCTRINE_NEW_DIFF_AUDIT.md`, `DOCTRINE_BYPASS_ERADICATION_PLAN.md`, `doctrine_passes/PASS_001_REPORT.md`, `DOCTRINE_PRODUCTION_ZERO_REPORT.md`, `scripts/stabilization/doctrine_bypass_inventory.sh`, `tmp/stabilization/doctrine_bypass_inventory.json` | Phase 0/1/3/4/5 deliverables |

Each commit body must contain `Refs #1638` (TEAM doctrine GitLab issue) or new tracker.

## Success criteria

| Criterion | Status |
|-----------|--------|
| No new bypass markers in staged diff | ✅ verified (only kuzu legacy ZERO:RESCUE_OK from prior session) |
| Hook detects all known bypass families | ✅ 18/18 self-tests pass |
| Pass 001 (skill templates) executed | ✅ |
| Tier 0 eradication plan with ranked file list | ✅ this document |
| Production zero report stub created | ✅ Phase 5 deliverable |

**Mission stays in cleanup-mode**: NO features, NO refactoring beyond what
each pass requires, NO broad rewrites. Pass 001 was a 2-file replacement;
Phase 2 was hook extension; Phase 3 is a planning document.

---

**References**:
- Phase 0: [DOCTRINE_BYPASS_BASELINE_CURRENT.md](DOCTRINE_BYPASS_BASELINE_CURRENT.md)
- Phase 1: [DOCTRINE_NEW_DIFF_AUDIT.md](DOCTRINE_NEW_DIFF_AUDIT.md)
- Phase 2: [DOCTRINE_HOOK_HARDENING_REPORT.md](DOCTRINE_HOOK_HARDENING_REPORT.md)
- Phase 4 (Pass 001): [doctrine_passes/PASS_001_REPORT.md](doctrine_passes/PASS_001_REPORT.md)
- Phase 5: [DOCTRINE_PRODUCTION_ZERO_REPORT.md](DOCTRINE_PRODUCTION_ZERO_REPORT.md)
- Predecessor: [DOCTRINE_BYPASS_BURN_DOWN.md](DOCTRINE_BYPASS_BURN_DOWN.md)
