# Aplikace Prismatic Safety — Bezpečnostní pojistky a kvalitativní obrana (Prismatic Safety)

## 🇨🇿 Manažerské shrnutí

Prismatic Safety je kritická bezpečnostní infrastruktura platformy: vrstva ochranných pojistek (guardrails), prediktivní prevence regresí a autonomního monitoringu zdraví. Klíčová odpovědnost — udržet kvalitativní skóre platformy na 100/100 prostřednictvím proaktivního pozorování a včasných intervencí. Aplikace kombinuje patterny circuit breakerů, rate limiting, autorizační brány a kvalitativní enforcement do jednoho ucelenného obranného systému.

Srdcem řešení je **Quality Floor Guardian** — autonomní GenServer, který kontinuálně sleduje skóre a reaguje podle čtyř eskalačních úrovní: OPTIMAL (100–99 %, jen monitoring), WARNING (98–99 %, alert a investigace), CRITICAL (95–98 %, spuštění auto-evolution) a EMERGENCY (<95 %, blokování commitů a eskalace). Detekované rizikové vzory zahrnují anti-patterny `length() > 0`, nové `Process.sleep` volání, chybějící `@spec` anotace a nebezpečné přístupy k mapám. Quality DNA systém zajišťuje cross-session perzistenci kvalitativního stavu — žádná regrese tak nepřežije přes hranici sezení.

Predictive Pre-Commit modul provádí analýzu rizika regrese před každým commitem na základě historických violací (evolutionary immunity — systém se učí z vlastních minulých chyb). Circuit breakery a konfigurovatelný rate limiting (default 1000 API volání / 60 s, 10 těžkých operací / 60 s) chrání platformu před přetížením. PubSub broadcasting všech bezpečnostních událostí umožňuje navazujícím aplikacím real-time reakci. Doktrína „NO MERCY, NO DOUBTS" je zde implementována jako kód, ne jen jako pravidlo.

## Original English content

# Prismatic Safety
## Abstract

Safety and threat detection system providing risk assessment, security monitoring, and incident response capabilities.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Safety guardrails, quality floor protection, and autonomous platform health monitoring.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[Quality Intelligence](../prismatic_quality_intelligence/README.md)** - Quality system

---

## Overview

Prismatic Safety provides critical safety infrastructure for the platform, including quality floor guardian, predictive regression prevention, and autonomous healing capabilities. It ensures the platform maintains 100/100 quality score through proactive monitoring and intervention.

### Key Features

- **Quality Floor Guardian** - Autonomous quality monitoring GenServer
- **Predictive Pre-Commit** - Regression risk analysis before commits
- **Quality DNA System** - Cross-session quality state persistence
- **Emergency Protection** - Automatic commit blocking on quality degradation
- **Evolutionary Immunity** - Learning from past violations

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_safety, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# Start Quality Floor Guardian
{:ok, _pid} = PrismaticSafety.QualityFloorGuardian.start_link([])

# Check current status
%{score: 100, level: :optimal} = PrismaticSafety.QualityFloorGuardian.get_status()

# Emergency protection
:ok = PrismaticSafety.QualityFloorGuardian.emergency_block("Critical change")

# Get quality DNA
{:ok, dna} = PrismaticSafety.QualityDNA.load_current_state()
```text

## Architecture

```elixir
PrismaticSafety
├── QualityFloorGuardian    # Real-time quality monitoring
│   ├── Monitor             # Continuous score tracking
│   ├── Alerting            # Warning/critical alerts
│   └── Intervention        # Auto-evolution triggers
├── QualityDNA              # Cross-session persistence
│   ├── StateManager        # Quality state tracking
│   └── ContinuityChecker   # Session handoff validation
├── PredictiveAnalysis      # Regression prediction
│   ├── RiskScorer          # Pattern-based risk assessment
│   └── PreCommitGuard      # Commit-time validation
└── EmergencyProtocol       # Crisis response
    ├── CommitBlocker       # Prevents quality violations
    └── AutoEvolution       # Automatic quality restoration
```text

## Enforcement Levels

| Level | Score Range | Action |
|-------|-------------|--------|
| **OPTIMAL** | 100-99% | Monitor only |
| **WARNING** | 98-99% | Alert + investigation |
| **CRITICAL** | 95-98% | Auto-evolution trigger |
| **EMERGENCY** | <95% | Block commits + escalate |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticSafety` | Main API |
| `PrismaticSafety.QualityFloorGuardian` | Real-time quality monitoring |
| `PrismaticSafety.QualityDNA` | Cross-session quality persistence |
| `PrismaticSafety.PredictiveAnalysis` | Regression risk prediction |
| `PrismaticSafety.EmergencyProtocol` | Crisis response |

## Configuration

```elixir
config :prismatic_safety,
  quality_floor: 95,
  warning_threshold: 99,
  critical_threshold: 98,
  emergency_threshold: 95,
  auto_evolution_enabled: true,
  commit_blocking_enabled: true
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
cd apps/prismatic_safety
mix test
```

## Dependencies

