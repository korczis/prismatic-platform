# 168h Mycelial Benefit Analysis — Prismatic Platform

**Datum analýzy**: 2026-06-06
**Okno**: 2026-05-31 → 2026-06-06 (posledních 168 hodin)
**Branch / SHA na startu**: `main` @ `4a2c4613e1`
**Metoda**: 4 paralelní agenti (Explore, code-explorer, code-architect, code-reviewer), evidence-first, bez spekulace
**Status**: Analýza + WEDGE A částečně proveden — P1 fix (`claim_registry.ex`) + cleanup 16 orphanů hotovo (necommitnuto); P0 `application.ex` odloženo. Detail exekuce: [`.claude/session-context/2026-06-06-168h-mycelial-benefit-analysis.md`](../../.claude/session-context/2026-06-06-168h-mycelial-benefit-analysis.md).

> 🇨🇿 Tento dokument je evidence ledger + topologická mapa + prioritizovaný backlog za posledních 168 h aktivity platformy. Lidské vysvětlení je v češtině, technické identifikátory v angličtině (CZE pilíř). Každé tvrzení je podepřené konkrétní cestou na disk nebo git historii.

---

## 1. Manažerské shrnutí (CZ)

Za posledních 168 h: **40 commitů**, **3 velké MR merges** (!24–!30), **2 nové umbrella aplikace** (`prismatic_issue_intel`, `prismatic_embodiment`), **~3 900 LOC** nového kódu, **ZERO bare-rescue baseline −16** (5365 → 5349).

Platforma se zdravě vyvíjí v oblasti testování a OSINT infrastruktury, ale analýza odhalila **4 vážné problémy**:

1. **P1 BUG** — stagovaná změna v `claim_registry.ex` rozbije ETS match pattern (vrací `[]` místo claimů).
2. **P0 ZERO violations** — 7 bare `rescue e ->` + 2× `Process.sleep` v `nclb/application.ex` (modul, který má doktrínu vynucovat).
3. **Architecture drift** — `lib/prismatic/nclb/` žije mimo `apps/`, mimo OTP supervision boundary, s runtime couplingem do `Prismatic.PubSub`.
4. **Orphaned / lost work** — CI Engine worktree (23 modulů, 125 testů) je nedostupný; 16 untracked shell-audit artefaktů; Dashboard a Service Substrate nejsou kompletní.

---

## 2. Evidence Ledger (chronologicky, dle domény)

### 2.1 Test coverage & OSINT (🟢 benefit)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| OSINT integration tests — 9 suites, 1 700+ LOC, 3 layers (unit/property/integration) | commit `24de153b04`, MR !37, closes #1841 | merged | HIGH |
| `test/support/performance_monitor.ex` (532 LOC, 10 tests) + `performance_metrics.ex` (218 LOC) | `apps/prismatic_osint_core/test/support/` | merged | HIGH |
| Playwright `osint-monitoring.spec.ts` (563 LOC) | `e2e-playwright/tests/` | merged | HIGH |
| TACH mirror coverage — resource_registry test relocations + `dets_test.exs`, `tables_test.exs` | `apps/prismatic_claude/test/` | merged | HIGH |

### 2.2 Resource Registry Incremental Cache (🟢 benefit)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| 15.7× warm-boot speedup — ETS+DETS fingerprint reconciliation | commit `e4e08fe3be`, MR !29 | merged | HIGH |
| `lib/prismatic/resource_registry/tables.ex` (O(1) lookup) + `store/dets.ex` (persistence) | `apps/prismatic_claude/lib/` | merged | HIGH |
| 12 doctests + 47 unit tests + property tests + 1 benchmark | `apps/prismatic_claude/test/` | green | HIGH |

### 2.3 Web UI (🟢 benefit)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| Testimonial carousel 16:9, ARIA labels, smart routing (180 LOC) | commit `103e2bb4c9`, `decision_landing_live.ex` | merged | HIGH |
| E2E health-check tool (`headed-health-check.mjs`, 78 LOC) | `e2e-playwright/` | merged | HIGH |
| HistoryManager observable load status + manual reload tracking (3 commits) | `4a2c4613e1`, `352bd79f70`, `1f9d239ce1` | merged | HIGH |
| MCP startup optimization + deferred heavy metric loads | commit `1a5433c3c0`, `real_time_monitor.ex` | merged | HIGH |

