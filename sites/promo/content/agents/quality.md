+++
title = "Quality Assurance Agents"
weight = 4
[extra]
icon = "check-circle"
color = "emerald"
agent_count = 45
commands = ["/quality-gates", "/evolve", "/quality-enforce", "/cascade"]
description = "Autonomous quality monitoring and self-healing"
+++

## Overview

Quality Assurance agents maintain the platform's 100/100 quality score through continuous monitoring, automated fixing, and self-evolution. The [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) ensures no regression ever reaches production.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **quality-floor-guardian** | L4 | Quality Guardian | Autonomous quality monitoring |
| **cascade-eliminator** | L3 | Pattern Fixer | Systematic anti-pattern removal |
| **evolution-engine** | L3 | Self-Evolution | Autonomous codebase improvement |
| **test-architect** | L3 | Test Design | Comprehensive test generation |
| **debt-hunter** | L2 | Tech Debt | [Quality debt](@/glossary/quality-debt.md) elimination |

## Key Capabilities

### Quality Domains (13/13 Perfect)

| Domain | Description | Status |
|--------|-------------|--------|
| **Compilation** | Zero warnings (--force) | 0 violations |
| **[Dialyzer](@/glossary/dialyzer.md)** | Static type analysis | 0 violations |
| **[Credo](@/glossary/credo.md)** | Code style & patterns | 0 violations |
| **DateTime Precision** | Microsecond timestamps | 0 violations |
| **Guard Functions** | [Pattern matching](@/glossary/pattern-matching.md) hygiene | 0 violations |
| **@impl Coverage** | Callback documentation | 709 callbacks |
| **Memory Safety** | Bounded data structures | 0 violations |
| **Performance** | O(1) pattern compliance | 0 violations |
| **Regression Prevention** | Mandatory [regression tests](@/capabilities/regression-tests.md) | 0 violations |
| **Timing Patterns** | Process.sleep elimination | 0 violations |
| **TODO Management** | TODO/FIXME removal | 0 violations |
| **[Typespec](@/glossary/typespec.md) Coverage** | @spec documentation | 0 violations |
| **Unsafe Map Access** | Map.fetch/Map.get safety | 0 violations |

### CASCADE Pattern Elimination

```
CASCADE Fix Types:
├── Type Mismatch     → Dialyzer-driven type corrections
├── Dead Code         → Unused function removal
├── Empty Check       → length() > 0 → != [] optimization
├── Timer Replacement → Process.sleep → receive after
└── Nuclear Cache     → _build/ebin corruption recovery
```

### Quality Floor Guardian Enforcement

| Level | Score | Action |
|-------|-------|--------|
| OPTIMAL | 100-99% | Monitor only |
| WARNING | 98-99% | Alert + investigation |
| CRITICAL | 95-98% | Auto-evolution trigger |
| EMERGENCY | <95% | Block commits + escalate |

### Self-Healing Pipeline

```
Detection → Analysis → Generation → Verification → Application
    ↓          ↓           ↓             ↓            ↓
 Credo     Root Cause   Fix Code    Test Suite   Hot Swap
 Dialyzer  Pattern ID   New Tests   Trinity Gate Commit
 Compile                            0.95+ Conf
```

## Integration Points

- **Git Hooks**: Pre-commit quality enforcement
- **CI/CD**: Pipeline [quality gates](@/glossary/quality-gates.md)
- **[AIAD](@/glossary/aiad.md)**: Agent-level quality requirements
- **[Trinity Gate](@/glossary/trinity-gate.md)**: 3-layer verification

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/quality-gates` | Run all quality checks | L2+ |
| `/evolve` | Trigger self-evolution cycle | L3 |
| `/cascade` | Execute [CASCADE pattern](@/glossary/cascade-pattern.md) fix | L3 |
| `/quality-enforce` | Systematic enforcement | L3 |
| `/tech-debt` | Analyze technical debt | L2+ |
