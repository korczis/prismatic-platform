+++
title = "Autonomous Self-Healing"
weight = 8
[extra]
icon = "shield"
color = "emerald"
description = "Platform capability for automatic detection and resolution of quality degradation and system issues"
+++

## Overview

Autonomous [Self-Healing](@/glossary/self-healing.md) enables the Prismatic Platform to detect, diagnose, and resolve quality degradation and system issues without human intervention. The system maintains a quality floor of 100/100 through continuous monitoring and automated correction. This capability spans five escalation levels, from instant pattern fixes to architectural improvements, creating a platform that actively resists entropy and quality decay.

The self-healing infrastructure builds on [OTP](@/glossary/otp.md)'s foundational "let it crash" philosophy but extends it far beyond process restart. Where OTP [supervisors](@/glossary/supervisor.md) restart failed processes, the Prismatic self-healing system detects quality degradation patterns, diagnoses root causes, generates corrective patches, applies them with full test verification, and reports outcomes -- all without human intervention. This is the difference between recovering from failure and preventing degradation.

## Healing Levels

The five-level hierarchy ensures proportionate response to issues of varying scope and complexity:

| Level | Scope | Response Time | Trigger | Example |
|-------|-------|---------------|---------|---------|
| **L1 - Pattern Fix** | Individual code patterns | Immediate (< 1s) | Known anti-pattern detected | `length(list) > 0` replaced with `list != []` |
| **L2 - Module Heal** | Module-level issues | Minutes | Module [quality gate](@/glossary/quality-gates.md) failure | Missing [typespec](@/glossary/typespec.md), [Credo](@/glossary/credo.md) violation |
| **L3 - App Recovery** | Application-level problems | Minutes to hours | App compilation failure, test regression | Dependency conflict, breaking API change |
| **L4 - System Heal** | Cross-app systemic issues | Hours | Platform-wide quality score drop | Shared dependency upgrade cascade |
| **L5 - Architecture** | Architectural improvements | Planned cycles | Structural optimization opportunity | Module extraction, supervision tree redesign |

### Level Escalation Protocol

```
L1 (Pattern) --> L2 (Module) --> L3 (App) --> L4 (System) --> L5 (Architecture)
     |                |              |             |                |
  Auto-fix        Auto-fix       Diagnose      Coordinate      Plan + Review
  + Verify        + Test         + Plan         + Execute       + Approve
  (instant)       (minutes)      (hours)        (hours)         (planned)
```

Escalation follows a strict protocol: if L1 cannot resolve an issue within its scope, it escalates to L2. If L2 fails, L3 takes over. At each level, the full diagnostic context is preserved and passed to the next level, ensuring no information is lost during escalation.

## Components

### Quality Floor Guardian

The [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) is the central monitoring process that continuously evaluates platform quality and triggers healing when scores deviate from the floor.

| Score Range | Status | Guardian Response | Healing Level |
|-------------|--------|-------------------|---------------|
| **100%** | OPTIMAL | Monitor only | None |
| **99%** | WARNING | Alert + investigation | L1-L2 auto-fix |
| **98%** | CAUTION | Active healing triggered | L2-L3 diagnosis |
| **95-97%** | CRITICAL | Auto-evolution cycle | L3-L4 coordinated healing |
| **< 95%** | EMERGENCY | Block commits + escalate | L4-L5 full intervention |

```elixir
# Quality Floor Guardian monitoring loop
defmodule PrismaticSafety.QualityFloorGuardian do
  use GenServer

  def handle_info(:check_quality, state) do
    score = QualityScorer.current_score()

    case score do
      100 -> {:noreply, %{state | status: :optimal}}
      99  -> {:noreply, trigger_investigation(state, score)}
      s when s >= 95 -> {:noreply, trigger_autoheal(state, score)}
      _   -> {:noreply, trigger_emergency(state, score)}
    end
  end
end
```

### OTP Supervision Integration

Self-healing deeply integrates with [OTP supervision trees](@/glossary/supervision-tree.md) for process-level fault tolerance:

| Supervision Strategy | Platform Application | Recovery Pattern |
|---------------------|---------------------|-----------------|
| **`:one_for_one`** | Independent agent workers | Restart failed agent only |
| **`:one_for_all`** | Coordinated agent teams | Restart entire team on failure |
| **`:rest_for_one`** | Pipeline stage workers | Restart failed stage and downstream |
| **[Dynamic Supervisor](@/glossary/dynamic-supervisor.md)** | On-demand investigation workers | Spawn/terminate as needed |

The platform's supervision tree spans all 99 [umbrella](@/glossary/umbrella-application.md) applications with domain-specific supervisors coordinating cross-app recovery:

```
PrismaticSupervisor (root)
  +-- StorageDomain.Supervisor
  |     +-- ETS.Supervisor
  |     +-- Ecto.Supervisor
  |     +-- Redis.Supervisor
  +-- IntelligenceDomain.Supervisor
  |     +-- OSINT.Supervisor
  |     +-- Analysis.Supervisor
  +-- SecurityDomain.Supervisor
  |     +-- Perimeter.Supervisor
  |     +-- ColorTeam.Supervisor
  +-- QualityDomain.Supervisor
        +-- QualityFloorGuardian
        +-- AutoHeal.Supervisor
        +-- AutoEvolve.Supervisor
```