### 2.4 Issue Intelligence Pipeline (🟢 benefit)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| 29 lib modules, 34 test files (~248 tests), 10-dim scoring (0–100) | `apps/prismatic_issue_intel/` | merged, leaf node | HIGH |
| Atomic graph persistence (tmp → rename), 4 telemetry events | `lib/prismatic_issue_intel/graph.ex`, `telemetry.ex` | merged | HIGH |
| **Gap**: `GitLabIntegration` je deliberate stub (Phase 4 nehotová); KuzuDB backend deferred; **žádný web route / admin UI** | `gitlab_integration.ex` | incomplete | HIGH |

### 2.5 Service Substrate Phase 1 (🟡 partial)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| 1 920 LOC shell libs (common/os/ports/deps), ~90 funkcí | `scripts/services/lib/`, MR !29 | merged | MEDIUM |
| Port model: web 4100, API 4104 (vs dev 4000/4004) | `scripts/services/lib/ports.sh` | merged | MEDIUM |
| **Gap**: pouze Phase 1/50 — CLI neexistuje, launchd/systemd templates chybí, **službu nelze spustit** | session `2026-05-31-prismatic-service-substrate-m5m-phase1-complete.md` | incomplete | HIGH |

### 2.6 Dashboard Phase 1 (🟡 partial)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| Chart.js POC, DashboardTheme token system, OrchestrateLive pilot | `apps/prismatic_web/lib/.../dashboards/`, commit `c6ccddd120`, #1727 | merged | HIGH |
| 7 Elixir + 1 JS hook + ~44 tests; route `/hub/dashboards/orchestrate` (`:hub` auth) | `orchestrate_live.ex`, `dashboard-sparkline.js` | merged | HIGH |
| **Gap**: hardcoded KPIs (`estimate_time_saved: 73.4`, `convergence: 0.214`); latency chart stub; `MetricsCollector` není v supervision tree | `metrics_collector.ex` | incomplete | HIGH |

### 2.7 CI Engine (🔴 LOST)

| Finding | Source | Status | Confidence |
|---------|--------|--------|-----------|
| Claimed: 23 lib modules, 12 mix tasks, 15 test files, 125 tests | memory `2026-05-31-canonical-ci-engine-phase1.md` | **NOT committed** | HIGH |
| Worktree `ci-engine-gitlab-cockpit-20260531` nedostupný; grep `defmodule Prismatic.CI` najde jen doc příklady | `apps/prismatic_web/priv/content/glossary/ci.md` | lost/recoverable? | HIGH |

---

## 3. Topologie & coupling

### 3.1 Dependency DAG (recent additions)

```
prismatic_core  ◄──── fan-in ~90 apps (BOTTLENECK)
   │  recent: adaptive_supervisor_ai_ml_test.exs (+864 L, timeout 300s risk)
   ├── prismatic ──► prismatic_web (42 in_umbrella deps)
   │                    recent: DecisionLandingLive (M, guarded), DevReloaders plug (NEW, runtime-only)
   ├── prismatic_issue_intel   [LEAF — no consumers]
   └── prismatic_embodiment    [LEAF — Rust→prismatic_audio hard dep]

lib/prismatic/nclb/   [ROOT LIB — mimo apps/, mimo supervision boundary]
   ├── runtime coupling: Prismatic.PubSub (jiná OTP app)
   ├── 7× bare rescue (ZERO violation)
   └── 3 query funkce rozbité P1 ETS bugem
```

### 3.2 Bottleneck ranking (fan-in)

| Rank | Module | Dependents | Cascade |
|------|--------|-----------|---------|
| 1 | `prismatic_core` | ~90 apps | Full recompile všech apps |
| 2 | `prismatic` | web + NCLB | Web layer breaks |
| 3 | `prismatic_telemetry` | web, embodiment, … | Observability loss |
| 4 | `prismatic_agents` | prismatic, web | Agent mesh down |
| 5 | `prismatic_mcp` | prismatic, web, tooling | MCP dead → tooling false health |

