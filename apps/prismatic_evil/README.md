# Prismatic Evil

> **Dark Epistemic Research Framework** — Experimental/Educational Study of Epistemic System Failure Modes

[![AIAD Standard](https://img.shields.io/badge/AIAD-v2.0.0-purple)](../..)
[![Elixir](https://img.shields.io/badge/Elixir-1.17+-blueviolet)](./)
[![Research](https://img.shields.io/badge/Type-Research%2FEducational-orange)](./)
[![Integration](https://img.shields.io/badge/Integration-Mycelial-green)](./)

---

## Overview

**Prismatic Evil** is a comprehensive research framework for studying the dark side of epistemic systems, cognitive warfare patterns, manipulation techniques, and deception protocols. Designed for psychological research and AI safety analysis.

### Research Domains

| Domain | Description | Primary Module |
|--------|-------------|----------------|
| [Dark Epistemic](lib/prismatic_evil/dark_epistemic/) | Knowledge corruption, truth distortion, epistemic closure | `PrismaticEvil.DarkEpistemic` |
| [Cognitive Warfare](lib/prismatic_evil/cognitive_warfare/) | Cognitive bias exploitation, attention hijacking, decision paralysis | `PrismaticEvil.CognitiveWarfare` |
| [Manipulation](lib/prismatic_evil/manipulation/) | Social proof, authority exploitation, influence techniques | `PrismaticEvil.Manipulation` |
| [Deception](lib/prismatic_evil/deception/) | Gaslighting, strategic ambiguity, paltering | `PrismaticEvil.Deception` |
| [Exploitation](lib/prismatic_evil/exploitation/) | Trust abuse, vulnerability targeting, power exploitation | `PrismaticEvil.Exploitation` |
| [Countermeasures](lib/prismatic_evil/countermeasures/) | Detection systems, defense mechanisms, resistance training | `PrismaticEvil.Countermeasures` |

---

## Mycelial Integration

This module is deeply integrated with the Prismatic ecosystem through mycelial connections:

### Core Dependencies

| Dependency | Integration Purpose | Connection Type |
|------------|---------------------|-----------------|
| [`prismatic_bifurcation`](../prismatic_bifurcation/) | Decision tree corruption analysis | **Primary** |
| [`prismatic_logic`](../prismatic_logic/) | Formal logical analysis, fallacy detection | **Primary** |
| [`prismatic_epistemic`](../prismatic_epistemic/) | Knowledge structure analysis | **Primary** |
| [`prismatic_deduction`](../prismatic_deduction/) | Reasoning pattern detection | **Primary** |
| [`prismatic_manipulation`](../prismatic_manipulation/) | Influence technique taxonomy | **Primary** |
| [`prismatic_blackboard`](../prismatic_blackboard/) | Shared state for multi-agent analysis | **Secondary** |
| [`prismatic_traits`](../prismatic_traits/) | Behavioral trait modeling | **Secondary** |
| [`prismatic_algorithms`](../prismatic_algorithms/) | Pattern detection algorithms | **Secondary** |
| [`prismatic_audit`](../prismatic_audit/) | Research audit trails | **Secondary** |
| [`prismatic_agents`](../prismatic_agents/) | Agent-based simulation | **Tertiary** |
| [`prismatic_storage_core`](../prismatic_storage_core/) | Research data persistence | **Tertiary** |

### Integration Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     PRISMATIC EVIL                               │
│                 Dark Epistemic Research                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │    Dark      │  │  Cognitive   │  │ Manipulation │          │
│  │  Epistemic   │  │   Warfare    │  │   Analysis   │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                    │
│         ▼                 ▼                 ▼                    │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │              MYCELIAL INTEGRATION LAYER                  │    │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐        │    │
│  │  │ Bifurcation │ │   Logic     │ │  Epistemic  │        │    │
│  │  │  (Decision) │ │  (Formal)   │ │ (Knowledge) │        │    │
│  │  └─────────────┘ └─────────────┘ └─────────────┘        │    │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐        │    │
│  │  │  Deduction  │ │Manipulation │ │ Blackboard  │        │    │
│  │  │ (Reasoning) │ │ (Influence) │ │  (Shared)   │        │    │
│  │  └─────────────┘ └─────────────┘ └─────────────┘        │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Quick Start

```elixir
# Analyze content for dark epistemic patterns
{:ok, analysis} = PrismaticEvil.analyze(content, depth: :deep)

# Detect cognitive warfare techniques
{:ok, attacks} = PrismaticEvil.CognitiveWarfare.detect(message_stream)

# Simulate epistemic attack for research
{:ok, simulation} = PrismaticEvil.simulate_attack(:epistemic_capture, target_profile)

# Generate countermeasure recommendations
{:ok, defenses} = PrismaticEvil.generate_defense(detected_patterns)

# Assess epistemic health of knowledge system
{:ok, health} = PrismaticEvil.epistemic_health(knowledge_base)
```

---

## Directory Structure

| Directory | Description | Documentation |
|-----------|-------------|---------------|
| [`lib/prismatic_evil/`](lib/prismatic_evil/) | Core source code | [README](lib/prismatic_evil/README.md) |
| [`lib/prismatic_evil/dark_epistemic/`](lib/prismatic_evil/dark_epistemic/) | Dark epistemic analysis | [README](lib/prismatic_evil/dark_epistemic/README.md) |
| [`lib/prismatic_evil/cognitive_warfare/`](lib/prismatic_evil/cognitive_warfare/) | Cognitive warfare detection | [README](lib/prismatic_evil/cognitive_warfare/README.md) |
| [`lib/prismatic_evil/manipulation/`](lib/prismatic_evil/manipulation/) | Manipulation analysis | [README](lib/prismatic_evil/manipulation/README.md) |
| [`lib/prismatic_evil/deception/`](lib/prismatic_evil/deception/) | Deception pattern detection | [README](lib/prismatic_evil/deception/README.md) |
| [`lib/prismatic_evil/exploitation/`](lib/prismatic_evil/exploitation/) | Exploitation analysis | [README](lib/prismatic_evil/exploitation/README.md) |
| [`lib/prismatic_evil/countermeasures/`](lib/prismatic_evil/countermeasures/) | Defense mechanisms | [README](lib/prismatic_evil/countermeasures/README.md) |
| [`test/`](test/) | Test suite | [README](test/README.md) |
| [`docs/`](docs/) | Extended documentation | [README](docs/README.md) |

---

## Documentation

| Document | Description |
|----------|-------------|
| [CLAUDE.md](CLAUDE.md) | Development guide for Claude Code |
| [CHANGELOG.md](CHANGELOG.md) | Version history |
| [docs/ethical_framework.md](docs/ethical_framework.md) | Ethical guidelines and boundaries |
| [docs/dark_epistemic_framework.md](docs/dark_epistemic_framework.md) | Dark epistemic theory |
| [docs/cognitive_warfare_taxonomy.md](docs/cognitive_warfare_taxonomy.md) | Cognitive attack taxonomy |
| [docs/manipulation_patterns.md](docs/manipulation_patterns.md) | Manipulation technique catalog |

---

## Testing

```bash
# Run all tests
mix test

# Run specific domain tests
mix test.dark           # Dark epistemic tests
mix test.integration    # Integration tests
mix test.property       # Property-based tests

# Run quality checks
mix quality
```

---

## Research Applications

- **Detection System Development**: Training data and patterns for misinformation detection
- **AI Safety Research**: Understanding adversarial epistemic patterns
- **Psychological Research**: Manipulation resistance training
- **Defense Preparation**: Information warfare defense development
- **Educational Materials**: Teaching critical thinking and media literacy

---

## Ethical Framework

This is a **research tool** designed exclusively for:

1. Understanding adversarial epistemic patterns
2. Developing detection and defense systems
3. Training AI safety researchers
4. Psychological research on manipulation resistance

All research must comply with ethical guidelines documented in [docs/ethical_framework.md](docs/ethical_framework.md).

---

## References

### Internal References

| Reference | Link |
|-----------|------|
| Prismatic Platform | [../../README.md](../../README.md) |
| AIAD Ecosystem | [../../.aiad/](../../.aiad/) |
| Umbrella Apps | [../README.md](../README.md) |
| Bifurcation Module | [../prismatic_bifurcation/](../prismatic_bifurcation/) |
| Logic Module | [../prismatic_logic/](../prismatic_logic/) |
| Epistemic Module | [../prismatic_epistemic/](../prismatic_epistemic/) |

### External References

| Reference | Description |
|-----------|-------------|
| Kahneman & Tversky | Cognitive bias research foundation |
| Cialdini (2006) | Influence principles |
| Fricker (2007) | Epistemic injustice |
| McIntyre (2018) | Post-truth dynamics |
| Pomerantsev (2019) | Information warfare |

---

<div align="center">

**[⬆ Back to Top](#prismatic-evil)** · **[📖 Documentation](docs/)** · **[🧪 Tests](test/)** · **[🔗 Platform](../../)**

</div>

---

> **Prismatic Evil** — Part of the [Prismatic Platform](../../) · AIAD Standard Library v2.0.0
