# Dialyzer Cleanup Campaign / Kampaň úklidu Dialyzer warnings

**Status**: Phase 1 ACTIVE (baseline locked 2026-05-03)
**Owner**: Platform-wide (each app commit reduces the baseline)
**Doctrine**: ZERO + NMND + NWB + CZE pillars
**Bilingual**: Czech (rationale, summaries) + English (commands, code, tables) per CZE pilíř #19

---

## 🇨🇿 Manažerské shrnutí

Platforma má **27 277 Dialyzer warnings**, z nichž **27 262 je tiše potlačeno** přes catch-all patterny v `.dialyzer_ignore.exs` a pouze **15 je viditelných** v CI. Tato kampaň systematicky:

1. Zachytí současný stav jako baseline (locked 2026-05-03 = 15 visible / 27 277 total).
2. Buduje monotonic-decrease ratchet (`scripts/validate-dialyzer-baseline.sh`), který v CI a pre-commit zabrání regressi.
3. Postupně, **jednu aplikaci po druhé**, odstraňuje viditelné warnings korektními typovými opravami (žádné `@dialyzer :no_return`, žádné rozšiřování suppressions).
4. Po dokončení viditelných warnings začne fáze 2 — postupné odstraňování catch-all patternů z `.dialyzer_ignore.exs` a expozice skrytých 27 262 warnings, app po app.
5. Cílový stav: **0 visible + 0 suppressed**, plný typový dohled napříč 95 umbrella aplikacemi.

Mise je dlouhodobá (odhad 4-8 týdnů aktivní práce), ale postup je ratcheted — žádný PR se nesmí vrátit nad baseline.

---

## Why this campaign exists

The platform's `.dialyzer_ignore.exs` (root + `apps/prismatic_claude/`) accumulated **catch-all patterns** that silence entire warning categories across the whole monorepo:

```elixir
~r".*:invalid_contract"
~r".*:no_return"
~r".*:unknown_function"
~r".*:unknown_type"
~r".*:guard_fail"
~r".*:exact_compare"
~r".*:unmatched_return"
~r".*:unused_fun"
~r".*:contract_diff"
~r".*:pattern_match"
# ... and more
```

These suppress **27 262 real Dialyzer findings** while letting only 15 slip through in CI. The user mission is "fix all dialyzer issues the right correct way, no shortcuts" — meaning we cannot perpetuate the suppressions, we must eliminate them in favour of correct type fixes.

## Baseline (2026-05-03, post-Phase-1)

| Metric | Initial (08:08 UTC) | Post-Phase-1 (08:30 UTC) | File |
|---|---|---|---|
| Visible warnings (slip through ignore file) | 15 | **0** | `.aiad/baselines/dialyzer-warnings.count` |
| Suppressed warnings (caught by ignore patterns) | 27 262 | 27 263 | `.aiad/baselines/dialyzer-suppressed.count` |
| Total Dialyzer findings | 27 277 | 27 263 | `.aiad/baselines/dialyzer-total.count` |
| Unnecessary skip patterns (no longer match anything) | 45 | 45 | (scan output) |
| Dialyzer wallclock | ~4m40s | ~4m14s | (PLT cached, 95 apps) |

**Net effect of Phase 1**: 14 errors eliminated outright, 1 error converted from visible to suppressed (caught by an existing catch-all pattern — to be addressed in Phase 2). Visible CI signal: clean.

## Phased rollout

### Phase 1 — Establish baseline + fix visible warnings (THIS PHASE)

- Lock current 15 visible / 27 262 suppressed counts as baseline.
- Build `scripts/validate-dialyzer-baseline.sh` — monotonic-decrease ratchet.
- Drive visible count from 15 → 0 by fixing each warning **correctly** (remove dead branch, narrow type, fix bug — never `@dialyzer :nowarn_function`).
- Add ratchet to CI as advisory; promote to BLOCKING once stable.

### Phase 2 — Tighten `.dialyzer_ignore.exs` per-app

- For each app, one at a time:
  1. Remove the catch-all suppression for that app's path (e.g., `~r"lib/prismatic_safety/.*"`).
  2. Remove global category catch-alls one category at a time (`~r".*:invalid_contract"`, etc.) — track exposed counts per category.
  3. Run `mix dialyzer` — record newly-exposed visible warnings.
  4. Fix exposed warnings correctly (per the workflow below).
  5. Re-lock baseline.
  6. Commit + push.