### 3.3 Duplication matrix (CDUP risk)

| Pattern | Locations | Risk | Action |
|---------|-----------|------|--------|
| `GenServer.whereis` + bare rescue health probe | `nclb/application.ex` ×5, `prismatic_tooling/mcp.ex` | HIGH | Extract `GenServer.safe_probe/2` do `prismatic_core` |
| ETS named-table creation (`:public, :named_table`) | nclb, embodiment, prismatic_core | MEDIUM | Convergováno, no action |
| Weighted status aggregation (`Enum.reduce`) | nclb, prismatic_tooling/quality | LOW | Different domains, acceptable |
| Bare `rescue e ->` | `nclb/application.ex` ×7 | CRITICAL | Typed rescue per ZERO |

---

## 4. Contradiction Ledger (risk)

| # | Contradiction | Evidence For | Evidence Against | File | Priority |
|---|--------------|--------------|------------------|------|----------|
| 1 | `claim_registry.ex` staged "fix" je sémanticky rozbitý | `%Claim{category: category}` kompiluje | V `:ets.match_object/2` expanduje na full struct s ostatními poli `nil` → match jen na claimy kde všechna ostatní pole jsou `nil`; reálné claimy mají `validation_status: :pending` etc. → `get_claims_by_category/1`, `get_claims_by_status/1`, `get_claims_by_location/1` vrátí `[]`. Existující testy (`claim_registry_test.exs:72,95,133`) **selžou** | `lib/prismatic/nclb/claim_registry.ex:116,124,153` | **P1** |
| 2 | NCLB application porušuje ZERO, kterou má vynucovat | — | 7 bare `rescue e ->` (řádky 269,298,343,360,376,393,410,429) + `Process.sleep(2000)`+`Process.sleep(1000)` (řádky 246,254) | `lib/prismatic/nclb/application.ex` | **P0** |
| 3 | NCLB mimo OTP supervision boundary | — | Root `lib/prismatic/nclb/` volá `Phoenix.PubSub` proti `Prismatic.PubSub` z jiné app; crash při startu pokud `prismatic` nenaběhla | `lib/prismatic/nclb/` | **P1** |
| 4 | Pillar count nekonzistentní (17 vs 20 vs 24) | moduledoc říká 17 | `@all_pillars` má 20 atomů, doctest asserts 20, CLAUDE.md říká 24 | `apps/prismatic/lib/mix/tasks/check/doctrines.ex:6,22,33,49,64` | **P2** |
| 5 | 16 orphaned untracked artefaktů | session work produkoval analýzy | Žádný committed; `shellcheck_fixes.patch` neaplikovaný; root-level `.md`/`.sh` porušuje HYGIENE | repo root, `.claude/`, `scripts/` | **P2** |
| 6 | SCTX hook filename mismatch | hook `75-session-context-timestamp-enforcement` existuje | bez `.sh` extension vs docs; dva `75-*` hooks → nedeterministické pořadí | `.githooks/pre-commit.d/` | **P2** |
| 7 | Policy file sprawl (72 souborů pro "no-sprawl" doktrínu) | jeden policy per pillar | Duplikáty: 2× nmnd, 2× sctx, 4× no-bypass | `.aiad/policies/` | **P3** |
| 8 | ZERO "5 394 violations blocking" vs ZERO je blocking pre-commit | hooks existují | Pokud blocking, nemohly by se nahromadit; čísla hand-maintained vs "dynamic stats" claim; nekonzistence 15752 vs 15334 source files | CLAUDE.md | **P3** |
| 9 | MEMORY.md "MR !38 awaiting commit" vs staged tree | TACH stub pattern matchuje | 14 TACH test files nejsou v tomto tree; práce v jiném worktree, memory stale | MEMORY.md | **P3** |

### Pozitivně ověřeno (no contradiction)
- Strategic Presentation: route `/strategic-presentation` v `:secure_authenticated_browser`, controller + test + tracked `priv/` ✅
- HistoryManager fix (`1f9d239ce1`) má regression test (`history_manager_test.exs` +71 L) ✅
- `mix health.score` task existuje ✅
- `adaptive_supervisor_ai_ml_test.exs` keyword→map fix je legitimní oprava syntaxe ✅

---

