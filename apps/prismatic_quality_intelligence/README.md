# Prismatic Quality Intelligence — Samoevolující systém kvalitní inteligence

## Manažerské shrnutí

`prismatic_quality_intelligence` je autonomní systém řízení kvality kódu, který kombinuje 3NL (Three-Layer Neural Learning) inteligenci s genetickými algoritmy pro samostatnou optimalizaci kvalitních pravidel a self-healing mechanismy pro automatické opravy porušení. Cílem je systém, který nikdy neregresuje, kontinuálně se zlepšuje a sám se opravuje.

### Klíčové schopnosti

- **3NL Intelligence Core** — třívrstvá analýza: L1 Logic (Prolog inference), L2 Neural (rozpoznávání vzorů), L3 Linguistic (NLP analýza commit zpráv a PR)
- **Evolution Engine** — genetické algoritmy pro optimalizaci kvalitních pravidel (populace 100, mutation rate 15 %, crossover 70 %, elitismus top 10)
- **Healing Engine** — víceúrovňové self-healing: reactive (oprav teď), predictive (oprav před manifestací), preventive (zpevnění systému), autonomous (plná samosprávra s rollback)
- **GitLab Sync** — real-time synchronizace: automatické vytváření issues, MR komentáře, pipeline integrace, quality dashboard

### Fusion strategie

Tři vrstvy 3NL se fúzují čtyřmi strategiemi: Weighted (default, váhy L1=0.30, L2=0.40, L3=0.30), Consensus (shoda všech vrstev), Attention (pozornost na anomálie), Cascade (sekvenční filtrace). Fitness evaluace v Evolution Engine používá tuto fúzovanou metriku jako selekční tlak.

### Typický cyklus

Detekce porušení → 3NL analýza → genetická evoluce pravidla → reactive healing fix → vytvoření GitLab issue/MR komentáře → telemetrické vyhodnocení. Healing podporuje rollback poslední opravy. Evoluce běží v hodinových intervalech, healing každých 15 minut, GitLab sync každých 5 minut.

### Pozice v ekosystému

Integrace s `Prismatic.AutoEvolution.mega_evolve()` a `PrismaticSafety.QualityFloorGuardian`. Závisí na `prismatic_3nl` (jazykový framework), `prismatic_safety` (guardrails), `prismatic_storage` (úložiště). MIT licence.

---

# Prismatic Quality Intelligence
## Abstract

Quality assurance and intelligence platform for test coverage analysis, code quality metrics, and continuous improvement.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Self-Evolving Quality Intelligence System with 3NL Integration.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Safety](../prismatic_safety/README.md)** - Safety guardrails

---

## Overview

A revolutionary autonomous quality management system that combines:

- **3NL Intelligence**: Three-Layer Neural Learning (Logic + Neural + Linguistic)
- **Self-Evolution**: Genetic algorithms for quality rule optimization
- **Self-Healing**: Autonomous violation detection and fixing
- **GitLab Integration**: Real-time quality monitoring and issue management

## Architecture

```elixir
+------------------------------------------------------------------+
|                  QUALITY INTELLIGENCE SYSTEM                      |
+------------------------------------------------------------------+
|  +----------------------------------------------------------+    |
|  |                    3NL INTELLIGENCE CORE                  |    |
|  |  +------------+   +-----------+   +---------------+      |    |
|  |  | L1: LOGIC  |   | L2: NEURAL|   | L3: LINGUISTIC|      |    |
|  |  | Prolog KB  |   | Pattern   |   | NLP Analysis  |      |    |
|  |  | Inference  |   | Recogn.   |   | Commit Msgs   |      |    |
|  |  +-----+------+   +-----+-----+   +-------+-------+      |    |
|  |        |               |                 |               |    |
|  |        +---------------+-----------------+               |    |
|  |                        v                                 |    |
|  |              +-------------------+                       |    |
|  |              |   FUSION ENGINE   |                       |    |
|  |              +-------------------+                       |    |
|  +----------------------------------------------------------+    |
|                                                                   |
|  +----------------+  +----------------+  +------------------+    |
|  | SELF-EVOLUTION |  | SELF-HEALING   |  | GITLAB SYNC      |    |
|  | Genetic Algos  |  | Auto-fix       |  | Issue Creation   |    |
|  | Rule Mutation  |  | Rollback       |  | MR Integration   |    |
|  | Fitness Eval   |  | Security Patch |  | Quality Dash     |    |
|  +----------------+  +----------------+  +------------------+    |
+------------------------------------------------------------------+
```text

## Quick Start

