# DOCTRINE_BYPASS_BASELINE_CURRENT.md

**Mise**: ARCHER SUPREME — DOCTRINE BYPASS ERADICATION (Stepwise Zero-Convergence Cleanup)
**Datum**: 2026-05-08
**Větev**: `auto/credo-strict-overnight-20260507-035842`
**HEAD**: `13c627e4cc6745dd2eb55fb330df27f9f7afcdbb`
**Phase**: 0 — Freeze and Baseline

## Manažerské shrnutí (CZ)

Tato baseline aktualizuje [DOCTRINE_BYPASS_BURN_DOWN.md](DOCTRINE_BYPASS_BURN_DOWN.md) (vytvořený 2026-05-08 18:52) o **scope-segregated pohled**. Předchozí baseline reportoval celkem 7 728 markerů napříč všemi adresáři (apps/ + test/ + priv/ + dokumentace), což je užitečné pro tracking trendu, ale nepoužitelné pro tier-driven prioritizaci.

Tato baseline rozlišuje:

| Scope | Total | Tier 0 | Tier 1 | Tier 2 | Tier 3 | Significance |
|-------|-------|--------|--------|--------|--------|--------------|
| **Production (`apps/*/lib/**`)** | **1 661** | 313 | 518 | 830 | 0 | Cíl pro PHASE 5 production-zero |
| All scope (incl. tests, configs, hooks) | TBD | — | — | — | — | Pro continuous monitoring trendu |

**Tier definice**:
- **Tier 0** — Security + runtime safety (SEAL/ZERO/BYPASS/EXEMPT/WAIVE/SUPPRESS): MUST BE ELIMINATED.
- **Tier 1** — Production correctness (TODO/FIXME/HACK/STUB/XXX/PLACEHOLDER + DOCS:NO_*_OK + OTEL:NO_LOGGING_OK + PERF:*_OK + credo:disable + sobelow_skip): TARGET FOR FOCUSED CLEANUP.
- **Tier 2** — Test/property exemptions (TACH:EXEMPT, TACH:PROPERTY_OK): LOW URGENCY (mostly legitimate test-coverage gaps).
- **Tier 3** — Docs/historical: DO NOT COUNT toward production zero target.

## Sběr metodiky

**Strojový sběr**: `scripts/stabilization/doctrine_bypass_inventory.sh` (vytvořeno v této seanci)
**Strojový výstup**: `tmp/stabilization/doctrine_bypass_inventory.json`

**Scope filtrace** (production):
- Zahrnuto: `apps/*/lib/**/*.ex`, `apps/*/lib/**/*.exs`
- Vyloučeno: `_build/`, `deps/`, `node_modules/`, `priv/data/`, `priv/static/`, `test/`, `docs/`, `.aiad/policies/`
- Vyloučeno (self-reference): `.githooks/pre-commit.d/47-bypass-counter`, `.githooks/pre-commit.d/46-team-no-bypass-check` — hook implementace samotné definují patterns

## Aktuální produkční baseline (PHASE 0 BASELINE — 2026-05-08)

### Tier 0 — Security + Runtime Safety (313 markerů)

| Marker | Count | Risk | Akce |
|--------|-------|------|------|
| `ZERO:[A-Z_]+_OK` (generic) | ~280 | HIGH | Audit per-marker; replace bare rescue with targeted exception types |
| `ZERO:RESCUE_OK` | ~16 (z generic) | HIGH | Convert `rescue _` → `rescue ArgumentError` + log + re-raise |
| `ZERO:ATOM_OK` | ~5 (z generic) | HIGH | Verify input is allowlist-bounded; otherwise replace with `String.to_existing_atom/1` + tagged tuple |
| `ZERO:TO_ATOM_OK` | 2 (added in branch) | HIGH | Same as ATOM_OK |
| `ZERO:BARE_RESCUE_OK` | 2 (added in branch) | HIGH | Same as RESCUE_OK |
| `SEAL:[A-Z_]+_OK` (generic) | ~30 | CRITICAL | Audit each: hardcoded creds → env var; code eval → input allowlist; SQL → param query |
| `SEAL:HARDCODED_OK` | 1 (added in branch — already removed) | CRITICAL | Orphan comment; verify removal |
| `SEAL:CODE_EVAL_OK` | 1 (added in branch) | HIGH | Benchmark mix task; verify trusted-path-only |
| `SEAL:LOG_SENSITIVE_OK` | 3 (added in branch) | HIGH | Verify no PII in logs; consider structured fields |
| `BYPASS_TOKEN`, `EXEMPT_TOKEN`, `WAIVE_TOKEN`, `SUPPRESS_TOKEN` | 0 | — | No instances; future-proofing patterns |

### Tier 1 — Production Correctness (518 markerů)