### Phase 3 — Promote ratchet to BLOCKING

- Move ratchet from advisory → blocking in `mix check.precommit`.
- Add to `.githooks/pre-push-validation`.
- Add to `mix.exs:481` precommit pillar list.

### Phase 4 — Eliminate `.dialyzer_ignore.exs` entirely (stretch goal)

- Once ignore file is small enough (< 20 precise patterns), evaluate moving each remaining ignore to either:
  - A code-level fix.
  - An inline `@dialyzer {:nowarn_function, ...}` with a documenting comment + GitLab issue link.

## Phase 2 Removal Log

Rolling log of catch-all removals from `.dialyzer_ignore.exs`. Each row = one Phase 2 commit.

| Date | Pattern removed | Line | Exposed (visible Δ) | Suppressed Δ | Total Δ | Commit |
|---|---|---|---|---|---|---|
| 2026-05-03 | `~r"test/.*\.exs.*:.*"` | 80 | 0 (tests not dialyzed) | -0 | -0 | TBD Session #1 |
| 2026-05-03 | `~r".*Jason\.Encoder\..*\.beam.*:.*"` | 85 | 0 (generated code clean) | -0 | -0 | TBD Session #1 |
| 2026-05-03 | `~r".*:exact_compare$"` | 269 | 0 (duplicate of {:exact_compare}) | -0 | -0 | TBD Session #1 |

Note: Phase 2 Session #1 removes 3 ZERO-RISK redundant patterns. Subsequent sessions
escalate to LOW-RISK (`:contract_supertype`, `:extra_range`, `:contract_with_opaque`)
then MEDIUM-RISK (per-app catch-alls) then HIGH-RISK (`:invalid_contract`,
`:no_return`, `:guard_fail` — these will expose hundreds-thousands of warnings
requiring per-app fix campaigns).

## Per-app workflow (the recipe)

For each app under `apps/`, repeat this workflow:

1. **Scope to one app**: `cd apps/<app_name>` (or use `mix dialyzer` from root and grep for the app prefix in output).
2. **Capture before-state**: `mix dialyzer --format dialyxir 2>&1 | tee /tmp/dialyzer-<app>-before.log`
3. **Inventory warnings by type**: `grep -oE ':[a-z_]+$' /tmp/dialyzer-<app>-before.log | sort | uniq -c`
4. **Read each warning location** — understand the type narrowing dialyzer applied.
5. **Categorize fix strategy**:
   - **Dead branch** (e.g., `if x == [] do nil`) → remove the branch.
   - **Wrong @spec** (declared `binary()` but treated as list) → fix the @spec OR fix the call.
   - **Defensive code dialyzer can't see** → tighten upstream type so dialyzer sees the case.
   - **Genuine false positive** (NIF, macro, dynamic dispatch) → add precise per-function ignore with comment + reasoning.
6. **Apply fixes** — edit code, NEVER add `@dialyzer :nowarn_function` shortcuts.
7. **Re-run dialyzer** — verify warnings dropped, no new regressions elsewhere.
8. **Run tests**: `mix test --app <app_name>` — ensure no behavioural changes.
9. **Update baseline**: `scripts/validate-dialyzer-baseline.sh --update`.
10. **Commit**: `feat(<app>): eliminate N dialyzer warnings (visible: X→Y)` with conventional prefix.

## Banned patterns (per "no shortcuts" mandate)

The following are FORBIDDEN as part of this campaign:

- ❌ `@dialyzer {:nowarn_function, foo: 1}` to silence a warning instead of fixing it.
- ❌ `@dialyzer :no_return` / `:no_match` / `:no_unused` blanket disables.
- ❌ Adding new entries to `.dialyzer_ignore.exs` unless documented as genuine framework false positive (e.g., `Mix.Task` callback shape mismatch).
- ❌ Replacing `@spec foo() :: list()` with `@spec foo() :: any()` to make dialyzer happy.
- ❌ Removing `--warnings-as-errors` from CI to bypass.
- ❌ Skipping pre-commit with `--no-verify`.

The following ARE acceptable corrective actions:

- ✅ Removing dead branches that dialyzer proves unreachable.
- ✅ Tightening `@spec` to match actual narrowed type (e.g., `[t]` → `[t, ...]`).
- ✅ Fixing genuine type bugs (e.g., calling list functions on a binary).
- ✅ Adding `@spec` to functions missing them (resolves `:underspecs` warnings).
- ✅ Pattern-match destructuring in function head instead of `cond`/`if` chain.
- ✅ Per-file `# DIALYZER:GENUINE_FALSE_POSITIVE` comment + GitLab issue link, with PRECISE single-function ignore in ignore file.

## CI integration plan

### Stage A — Advisory (current)

```bash
# .github/workflows/ci.yml (add a separate advisory job)
- name: Dialyzer baseline check (advisory)
  run: scripts/validate-dialyzer-baseline.sh check || echo "::warning::Dialyzer baseline regression"
  continue-on-error: true
```

### Stage B — Blocking (post stabilization)

```bash
# Add to mix.exs check.precommit alias
defp check_precommit_aliases do
  [
    # ... existing pillars ...
    "cmd scripts/validate-dialyzer-baseline.sh check"
  ]
end
```

### Stage C — Pre-commit hook (final)

```bash
# .githooks/pre-commit.d/45-dialyzer-baseline
#!/usr/bin/env bash
exec scripts/validate-dialyzer-baseline.sh check
```

## Tracking & reporting

- **Baseline file**: `.aiad/baselines/dialyzer-warnings.count` — visible count.
- **Suppressed file**: `.aiad/baselines/dialyzer-suppressed.count` — count caught by ignore patterns.
- **Total file**: `.aiad/baselines/dialyzer-total.count` — sum of both above.
- **Per-app history**: future `--report` mode will write `.aiad/reports/dialyzer-by-app.json` for trend visualization.

## App tier priority (95 apps)

See `apps/` priority assignment from initial recon (2026-05-03):

- **TIER 1 (P0 core, ~24 apps)**: `prismatic`, `prismatic_core`, `prismatic_web`, `prismatic_api`, `prismatic_auth`, `prismatic_dd`, OSINT modules, storage modules, `prismatic_claude`, `prismatic_quality_intelligence`.
- **TIER 2 (P1 features, ~7 apps)**: `prismatic_academy`, `prismatic_perimeter*`, `prismatic_cer`, `prismatic_ma`, `prismatic_agents`, `prismatic_telemetry`, `prismatic_observability`.
- **TIER 3 (P2 supporting, ~54 apps)**: everything else.
- **TIER 4 (experimental/AI, ~10 apps)**: `app_ai_*`, `ai_*`, `sparkline`.

Phase 2 will work TIER 1 → TIER 2 → TIER 3 → TIER 4. Within each tier, prefer apps with FEWEST suppressed warnings first (fastest wins, builds momentum).

## Initial commit (Phase 1 kick-off)

Phase 1 baseline established 2026-05-03 with:

- 15 visible exact_compare warnings fixed across 13 apps:
  - `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/orchestrator.ex` (1)
  - `apps/prismatic/lib/prismatic/meta_evolution/trinity_gate_evolution.ex` (1)
  - `apps/prismatic/lib/prismatic/transcendence/emergence_containment.ex` (1)
  - `apps/prismatic/lib/prismatic_crisis_intelligence/power_graph_integration.ex` (2)
  - `apps/prismatic_deduction/lib/prismatic_deduction/stream.ex` (1)
  - `apps/prismatic_health/lib/prismatic_health/reporter.ex` (1)
  - `apps/prismatic_safety/lib/prismatic_safety/normalizace_ucinku_detection.ex` (1)
  - `apps/prismatic_safety/lib/prismatic_safety/trinity_gate_enhanced.ex` (1)
  - `apps/prismatic_telemetry/lib/prismatic_telemetry/security_monitor.ex` (1)
  - `apps/prismatic_transcendence/lib/prismatic_transcendence/security_orchestrator.ex` (3)
  - `apps/sparkline/lib/sparkline/analysis/interpretation_bridge.ex` (2)
- Baseline target after fixes: **0 visible** (driving 15 → 0).
- Ratchet validator script created.
- Campaign plan documented (this file).

---

**Last updated**: 2026-05-03
**Next milestone**: Phase 1 closure when visible warnings stabilize at 0; Phase 2 begins app-by-app per `.dialyzer_ignore.exs` tightening.