### AutoHeal Cycle

The [AutoHeal](@/glossary/autoheal.md) cycle is the primary automated healing mechanism, executing a full diagnostic-and-repair loop:

```
Monitor --> Detect --> Diagnose --> Plan --> Execute --> Verify --> Report
   |           |          |          |         |          |          |
 Quality    Issue      Root       Fix      Apply     Tests       Quality
 Metrics   Found     Cause     Strategy   Patch     Pass         DNA
```

Each phase is instrumented with [telemetry](@/glossary/telemetry.md) events and produces structured output that feeds the [Quality DNA](@/glossary/quality-dna.md) for cross-session continuity:

| Phase | Output | Persistence |
|-------|--------|-------------|
| **Detect** | Issue description, affected files, severity | Session log |
| **Diagnose** | Root cause analysis, dependency chain | Quality DNA |
| **Plan** | Fix strategy, affected modules, test requirements | Quality DNA |
| **Execute** | Applied patches, modified files | Git commit |
| **Verify** | Test results, quality score delta | Quality DNA + report |

### SEADF Integration

The [SEADF](@/glossary/seadf.md) (Self-Evolving Autonomous Development Framework) provides the higher-order evolution capability that complements AutoHeal:

| SEADF Subsystem | Self-Healing Role | Interaction |
|-----------------|-------------------|-------------|
| **Scanner** | Discovers quality issues and improvement opportunities | Feeds AutoHeal detection |
| **Pipeline** | Orchestrates multi-stage healing workflows | Coordinates L3+ healing |
| **Quality Guardian** | Maintains quality floor enforcement | Triggers healing cycles |
| **Knowledge Sync** | Preserves healing patterns across sessions | [Quality DNA](@/glossary/quality-dna.md) persistence |
| **Cross-Domain Innovator** | Applies patterns from one domain to others | L5 architectural patterns |
| **Autonomous Reporter** | Generates healing reports and metrics | Compliance documentation |
| **Enhanced Healing** | 5-level healing execution engine | Core healing implementation |

### CASCADE Pattern Elimination

The CASCADE system automates fixing of known anti-patterns with pre-verified transformations:

| CASCADE Pattern | Detection | Fix | Verification |
|-----------------|-----------|-----|-------------|
| **Type Mismatch** | [Dialyzer](@/glossary/dialyzer.md) warning analysis | Type annotation correction | Dialyzer re-check |
| **Dead Code** | Unreachable code detection | Safe removal with dependency check | Compilation + tests |
| **Empty Check** | `length(list) > 0` pattern | Replace with `list != []` | Semantic equivalence test |
| **Timer Replacement** | `Process.sleep` detection | Replace with `:timer`-based patterns | Timing behavior test |
| **Nuclear Cache** | Stale build artifact detection | `rm -rf _build/dev/lib/*/ebin` | Full recompilation |

### Pre-Commit Quality Protection

The `.githooks/pre-commit` hook implements predictive quality protection, running checks before code enters the repository:

```bash
# Pre-commit quality protection phases
Phase 1: Syntax validation
Phase 2: Compilation (--warnings-as-errors)
Phase 3: Credo strict analysis
Phase 4: Dialyzer type checking
Phase 5: Affected test execution
Phase 6: Quality score verification
Phase 7: CASCADE pattern scan
Phase 8: Template validation
Phase 9: Security scan
Phase 10: Design consistency
```

## Quality DNA Cross-Session Continuity

[Quality DNA](@/glossary/quality-dna.md) enables self-healing to persist knowledge across sessions, preventing the same issues from recurring:

| DNA Component | Content | Purpose |
|---------------|---------|---------|
| **Current State** | Quality scores per domain, known patterns | Baseline for detection |
| **Fix History** | Applied fixes with outcomes | Pattern library for future healing |
| **Risk Patterns** | Known anti-patterns with detection rules | Proactive prevention |
| **Evolution Log** | Architectural improvements applied | L5 decision history |

## Metrics and Performance

| Metric | Current Value | Target |
|--------|--------------|--------|
| **Quality Score** | 100/100 | Maintain 100/100 |
| **QDP (Quality Debt Points)** | 0 | Maintain 0 |
| **Mean Time to Detect** | < 10s | < 5s |
| **Mean Time to Heal (L1)** | < 1s | < 500ms |
| **Mean Time to Heal (L2)** | < 5 min | < 2 min |
| **CASCADE Patterns Fixed** | 905 | Ongoing |
| **False Positive Rate** | < 1% | < 0.5% |

## Integration

- Works with [Quality Gates](@/capabilities/quality-gates.md) for multi-stage validation
- Enforces [NO MERCY](@/capabilities/no-mercy.md) doctrine through zero-tolerance quality floor
- Reports through [NABLA Axioms](@/capabilities/nabla-axioms.md) epistemic framework for evidence-based healing
- Monitored by [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) for healing operation tracking
- Tracked by [Telemetry Integration](@/capabilities/telemetry-integration.md) for healing performance metrics
- Supports [AIAD Compliance](@/capabilities/aiad-compliance.md) through automated compliance recovery
- [Color Teams](@/capabilities/color-teams.md) [Blue Team](@/glossary/blue-team.md) monitors for drift that triggers healing
- Validated through [Trinity Gate](@/capabilities/trinity-gate.md) for healing correctness verification
