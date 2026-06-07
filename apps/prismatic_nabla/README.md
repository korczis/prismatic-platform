# Prismatic NABLA (∇∞) — Epistemický engine

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_nabla` implementuje NABLA-Infinity kognitivní architekturu — 14-úrovňový hierarchický systém zpracování přesvědčení pro pokročilé epistemické reasoning, handling paradoxů a management kognitivního stavu. Symbol nabla (∇) odkazuje na gradient operator, infinity (∞) symbolizuje neukončené learning loop.

V praxi NABLA prochází input postupně 14 úrovněmi: Level 0 raw perception, Level 1 belief formation, Level 2 uncertainty quantification, Level 3 counterfactual reasoning, Level 4 contradiction detection, Level 5 belief revision, Level 6 meta-cognition, Level 7 paradox mapping, Level 8 value alignment, Level 9 identity integration, Level 10 belief decomposition, Level 11-13 reserved, Level ∞ recursive convergence. Každá úroveň má svůj specializovaný processor a sdílí stav přes Blackboard pattern.

Cross-pillar s NCLB (no claim left behind), epistemic-validation policy, decision engine runtime pipeline. Aplikace slouží jako epistemický backbone pro DD scoring, OSINT belief propagation a M&A risk reasoning.

## Abstract

Implements NABLA-Infinity cognitive architecture for hierarchical belief processing, epistemic reasoning, and paradox handling.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**NABLA-Infinity cognitive architecture - a 14-level hierarchical belief processing system for advanced epistemic reasoning, paradox handling, and cognitive state management.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Monte Carlo](../prismatic_monte_carlo/README.md)** - Probabilistic simulation

---

## Overview

Prismatic NABLA implements the **NABLA-Infinity (∇∞)** cognitive architecture - a gradient-based epistemic framework for principled uncertainty handling. The system processes beliefs through 14 hierarchical levels from raw perception to infinite recursive convergence.

### Key Features

- **Multi-Level Cognitive Processing** - 14 levels from raw perception to infinite recursion
- **Belief Management** - Formation, contradiction detection, paradox mapping
- **Epistemic Reasoning** - Knowledge representation and uncertainty handling
- **Identity Modeling** - Self-model construction and maintenance
- **Trauma/Crisis Handling** - Belief decomposition and reconstruction

## The 14 Levels

| Level | Name | Purpose |
|-------|------|---------|
| 0 | Raw Perception | Subsymbolic input processing |
| 1 | Belief Formation | Convert signals to structured beliefs |
| 2 | Recursive Belief | Higher-order belief processing |
| 3 | Emotional Modulation | Affect-based belief weighting |
| 4 | Contradiction Detection | Identify logical conflicts |
| 5 | Social Inference | Agent and intention modeling |
| 6 | Metacognitive Echo | Beliefs about beliefs |
| 7 | Paradox Mapping | Handle contradictions without resolution |
| 8 | Ethical Resonance | Value alignment processing |
| 9 | Self Modeling | Identity integration |
| 10 | Belief Decomposition | Crisis handling and reconstruction |
| 11 | Pattern Recognition | Cross-level pattern detection |
| 12 | Philosophical Override | Deep reasoning synthesis |
| 13 | Formal Validation | Lean4 proof integration |
| ∞ | Recursive Convergence | Infinite self-reference handling |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_nabla, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# Process input through all levels
{:ok, result} = PrismaticNabla.process("The sky is blue")

# Process with options
{:ok, result} = PrismaticNabla.process(input,
  levels: 0..7,
  context: %{agent_id: "agent-1"},
  timeout: 30_000
)

# Access belief state
beliefs = result.beliefs
contradictions = result.contradictions
```text

## Architecture