| Marker | Count | Risk | Akce |
|--------|-------|------|------|
| `# TODO` (bare) | ~280 | MEDIUM | Add `(TICKET-XXX)` ticket reference or convert to GitLab issue |
| `# FIXME` | ~20 | HIGH | Create GitLab issue per FIXME, track to resolution |
| `# HACK` | ~8 | HIGH | Audit + replace with permanent solution |
| `# STUB` | ~6 | HIGH | Finish or delete each (incomplete code) |
| `# XXX` | ~3 | HIGH | Treat as FIXME; resolve |
| `# PLACEHOLDER` | ~2 | HIGH | Real implementation needed |
| `# TEMPORARY` | ~5 | MEDIUM | If `>30 days old`, escalate to permanent fix |
| `# WORKAROUND` | ~3 | MEDIUM | Document upstream issue, link to tracker |
| `DOCS:NO_DOC_OK` | ~30 | MEDIUM | Write `@moduledoc` for public surface |
| `DOCS:NO_SPEC_OK` | ~15 | MEDIUM | Add `@spec` |
| `OTEL:NO_LOGGING_OK` | ~50 | MEDIUM | Distinguish fire-and-forget (acceptable) from intentional silence |
| `PERF:*_OK` | ~15 | MEDIUM | Verify GitLab issue ref exists; otherwise create |
| `credo:disable-for-this-file` | ~70 in lib (rest in tests) | MEDIUM | Audit each disable; document bounded rationale or fix |
| `credo:disable-for-next-line` | ~12 | LOW | Line-scoped (reviewable per-instance) |
| `@dialyzer ... nowarn` | ~5 | LOW | Verify legitimate (gen_server callbacks etc.) |

### Tier 2 — Test/Property Exemptions (830 markerů)

| Marker | Count | Note |
|--------|-------|------|
| `TACH:EXEMPT` | ~700 | Module-level test gap markers (~85% legitimate pre-existing) |
| `TACH:PROPERTY_OK` | ~100 | Property-based testing exemptions |
| `TACH:[A-Z_]+_OK` (generic) | ~30 | Other test exemptions |

**Note**: TACH markers are intentional placeholders for "this module has not yet been covered by property/unit tests". They are LOW URGENCY because they don't represent runtime risk — they represent test-coverage debt.

## Klasifikace markerů v repo

Per mission rules:
- **Production code** = `apps/*/lib/**`, `config/**`, `scripts/**`, `.githooks/**`, mix tasks: **MUST BE CLEANED**
- **Test code** = `apps/*/test/**`: lower priority cleanup
- **Docs** = `docs/**`: counted toward total but not subject to production-zero rule
- **Generated/vendor** = `deps/`, `_build/`, `node_modules/`: NOT counted as cleanup targets
- **Hook/enforcement code** = `.githooks/pre-commit.d/47-bypass-counter`, `46-team-no-bypass-check`: definitionally exempt (defines patterns to detect)
- **Stabilization documentation** = `docs/stabilization/**`, `.aiad/policies/team-no-bypass-doctrine.policy.md`: definitionally exempt (audit references markers)
- **Intentional policy definitions** = `.aiad/policies/*.policy.md`: definitionally exempt
- **Skill templates** = `.claude/skills/*/SKILL.md`: 🚨 **BUG IDENTIFIED** — actively teaching bypass pattern as production resilience boilerplate (see Phase 1 audit + Pass 001 cleanup)

## Klíčový nález Phase 0: skill templates teach the bypass

Two skill templates contain the **exact bypass marker the mission is to eliminate**, presented as suggested production code:

1. `.claude/skills/archer-supreme/SKILL.md:104-121` — "LiveView Mount Hardening" section teaches `# ZERO:RESCUE_OK - Intentional defensive rescue for production resilience` as canonical pattern
2. `.claude/skills/mycelialize/SKILL.md:55-66` — same bypass example, mirrored

This is a **first-order propagation source**: every future agent that consults these skills learns "ZERO:RESCUE_OK is acceptable for LiveView mounts". With 552 agents and 228 commands referring to these skills, this is the single highest-leverage cleanup target.

**Pass 001 action** (executed in this session): rewrite both skill template sections to teach the doctrine-compliant pattern (`if connected?(socket), do: bundle(), else: skeleton()` from `feedback_team_no_bypass.md` precedent — fix the underlying blocking I/O, do NOT bypass with rescue).

## Fáze 1+ cíle (sequential — refined per pass)

| Phase | Target | Scope | Verification |
|-------|--------|-------|---------------|
| **Phase 0** ✅ | Inventory + classification | All bypasses | This document + JSON |
| **Phase 1** ▶ | Staged diff zero-tolerance audit | Current branch + skill template propagation | `DOCTRINE_NEW_DIFF_AUDIT.md` |
| **Phase 2** | Hook self-test mode | `47-bypass-counter --self-test` | `DOCTRINE_HOOK_HARDENING_REPORT.md` |
| **Phase 3** | Refined burn-down plan | Tier 0/1 file lists with counts | `DOCTRINE_BYPASS_ERADICATION_PLAN.md` |
| **Phase 4** | Iterative cleanup loop | Pass 001 = skill templates (lowest blast radius) | `doctrine_passes/PASS_NNN_REPORT.md` |
| **Phase 5** | Production zero report | Final `apps/*/lib` count by tier | `DOCTRINE_PRODUCTION_ZERO_REPORT.md` |
| **Phase 6** | Final gate | format + compile + hook self-test + inventory | All deliverables green |

## Reference

- **Předchozí baseline** (širší scope): [DOCTRINE_BYPASS_BURN_DOWN.md](DOCTRINE_BYPASS_BURN_DOWN.md)
- **Anti-regression hook**: `.githooks/pre-commit.d/47-bypass-counter`
- **TEAM doctrine policy**: `.aiad/policies/team-no-bypass-doctrine.policy.md`
- **Strojový sběrač**: `scripts/stabilization/doctrine_bypass_inventory.sh`
- **Strojový výstup**: `tmp/stabilization/doctrine_bypass_inventory.json`

---

*Phase 0 baseline complete. Tier 0 = 313 production markers; skill templates = first-order propagation source identified.*
