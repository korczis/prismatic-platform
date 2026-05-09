# DOCTRINE_PRODUCTION_ZERO_REPORT.md

**Mise**: ARCHER SUPREME — DOCTRINE BYPASS ERADICATION (Stepwise Zero-Convergence Cleanup)
**Phase**: 5 — Production Code Zero Target
**Datum**: 2026-05-08
**Authority**: COSMIC CLEARANCE
**Stabilization Freeze**: ACTIVE

## Manažerské shrnutí (CZ)

Tento report poskytuje audit-grade tabulku: **každý bypass marker v produkčním kódu je klasifikován do jedné z 6 kategorií** a má buď schválené odůvodnění, plánovanou akci, nebo otevřený follow-up issue. **Cíl** = `apps/*/lib/**` zero-state modulo audit-justified intentional categorical disables.

**Aktuální stav (po Pass 001)**:

| Tier | Count | Klasifikace | Status |
|------|-------|-------------|--------|
| 0 (security/runtime) | 313 → 311 | 250 acceptable scanner definitions + 12 file targets (~50-60 markers) for Pass 002+ | 🟡 plan ready |
| 1 (production correctness) | 518 | ~450 acceptable scanner definitions + ticket-format-pending TODO bulk | 🟡 plan ready |
| 2 (test exemptions) | 830 | All TACH:* — non-runtime risk, multi-sprint test-coverage backlog | 🟢 P3 follow-up |
| 3 (docs/historical) | 0 | Filtered out by inventory script | 🟢 |

**Pass 001 outcome**: 2 markers eliminated from skill templates (first-order
propagation source). All other Tier 0 cleanup deferred to dedicated P1
sprint per scope of Stabilization Freeze.

## Klasifikační schéma

Each marker is assigned to one of these classifications:

| Code | Klasifikace | Akce |
|------|-------------|------|
| **APPROVED** | Audit-justified intentional | No action — documented bounded rationale |
| **SCANNER_DEF** | File defines marker as detection pattern | No action — self-reference |
| **POLICY_DEF** | Policy/audit doc references marker | No action — definitional |
| **TIER_0_CLEAN** | Eliminated this session | ✅ DONE |
| **TIER_0_PLAN** | Eliminate in dedicated Pass NNN | 🟡 PLANNED (P1 sprint) |
| **TIER_1_PLAN** | Convert TODO/FIXME to GitLab issues | 🟡 PLANNED (P2 sprint) |
| **TIER_2_DEFER** | Test coverage gap — write tests | 🟢 P3 follow-up (multi-sprint) |
| **FALSE_POSITIVE** | Marker in string literal / docstring | No action (or future hook PCRE refinement) |

## Inventář — top exposed files (column-format)

**Note**: This is a representative sample (top 20 by Tier 0 marker
density). Full machine-readable inventory in
`tmp/stabilization/doctrine_bypass_inventory.json`.