## 5. Top 10 Benefit Backlog (scored)

**Formula**: `(impact × confidence × validation_clarity) − (effort + risk + blast_radius)`

| Rank | Action | I | C | V | E | R | B | Score |
|------|--------|---|---|---|---|---|---|-------|
| 1 | FIX P1: `claim_registry.ex` ETS match pattern | 5 | 5 | 5 | 1 | 2 | 5 | **117** |
| 2 | FIX P0: `nclb/application.ex` bare rescue + Process.sleep | 5 | 4 | 5 | 2 | 3 | 4 | **91** |
| 3 | CLEANUP: 16 orphaned shell-audit artefaktů | 3 | 5 | 5 | 1 | 1 | 1 | **72** |
| 4 | DOCS: reconcile pillar count (single source of truth z `all_pillars/0`) | 2 | 5 | 5 | 1 | 1 | 1 | **47** |
| 5 | EXTRACT: `GenServer.safe_probe/2` do `prismatic_core` (CDUP) | 3 | 4 | 4 | 2 | 2 | 3 | **41** |
| 6 | GUARD: `String.to_integer` v `claim_registry.ex` extract (SEAL) | 2 | 4 | 4 | 1 | 1 | 2 | **28** |
| 7 | REFACTOR: NCLB → `apps/prismatic_nclb/` (supervision boundary) | 4 | 3 | 3 | 3 | 4 | 4 | **25** |
| 8 | DEDUP: policy files 72 → 24, archive legacy | 2 | 3 | 4 | 2 | 1 | 1 | **20** |
| 9 | RECOVER: CI Engine worktree (pokud na disku existuje) | 4 | 2 | 3 | 3 | 2 | 2 | **17** |
| 10 | WIRE: Dashboard hardcoded KPIs → real orchestration telemetry | 4 | 2 | 2 | 4 | 3 | 2 | **7** |

---

## 6. Doporučený focused wedge

**WEDGE A — Fix P0+P1 doctrine violations + cleanup** (~90 min, HIGH confidence, 280+ benefit bodů)

1. Worktree `claude-168h-fixes-20260606` (WOS doktrína)
2. Fix `claim_registry.ex` ETS pattern (match spec s explicitními `:_` wildcards)
3. Fix `nclb/application.ex` (typed rescues + `Process.send_after/3` místo `Process.sleep`)
4. `test/prismatic/nclb/claim_registry_test.exs` → musí být zelené
5. Cleanup 16 orphaned artefaktů
6. Commit přes `/commit` skill + push + AI review

**Validation matrix:**
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
mix test apps/prismatic/test  # targeted NCLB tests first
mix check.doctrines           # ZERO, SEAL, NMND clean
just wt-doctor && just wt-test fast
```

**Rollback**: `git reset --hard HEAD~1` (izolovaný worktree, nic na main).

---

## 7. Otevřené otázky (vyžadují rozhodnutí / další zkoumání)

1. **CI Engine recovery** — existuje worktree na disku v `~/dev/prismatic-worktrees/`? Pokud ano, recover 125 testů za 2–3 h.
2. **MR !38 status** — landed jinde, nebo stále awaiting?
3. **5 394 ZERO violations** — abandoned branch nebo aspirační číslo?
4. **`prismatic_audio` Rust dep** — compile-time hard dependency v prod, nebo feature-flag gated?

---

## 8. Provenance

- **Git history**: `git log --since="168 hours ago" --name-status --decorate`
- **Session context**: 14 souborů `.claude/session-context/2026-05-31..2026-06-02-*.md`
- **Scope tracing**: file reads přes `apps/prismatic_issue_intel/`, `apps/prismatic_web/lib/.../dashboards/`, `scripts/services/lib/`, `lib/prismatic/nclb/`
- **Coupling**: dependency DAG z `mix.exs` souborů
- **Contradictions**: staged `git diff`, `.githooks/pre-commit.d/` (38 hooks), `.aiad/policies/` (72 files), `check/doctrines.ex`

*Vygenerováno 2026-06-06 v rámci `/orchestrate "/mycelialize: Deep 168h platform benefit extraction"`. Analysis-only — žádné soubory mimo dokumentaci nebyly změněny.*