```elixir
Input → Level 0 (Perception) → Level 1 (Belief Formation) → ... → Level ∞ (Convergence)
            ↓                         ↓                              ↓
        Blackboard ←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←
```text

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticNabla` | Main API |
| `PrismaticNabla.LevelCoordinator` | Orchestrates level execution |
| `PrismaticNabla.Blackboard` | Shared state between levels |
| `PrismaticNabla.SafetyGuards` | Prevents runaway processing |
| `PrismaticNabla.Types.Belief` | Belief data structure |
| `PrismaticNabla.Levels.*` | Individual level implementations |

## 7 Non-Negotiable Axioms

| Axiom | Enforcement | Description |
|-------|-------------|-------------|
| Signal Plurality | HARD | Minimum 2 signals for belief |
| Contradiction Evidence | HARD | Preserve both sides, never discard |
| Absence Informative | SOFT | Missing signals tracked |
| Time Decay | HARD | Mandatory timestamps |
| Unknown Valid | HARD | "I don't know" is valid |
| Source Independence | SOFT | Independent sources weighted |
| Provenance Mandatory | HARD | All beliefs traceable |

## Configuration

```elixir
config :prismatic_nabla,
  max_levels: 14,
  default_timeout: 30_000,
  safety_guards: true,
  max_beliefs_per_level: 1000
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
cd apps/prismatic_nabla
mix test
```

## Dependencies

- `prismatic_core` - Core types and utilities
- `prismatic_agents` - Agent integration
- `jason` - JSON encoding

## AIAD Integration

### Related Agents
- **[epistemic-intelligence-specialist](.aiad/agents/)** - Epistemic reasoning expertise
- **[nabla-coordinator](.aiad/agents/)** - NABLA orchestration

### Related Commands
- **/analyze** - Deep analysis operations
- **/investigate** - Investigation with epistemic reasoning

### Doctrine Compliance
- **NABLA (∇∞)** - Core epistemic framework
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Trinity Gate** - 4-layer validation integration

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Monte Carlo](../prismatic_monte_carlo/CLAUDE.md)** - Probabilistic simulation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands
- **[NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md)** - Epistemic framework

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
*NABLA-Infinity: Where uncertainty meets precision*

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

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticNabla`
- `PrismaticNabla.Application`
- `PrismaticNabla.Axioms`
- `PrismaticNabla.BayesianFeedbackLoop`
- `PrismaticNabla.Bridges.ThreeNLBridge`
- `PrismaticNabla.Confidence`
- `PrismaticNabla.Connectors.DarkOpsConnector`
- `PrismaticNabla.Connectors.L10DecompositionConnector`
- `PrismaticNabla.Connectors.L11PatternConnector`
- `PrismaticNabla.Connectors.L4ContradictionConnector`
- `PrismaticNabla.Connectors.L7ParadoxConnector`
- `PrismaticNabla.Contradiction`
- `PrismaticNabla.Core.Blackboard`
- `PrismaticNabla.Core.ConsciousnessDetection`
- `PrismaticNabla.Core.ConvergenceDetector`
- `PrismaticNabla.Core.LevelCoordinator`
- `PrismaticNabla.Core.RecursionManager`
- `PrismaticNabla.Core.SafetyGuards`
- `PrismaticNabla.DarkOpsMode`
- `PrismaticNabla.EpistemicStateMachine`
- `PrismaticNabla.Evidence`
- `PrismaticNabla.FailureHandler`
- `PrismaticNabla.GraphEvidence`
- `PrismaticNabla.Hypothesis`
- `PrismaticNabla.Identity`
- `PrismaticNabla.L3Linguistic.ConfidenceScorer`
- `PrismaticNabla.L3Linguistic.NormativePrevention`
- `PrismaticNabla.L3Linguistic.PatternMatcher`
- `PrismaticNabla.L3Linguistic.Rewriter`
- `PrismaticNabla.L3Linguistic.StreamFilter`
- `PrismaticNabla.Lean4Integration`
- `PrismaticNabla.LeanBridge`
- `PrismaticNabla.Levels.BeliefDecomposition`
- `PrismaticNabla.Levels.BeliefFormation`
- `PrismaticNabla.Levels.ContradictionDetection`
- `PrismaticNabla.Levels.EmotionalModulation`
- `PrismaticNabla.Levels.EthicalResonance`
- `PrismaticNabla.Levels.FormalValidation`
- `PrismaticNabla.Levels.LevelBehaviour`
- `PrismaticNabla.Levels.MetacognitiveEcho`
- `PrismaticNabla.Levels.ParadoxMapping`
- `PrismaticNabla.Levels.PatternRecognition`
- `PrismaticNabla.Levels.PhilosophicalOverride`
- `PrismaticNabla.Levels.RawPerception`
- `PrismaticNabla.Levels.RecursiveBelief`
- `PrismaticNabla.Levels.RecursiveConvergence`
- `PrismaticNabla.Levels.SelfModeling`
- `PrismaticNabla.Levels.SocialInference`
- `PrismaticNabla.Output`
- `PrismaticNabla.ProhibitionsEnforcer`
- `PrismaticNabla.PrologBridge`
- `PrismaticNabla.ReasoningCoordinator`
- `PrismaticNabla.Refusal`
- `PrismaticNabla.TrinityGate`
- `PrismaticNabla.Types.Belief`
- `PrismaticNabla.Types.ConsciousnessIndicator`
- `PrismaticNabla.Types.EpistemicState`
- `PrismaticNabla.Types.Modality`
- `PrismaticNabla.Types.Signal`
- `PrismaticNabla.Types.Trait`
- `PrismaticNabla.UnifiedEpistemicStore`
<!-- /RDME:MODULE-INDEX -->
