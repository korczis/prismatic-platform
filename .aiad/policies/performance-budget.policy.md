---
policy-spec:
  name: "performance-budget"
  version: "1.1.0"
  category: "performance"
  priority: "P1"
  enforcement: "mandatory"
  created: "2026-02-11"
  updated: "2026-04-28"
  author: "ARCHER SUPREME"
  notes: "CZE bilingual upgrade 2026-04-28"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
---

# Výkonový rozpočet platformy — Performance Budget (Performance Budget Policy)

## 🇨🇿 Manažerské shrnutí

Pilíř Performance Budget definuje tvrdé limity výkonu napříč celou Prismatic platformou — od bootu BEAM VM až po latenci API endpointů. Každá komponenta musí dodržet stanovený rozpočet; porušení znamená **blokovaný merge a blokovaný deploy**, dokud není regrese odstraněna. Doktrína vychází z předpokladu, že pomalý kód je rozbitý kód: systém splňující funkční požadavky, ale ne výkonové, je stále selhavší systém.

Platforma tento pilíř vynucuje proto, že výkon je přímo svázán s uživatelskou zkušeností a provozními náklady. Jakékoliv zpomalení bootu nad 10 s, latence prvního požadavku nad 100 ms, paměťová stopa BEAM VM nad 300 MB nebo hloubka message queue nad 100 zpráv aktivuje BLOCKING enforcement. Měkčí limity (kompilace, počty procesů, scheduler utilization) generují WARNING. Pre-commit gate spouští `mix benchmark.startup --check-regression --format json` a porovnává proti baseline; regrese > 20 % je WARNING, > 50 % je BLOCK.

V praxi pilíř pokrývá čtyři kategorie rozpočtů: (1) **startup performance** — full boot < 10 s, per-app start < 500 ms, kompilace inkrementální < 5 s; (2) **memory budgets** — BEAM total < 300 MB, per-process max < 10 MB; (3) **process/ETS budgets** — celkové procesy < 3000, ETS tabulky < 800; (4) **runtime/API latency** — health check < 5 ms, simple GET < 50 ms, complex query < 500 ms, OSINT investigation < 30 s (vše P95). Každá nová GenServer nesmí alokovat > 1 MB při init, polling intervaly musí být ≥ 5 s, žádné `Process.sleep` v init.

Důsledky porušení jsou stupňovité: INFO (log), WARNING (alert + investigate), CRITICAL (block + immediate fix), EMERGENCY (halt all + emergency response). Anti-patterny zakázané doktrínou: synchronní HTTP v init, nahrávání velkých souborů v init, ukládání plného obsahu souborů ve stavu GenServer, neomezený růst ETS. Baseline se ukládá do `.claude/reports/performance/startup_baseline.json` a aktualizuje se přes `mix benchmark.startup --save-baseline`.

## Original English specification

## Purpose

Defines mandatory performance budgets for the Prismatic Platform. All components
MUST meet these budgets. Violations are blocking - no merge, no deploy until fixed.

## Startup Performance Budgets

| Metric | Budget | Warning | Critical | Enforcement |
|--------|--------|---------|----------|-------------|
| Full platform boot | < 10s | > 10s | > 20s | BLOCKING |
| Per-app startup | < 500ms | > 500ms | > 2s | BLOCKING |
| Compilation (incremental) | < 5s | > 5s | > 15s | WARNING |
| Compilation (full --force) | < 30s | > 30s | > 60s | WARNING |
| First request latency | < 100ms | > 100ms | > 500ms | BLOCKING |

## Memory Budgets

| Metric | Budget | Warning | Critical | Enforcement |
|--------|--------|---------|----------|-------------|
| Total BEAM memory at boot | < 300MB | > 300MB | > 500MB | BLOCKING |
| Process memory at boot | < 100MB | > 100MB | > 200MB | WARNING |
| ETS memory at boot | < 50MB | > 50MB | > 100MB | WARNING |
| Per-process memory (max) | < 10MB | > 10MB | > 50MB | BLOCKING |
| Per-ETS table (max) | < 10MB | > 10MB | > 50MB | WARNING |
| Code memory | < 60MB | > 60MB | > 100MB | INFO |
| Binary memory | < 50MB | > 50MB | > 100MB | WARNING |

## Process Budgets

