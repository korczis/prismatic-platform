# Aplikace Prismatic Intelligence — Engine sjednoceného rozhodování (Prismatic Intelligence)

## 🇨🇿 Manažerské shrnutí

`prismatic_intelligence` je centrální Intelligence Engine platformy Prismatic, který sjednocuje rozhodovací logiku, vyhodnocování kvality rozhodnutí a kontinuální učení do jednoho koherentního rámce. Modul řeší fundamentální problém OSINT a due diligence systémů: jak činit kalibrovaná rozhodnutí pod nejistotou, měřit jejich přesnost vůči reálným výsledkům a postupně zlepšovat výkon agentů. Architektura sleduje jednoduchý ale silný cyklus: vstup → Decision Coordinator → výběr strategie → rozhodnutí → výsledek → Evaluation Pipeline → Agent Profile → zpětnovazební smyčka, která adaptuje váhy strategií podle prokázané úspěšnosti.

Engine nabízí tři pluggable rozhodovací strategie pro různé scénáře: **Bayesian** (optimální pro pravděpodobnostní evidenci, aktualizuje priors přes Bayesovu větu — ideální pro postupné hromadění důkazů u entit), **Competing Hypotheses (ACH)** (analýza konkurenčních hypotéz penalizující inkonzistence — standard zpravodajské analýzy pro situace s více možnými vysvětleními), a **Monte Carlo** (stochastická simulace pro kvantifikaci nejistoty — využití při komplexních scénářích s mnoha proměnnými). Každé rozhodnutí je vyhodnocováno vůči skutečnému outcome pomocí metrik jako Brier score (kvalita kalibrace, čím nižší tím lepší), accuracy a calibration error (rozdíl mezi deklarovanou a reálnou přesností).

Klíčovou inovací je **Benchmark Suite s Kill Switch metrikami** — systematické testování strategií proti ground truth datasetům s breakdown podle obtížnosti a automatickou detekcí kritického zhoršení (`check_kill_switches/1` vrací atomy jako `:critical_accuracy`, které mohou spouštět rollback strategie). ETS-backed Agent Profile Registry sleduje výkon jednotlivých agentů, takže platforma dokáže rozhodovat, kterému agentovi důvěřovat pro daný typ úkolu. `prismatic_intelligence` je **dynamickou výkladní deskou kvality** celé platformy — napájí Decision Engine, Calibration Dashboard, DD pipeline a SEADF auto-evolution framework. Závisí pouze na lehkých externích knihovnách (`phoenix_pubsub`, `jason`, `uuid`, `telemetry`).

## Original English content

# Prismatic Intelligence

[Parent](../README.md)

Intelligence Engine for the Prismatic Platform - unified decision-making, evaluation, and learning.

## Architecture

```
Input → Decision Coordinator → Strategy Evaluation → Decision
                                                        ↓
Feedback Loop ← Agent Profile ← Evaluation Pipeline ← Outcome
                    ↓
            Benchmark Suite → Kill Switch Metrics
```

## Components

| Component | Module | Purpose |
|-----------|--------|---------|
| Decision Coordinator | `Decision.Coordinator` | Orchestrates decisions with pluggable strategies |
| Bayesian Strategy | `Decision.Strategies.Bayesian` | Evidence-weighted Bayesian inference |
| ACH Strategy | `Decision.Strategies.CompetingHypotheses` | Analysis of Competing Hypotheses |
| Monte Carlo Strategy | `Decision.Strategies.MonteCarlo` | Stochastic simulation-based evaluation |
| Evaluation Pipeline | `Evaluation.Pipeline` | Measures decision quality against outcomes |
| Benchmark Suite | `Evaluation.Benchmark` | Systematic testing with ground truth |
| Feedback Loop | `Feedback.Loop` | Learns from evaluations, adapts weights |
| Agent Profile Registry | `AgentProfile.Registry` | ETS-backed per-agent performance tracking |

## Usage

```elixir
alias PrismaticIntelligence, as: Intel
alias PrismaticIntelligence.Types.Hypothesis

# 1. Create hypotheses
h1 = Hypothesis.new("Entity is legitimate", confidence: 0.6)
h2 = Hypothesis.new("Entity is shell company", confidence: 0.3)

# 2. Make decision
{:ok, decision} = Intel.decide("Is entity legitimate?", [h1, h2], evidence, :bayesian)

# 3. Evaluate against actual outcome
{:ok, eval} = Intel.evaluate(decision.id, %{risk: :low, confidence: 0.8})

# 4. Check agent performance
{:ok, profile} = Intel.agent_profile("osint-agent-1")
```

## Strategies

- **`:bayesian`** - Best for probabilistic evidence. Updates priors via Bayes' theorem.
- **`:competing_hypotheses`** - Best for intelligence analysis. Penalizes inconsistencies (ACH).
- **`:monte_carlo`** - Best for uncertainty quantification. Runs stochastic simulations.

## Benchmarking

```elixir
alias PrismaticIntelligence.Evaluation.Benchmark

# Run benchmark suite
cases = Benchmark.entity_risk_cases()
result = Benchmark.run_suite(cases, :bayesian)

result.accuracy         # Overall accuracy
result.brier_score      # Calibration quality (lower = better)
result.by_difficulty    # Per-difficulty breakdown
result.calibration_error # Confidence vs reality gap

# Check kill switches
triggers = Benchmark.check_kill_switches(result)
# => [] (healthy) or [:critical_accuracy, ...] (problems)
```

## Testing

```bash
cd apps/prismatic_intelligence
mix test
```

## Dependencies

- `phoenix_pubsub` - Event broadcasting
- `jason` - JSON encoding
- `uuid` - Unique identifiers
- `telemetry` - Observability

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)**

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)

### Sibling Apps — Intelligence Fusion

- `prismatic_intelligence` _(this app)_
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_property_intelligence`](../prismatic_property_intelligence/README.md)
- [`prismatic_quality_intelligence`](../prismatic_quality_intelligence/README.md)
- [`prismatic_visitor_intelligence`](../prismatic_visitor_intelligence/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `BenchmarkCase`
- `BenchmarkResult`
- `PrismaticIntelligence`
- `PrismaticIntelligence.AgentProfile.Registry`
- `PrismaticIntelligence.Application`
- `PrismaticIntelligence.Decision.Coordinator`
- `PrismaticIntelligence.Decision.Strategies.Bayesian`
- `PrismaticIntelligence.Decision.Strategies.CompetingHypotheses`
- `PrismaticIntelligence.Decision.Strategies.MonteCarlo`
- `PrismaticIntelligence.Decision.Strategy`
- `PrismaticIntelligence.Evaluation.Benchmark`
- `PrismaticIntelligence.Evaluation.Pipeline`
- `PrismaticIntelligence.Feedback.Loop`
- `PrismaticIntelligence.Types.Decision`
- `PrismaticIntelligence.Types.Evaluation`
- `PrismaticIntelligence.Types.Feedback`
- `PrismaticIntelligence.Types.Hypothesis`
- `PrismaticIntelligence.WMD.ContestabilityContract`
- `PrismaticIntelligence.WMD.ContestabilityEnvelope`
- `TruthSpec`
<!-- /RDME:MODULE-INDEX -->