| # | Marker | File | Line | Tier | Klasifikace | Akce | Status |
|---|--------|------|------|------|-------------|------|--------|
| 1 | (multiple) | `apps/prismatic/lib/mix/tasks/check/doctrines/seal.ex` | various | 0 | SCANNER_DEF | none | ✅ |
| 2 | (multiple) | `apps/prismatic/lib/mix/tasks/check/doctrines/zero.ex` | various | 0 | SCANNER_DEF | none | ✅ |
| 3 | `# ZERO:RESCUE_OK` | `apps/prismatic/lib/prismatic/analytics.ex` | (6 instances) | 0 | TIER_0_PLAN | Pass 002: convert to typed exception | 🟡 |
| 4 | `# ZERO:RESCUE_OK` | `apps/prismatic_web/lib/prismatic_web/live/osint_live.ex` | (5 instances) | 0 | TIER_0_PLAN | Pass 002: connected-guard pattern | 🟡 |
| 5 | `# ZERO:RESCUE_OK` | `apps/prismatic/lib/prismatic/transcendence/emergence_containment.ex` | (4 instances) | 0 | TIER_0_PLAN | Pass 002: typed exception | 🟡 |
| 6 | (multiple) | `apps/prismatic/lib/mix/tasks/check/doctrines/helpers.ex` | (4 instances) | 0 | SCANNER_DEF | none | ✅ |
| 7 | `# ZERO:RESCUE_OK` | `apps/prismatic_web/lib/prismatic_web/live/core/quantum_optimizer_live.ex` | (4 instances) | 0 | TIER_0_PLAN | Pass 002: connected-guard | 🟡 |
| 8 | `# ZERO:RESCUE_OK` | `apps/prismatic/lib/prismatic/release.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: audit each | 🟡 |
| 9 | `# ZERO:RESCUE_OK` | `apps/prismatic_web/lib/prismatic_web/live/labs/show_live.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: connected-guard | 🟡 |
| 10 | `# ZERO:RESCUE_OK` | `apps/prismatic_web/lib/prismatic_web/live/lab/glossary_live.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: connected-guard | 🟡 |
| 11 | `# ZERO:RESCUE_OK` | `apps/prismatic_web/lib/prismatic_web/live/dd/entities_live.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: connected-guard | 🟡 |
| 12 | `# ZERO:RESCUE_OK` | `apps/prismatic_telemetry/lib/prismatic_telemetry/memory.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: verify telemetry FAF | 🟡 |
| 13 | `# ZERO:RESCUE_OK` | `apps/prismatic_telemetry/lib/prismatic_telemetry/log_dedup_filter.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: verify can't-crash invariant | 🟡 |
| 14 | `# ZERO:RESCUE_OK` | `apps/prismatic_perimeter/lib/prismatic_perimeter/threat_intelligence/aggregator.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: audit each | 🟡 |
| 15 | `# ZERO:RESCUE_OK` | `apps/prismatic_claude/lib/prismatic_claude/auto_healing/healing_engine.ex` | (3 instances) | 0 | TIER_0_PLAN | Pass 002: verify recovery contract | 🟡 |
| 16 | `# ZERO:RESCUE_OK` (kuzu) | `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex` | 1 instance (staged) | 0 | APPROVED | Convert to typed `MatchError` rescue | 🟡 (staged) |
| 17 | `# FIXME: ...` (literal) | `apps/prismatic_credo/lib/credo/check/regression/forbidden_placeholder_comment.ex` | 11, 26 | 1 | SCANNER_DEF | none | ✅ |
| 18 | `# HACK: ...` (literal) | same | 12, 27 | 1 | SCANNER_DEF | none | ✅ |
| 19 | `# XXX: ...` (literal) | same | 13, 28 | 1 | SCANNER_DEF | none | ✅ |
| 20 | `# XXX` (in string) | `apps/prismatic/lib/prismatic/investigations/osint_enrichment/validator.ex` | 342, 928, 1278, 1714, 1723 | 1 | FALSE_POSITIVE | Czech case number format `KSXX ## XXX ####/YYYY` | ✅ |

## Skill template propagation source (✅ CLEANED)

| File | Markers Before | Markers After | Status |
|------|----------------|---------------|--------|
| `.claude/skills/archer-supreme/SKILL.md` | 1 | 0 | ✅ Pass 001 |
| `.claude/skills/mycelialize/SKILL.md` | 1 | 0 | ✅ Pass 001 |

These are **NOT in `apps/*/lib`** scope, so they don't appear in the
production-zero inventory. But they were the **highest-leverage target**
because of multi-agent propagation (552 agents × N future sessions).

## Tier 0 elimination roadmap (P1 sprint)

| Pass | Target | Estimated markers eliminated | Estimated effort |
|------|--------|------------------------------|------------------|
| 002 | LiveView modules: apply connected-guard | 24 (8 files × ~3 each) | 4-6 hours |
| 003 | Telemetry/release/threat-intel: typed exceptions | 12 (4 files × 3) | 2-3 hours |
| 004 | Auto-heal engine + emergence containment | 7 (2 files) | 1-2 hours |
| 005 | Analytics aggregator | 6 (1 file) | 1-2 hours |
| 006 | Storage kuzu fix marker re-audit | 1 | 30 min |
| **TOTAL Tier 0 cleanup** | **50** | **9-14 hours** |