| Metric | Budget | Warning | Critical | Enforcement |
|--------|--------|---------|----------|-------------|
| Total process count | < 3000 | > 3000 | > 5000 | WARNING |
| ETS table count | < 800 | > 800 | > 1500 | WARNING |
| Port count | < 100 | > 100 | > 200 | WARNING |
| Atom count | < 100000 | > 100000 | > 200000 | WARNING |

## Runtime Performance Budgets

| Metric | Budget | Warning | Critical | Enforcement |
|--------|--------|---------|----------|-------------|
| Scheduler utilization (avg) | < 50% | > 50% | > 80% | WARNING |
| Max message queue depth | < 100 | > 100 | > 1000 | BLOCKING |
| GC runs per second (per process) | < 100 | > 100 | > 500 | WARNING |
| IO throughput (min) | > 1MB/s | < 1MB/s | < 100KB/s | WARNING |

## API Latency Budgets (P95)

| Endpoint | Budget | Warning | Critical |
|----------|--------|---------|----------|
| Health check | < 5ms | > 5ms | > 50ms |
| Simple GET | < 50ms | > 50ms | > 200ms |
| Complex query | < 500ms | > 500ms | > 2s |
| OSINT investigation | < 30s | > 30s | > 60s |
| File operation | < 100ms | > 100ms | > 500ms |

## Enforcement Rules

### Pre-Commit Gate

Performance budgets are checked in the pre-commit quality gate:

```bash
mix benchmark.startup --check-regression --format json
```

A regression > 20% from baseline triggers a WARNING.
A regression > 50% from baseline triggers a BLOCK.

### CI/CD Gate

```yaml
performance_check:
  stage: test
  script:
    - mix benchmark.startup --check-regression --format json
    - mix benchmark.runtime --duration 10 --format json
  allow_failure: false
```

### Session Gate

Every Claude session SHOULD run:
1. `mix benchmark.startup --quick` at session start
2. `mix benchmark.startup --check-regression` before committing

### New Code Requirements

1. New GenServers MUST NOT allocate > 1MB on init
2. New ETS tables MUST document expected size
3. New telemetry handlers MUST NOT add > 1ms latency
4. New supervision trees MUST document startup ordering
5. Polling intervals MUST be >= 5 seconds

## Measurement Tools

| Tool | Command | Purpose |
|------|---------|---------|
| Startup Benchmark | `mix benchmark.startup` | Measure boot performance |
| Startup Profiler | `mix profile.startup` | Flame graphs, call trees |
| Runtime Benchmark | `mix benchmark.runtime` | Runtime performance analysis |
| Unified Benchmarks | `mix benchmark.unified` | Cross-app benchmarks |
| Quality Benchmarks | `mix quality.benchmark` | Quality gate performance |

## Regression Detection

Baselines stored in `.claude/reports/performance/startup_baseline.json`.

```bash
# Save new baseline after optimization
mix benchmark.startup --save-baseline

# Check for regression
mix benchmark.startup --check-regression
```

## Violation Protocol

| Level | Trigger | Response |
|-------|---------|----------|
| INFO | Metric within budget | Log only |
| WARNING | Metric exceeds warning threshold | Alert + investigate |
| CRITICAL | Metric exceeds critical threshold | BLOCK + immediate fix |
| EMERGENCY | 2x critical threshold | HALT ALL + emergency response |

## Known Optimizations Applied

1. Logger.info -> Logger.debug for startup messages (2026-02-11)
2. Process.whereis guards for optional GenServers (2026-02-11)
3. Metrics.summary -> Metrics.distribution with buckets (2026-02-11)
4. NMNDCoordinator resilient init (2026-02-11)

## Anti-Patterns (FORBIDDEN)

| Pattern | Why | Alternative |
|---------|-----|-------------|
| `Process.sleep` in init | Blocks supervisor | `{:continue, :delayed_init}` |
| Unbounded ETS growth | Memory leak | TTL eviction or size limits |
| Synchronous HTTP in init | Startup blocking | Async task or lazy init |
| Loading large files in init | Memory spike | Lazy loading or streaming |
| Polling < 5 seconds | CPU waste | >= 5s intervals |
| Storing full file contents in GenServer state | Memory hog | Store paths, read on demand |

---

**Built with NO MERCY, NO DOUBTS.**
**Performance is not optional.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