```elixir
# Start the system
{:ok, _pid} = PrismaticQualityIntelligence.start_link()

# Run quality analysis with 3NL
{:ok, analysis} = PrismaticQualityIntelligence.analyze(%{
  files: ["lib/my_app.ex"],
  metrics: %{quality_score: 95}
})

# Trigger self-evolution
{:ok, result} = PrismaticQualityIntelligence.evolve()

# Auto-heal violations
{:ok, healed} = PrismaticQualityIntelligence.heal()

# Sync with GitLab
{:ok, synced} = PrismaticQualityIntelligence.sync_gitlab()
```text

## Components

### 3NL Intelligence Core

Deep integration with Three-Layer Neural Learning:

- **L1 Logic**: Prolog-based quality rule inference
- **L2 Neural**: Pattern recognition for degradation detection
- **L3 Linguistic**: NLP analysis of commits and PRs

```elixir
# Analyze using 3NL
{:ok, result} = PrismaticQualityIntelligence.ThreeNLCore.analyze(context)

# Query the knowledge base
{:ok, solutions} = PrismaticQualityIntelligence.ThreeNLCore.query_kb(:quality_violation, [:Score])
```text

### Evolution Engine

Genetic algorithm-based quality rule optimization:

```elixir
# Run evolution for 10 generations
{:ok, result} = PrismaticQualityIntelligence.EvolutionEngine.evolve(10)

# Get the best evolved rule
{:ok, best} = PrismaticQualityIntelligence.EvolutionEngine.get_best_rule()
```text

### Healing Engine

Multi-level self-healing:

```elixir
# Reactive healing (fix current violations)
{:ok, result} = PrismaticQualityIntelligence.HealingEngine.run_cycle(:reactive)

# Autonomous healing (full self-management)
{:ok, result} = PrismaticQualityIntelligence.HealingEngine.run_cycle(:autonomous)

# Rollback if needed
{:ok, result} = PrismaticQualityIntelligence.HealingEngine.rollback(1)
```text

### GitLab Sync

Real-time GitLab integration:

```elixir
# Create issue for violation
{:ok, issue} = PrismaticQualityIntelligence.GitLabSync.create_issue(violation)

# Add comment to MR
{:ok, comment} = PrismaticQualityIntelligence.GitLabSync.comment_on_mr(mr_iid, "Quality check passed!")

# Trigger quality pipeline
{:ok, pipeline} = PrismaticQualityIntelligence.GitLabSync.trigger_pipeline(ref: "main")
```text

## Configuration

```elixir
# config/config.exs
config :prismatic_quality_intelligence,
  # Evolution settings
  evolution_interval: :timer.hours(1),
  population_size: 100,
  mutation_rate: 0.15,

  # Healing settings
  healing_interval: :timer.minutes(15),
  max_fixes_per_cycle: 50,

  # GitLab settings
  gitlab_sync_interval: :timer.minutes(5),
  auto_create_issues: true
```text

Environment variables:

```bash
export GITLAB_TOKEN="glpat-xxxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
```elixir

## Telemetry Events

```elixir
# Main module
[:prismatic_quality_intelligence, :analyze]
[:prismatic_quality_intelligence, :evolve]
[:prismatic_quality_intelligence, :heal]
[:prismatic_quality_intelligence, :initialized]

# Evolution Engine
[:prismatic_quality_intelligence, :evolution, :evolution_completed]

# Healing Engine
[:prismatic_quality_intelligence, :healing, :heal_completed]

# GitLab Sync
[:prismatic_quality_intelligence, :gitlab_sync, :sync_completed]
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_quality_intelligence
mix test
```

## AIAD Integration

### Related Agents
- **[quality-intelligence-specialist](.aiad/agents/)** - Quality domain expertise
- **[evolution-coordinator](.aiad/agents/)** - Genetic evolution orchestration

### Related Commands
- **/evolve** - Trigger quality rule evolution
- **/heal** - Auto-heal quality violations
- **/quality** - Quality analysis operations

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **3NL Architecture** - Three-layer neural learning
- **Self-Evolution** - Genetic algorithm optimization

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Safety](../prismatic_safety/CLAUDE.md)** - Safety guardrails
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

## License

MIT

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_safety`](../prismatic_safety/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)

### Sibling Apps — Intelligence Fusion

- [`prismatic_intelligence`](../prismatic_intelligence/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_property_intelligence`](../prismatic_property_intelligence/README.md)
- `prismatic_quality_intelligence` _(this app)_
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

- `PrismaticQualityIntelligence`
- `PrismaticQualityIntelligence.Application`
- `PrismaticQualityIntelligence.EvolutionEngine`
- `PrismaticQualityIntelligence.GitLabSync`
- `PrismaticQualityIntelligence.HealingEngine`
- `PrismaticQualityIntelligence.PerformanceOptimizer`
- `PrismaticQualityIntelligence.PerformanceTelemetry`
- `PrismaticQualityIntelligence.ThreeNLCore`
<!-- /RDME:MODULE-INDEX -->