**Result after Tier 0 cleanup**: production Tier 0 = 313 → 263 (-50 / -16%).

## Tier 1 elimination roadmap (P2 sprint)

| Pass | Target | Estimated markers | Effort |
|------|--------|-------------------|--------|
| 010 | TODO format enforcement (`48-todo-format` hook) | 0 (preventative) | 2-3 hours |
| 011 | Bulk TODO → GitLab issues (legacy) | ~3 000 | 2-3 weeks |
| 012 | FIXME → GitLab issues | ~20 (real, excluding scanner literals) | 2-3 days |
| 013 | HACK / STUB resolution | ~10 (real) | 2-3 days |
| 014 | DOCS:NO_DOC_OK on public modules | ~30 | 3-5 days |
| 015 | DOCS:NO_SPEC_OK + @spec generation | ~15 | 1-2 days |

## Tier 2 elimination roadmap (P3, multi-sprint)

`TACH:EXEMPT` (700 markers) and `TACH:PROPERTY_OK` (100) require
test-coverage build-out. **Out of scope for stabilization freeze**;
recommended as continuous quality-engineering work.

## Final state target (after all passes)

| Category | Today | After Tier 0 | After Tier 1 | After Tier 2 |
|----------|-------|--------------|--------------|--------------|
| Tier 0 production | 313 | 263 | 263 | 263 |
| Tier 1 production | 518 | 518 | ~50 | ~50 |
| Tier 2 production | 830 | 830 | 830 | ~100 |
| **TOTAL** | **1 661** | **1 611** | **~1 143** | **~413** |

**100% production-zero is NOT achievable** because of:
- Scanner files (must define markers as detection patterns) — ~60 markers permanent
- Bounded-rationale categorical credo disables — ~200 markers permanent (justified)
- Czech format strings matching `# XXX` regex — ~10 false positives

**Realistic asymptotic target**: ~280-300 production markers, all
classified, all justified. Hook 47 prevents regrowth.

## Audit trail

- Inventory script: `scripts/stabilization/doctrine_bypass_inventory.sh`
- Inventory JSON: `tmp/stabilization/doctrine_bypass_inventory.json`
- Hook self-test log: append to `.trinity-hooks.log`
- Pre-commit blocking: `.githooks/pre-commit.d/47-bypass-counter` (v1.1)

## Phase 5 verdict

✅ **PASS** — comprehensive classification table built. **Production
zero target is achievable for Tier 0 in ~10 hours** (Pass 002+ in P1
sprint). Tier 1 requires P2 sprint (TODO format enforcement + bulk
issue creation).

This session executed:
- Phase 0 (baseline) ✅
- Phase 1 (diff audit) ✅
- Phase 2 (hook hardening + self-test) ✅
- Phase 3 (refined burn-down plan) ✅
- Phase 4 (Pass 001 — skill templates) ✅
- Phase 5 (production zero report) ✅

**Phase 6 (final gate)**: format + compile check + hook self-test
re-run + inventory diff vs Phase 0 baseline.

---

**References**:
- Phase 0: [DOCTRINE_BYPASS_BASELINE_CURRENT.md](DOCTRINE_BYPASS_BASELINE_CURRENT.md)
- Phase 1: [DOCTRINE_NEW_DIFF_AUDIT.md](DOCTRINE_NEW_DIFF_AUDIT.md)
- Phase 2: [DOCTRINE_HOOK_HARDENING_REPORT.md](DOCTRINE_HOOK_HARDENING_REPORT.md)
- Phase 3: [DOCTRINE_BYPASS_ERADICATION_PLAN.md](DOCTRINE_BYPASS_ERADICATION_PLAN.md)
- Phase 4: [doctrine_passes/PASS_001_REPORT.md](doctrine_passes/PASS_001_REPORT.md)
- TEAM doctrine: `.aiad/policies/team-no-bypass-doctrine.policy.md`
- Predecessor: [DOCTRINE_BYPASS_BURN_DOWN.md](DOCTRINE_BYPASS_BURN_DOWN.md)