- `prismatic` - Core platform
- `prismatic_quality_intelligence` - Quality system
- `jason` - JSON encoding
- `telemetry` - Observability

## AIAD Integration

### Related Agents
- **[safety-guardian-specialist](.aiad/agents/)** - Safety domain expertise
- **[quality-floor-coordinator](.aiad/agents/)** - Quality monitoring

### Related Commands
- **/quality** - Quality gate operations
- **/heal** - Auto-healing operations
- **/emergency** - Crisis response

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Quality Floor Guardian** - Autonomous protection
- **Extra Mile Infrastructure** - Beyond 100/100 maintenance

## Links

- **[Quality Intelligence](../prismatic_quality_intelligence/CLAUDE.md)** - Quality system
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands
- **[Quality DNA](../../.claude/quality-dna/)** - Quality state persistence

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
*ARCHER SUPREME Extra Mile: Defending Perfection*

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

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_manipulation`](../prismatic_manipulation/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- [`prismatic_quality_intelligence`](../prismatic_quality_intelligence/README.md)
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

- `Anchor`
- `ApprovalToken`
- `Baseline`
- `ChannelToken`
- `Config`
- `ContainmentAction`
- `Evidence`
- `Incident`
- `Message`
- `Mix.Tasks.Integration.Map`
- `Mix.Tasks.Quality.Predict`
- `Mix.Tasks.SelfHeal`
- `ModificationRequest`
- `NormalizationAssessment`
- `Prismatic.Safety.AgentChannelRestrictions`
- `Prismatic.Safety.AuthorizedWeaponization`
- `Prismatic.Safety.AutohealAutoevolveSafetyLimits`
- `Prismatic.Safety.BuildIntelligence`
- `Prismatic.Safety.CrossAppIntegrationMapper`
- `Prismatic.Safety.EnhancedQualityGuardian`
- `Prismatic.Safety.EpistemologicalGuardrails`
- `Prismatic.Safety.EvolutionaryImmunity`
- `Prismatic.Safety.Gen15RollbackCoordinator`
- `Prismatic.Safety.Gen16AutonomousEvolutionEngine`
- `Prismatic.Safety.Gen16ConsciousnessPipeline`
- `Prismatic.Safety.Gen16OmegaPointTrinityGate`
- `Prismatic.Safety.Gen16UnifiedAxioms`
- `Prismatic.Safety.Gen19TwelveLayerConsciousnessTrinityGate`
- `Prismatic.Safety.Gen20.ConsciousnessAPI`
- `Prismatic.Safety.Gen20.ConsciousnessPipeline`
- `Prismatic.Safety.Gen20.EvolutionSafetyBoundaries`
- `Prismatic.Safety.Gen20.FederationNode`
- `Prismatic.Safety.Gen20.FederationRegistry`
- `Prismatic.Safety.Gen20.TrinityGate`
- `Prismatic.Safety.HumanInTheLoop`
- `Prismatic.Safety.ImmutableCore`
- `Prismatic.Safety.InfluenceLoopDetector`
- `Prismatic.Safety.MendelEvolutionConstraints`
- `Prismatic.Safety.MycelialSafetyBrake`
- `Prismatic.Safety.NMNDCoordinator`
- `Prismatic.Safety.NormalizaceUcinkuDetection`
- `Prismatic.Safety.Prediction.QualityPredictionEngine`
- `Prismatic.Safety.QualityFloorGuardian`
- `Prismatic.Safety.RealityTestingFramework`
- `Prismatic.Safety.RegressionTestEnforcer`
- `Prismatic.Safety.SafetyAuditLog`
- `Prismatic.Safety.SelfHealing.CircuitBreakerRegistry`
- `Prismatic.Safety.SelfHealing.Coordinator`
- `Prismatic.Safety.SelfHealing.FailurePatternEngine`
- `Prismatic.Safety.SelfHealing.HealingStrategyEngine`
- `Prismatic.Safety.SelfHealing.Supervisor`
- `Prismatic.Safety.SingularityMonitor`
- `Prismatic.Safety.TranscendentTrinityGate`
- `Prismatic.Safety.TrinityGateEnhanced`
- `Prismatic.Safety.WeaponizationIncidentResponse`
- `Prismatic.Safety.WeaponizationPrevention`
- `PrismaticSafety`
- `PrismaticSafety.Application`
- `PrismaticSafety.AtomSafety`
- `PrismaticSafety.CrossAppIntegrationMapper`
- `PrismaticSafety.Dependency.AlertSystem`
- `PrismaticSafety.Dependency.DependencyQuantifier`
- `PrismaticSafety.Dependency.InteractionAnalyzer`
- `PrismaticSafety.Dependency.MetricsExporter`
- `PrismaticSafety.Dependency.NeuralPatternRecognizer`
- `PrismaticSafety.NI12MetaEpistemicCircuitBreaker`
- `PrismaticSafety.TestGeneration.AstAnalyzer`
- `PrismaticSafety.TestGeneration.TestGenerator`
- `PrismaticSafety.TestGeneration.TestTemplates`
- `VerificationResult`
<!-- /RDME:MODULE-INDEX -->
