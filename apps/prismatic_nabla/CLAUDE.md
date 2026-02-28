# CLAUDE.md - Prismatic NABLA

## Overview

`prismatic_nabla` implements the NABLA-Infinity cognitive architecture - a 14-level hierarchical belief processing system for advanced epistemic reasoning, paradox handling, and cognitive state management.

## Purpose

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
| 2 | Uncertainty Quantification | Confidence and probability handling |
| 3 | Counterfactual Reasoning | Alternative scenario analysis |
| 4 | Contradiction Detection | Identify logical conflicts |
| 5 | Belief Revision | Update beliefs consistently |
| 6 | Meta-Cognition | Beliefs about beliefs |
| 7 | Paradox Mapping | Handle contradictions without resolution |
| 8 | Value Alignment | Ethical and value-based reasoning |
| 9 | Identity Integration | Self-model coherence |
| 10 | Belief Decomposition | Crisis handling and reconstruction |
| 11-13 | Reserved | Future expansion |
| ∞ | Recursive Convergence | Infinite self-reference handling |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticNabla` | Main API |
| `PrismaticNabla.LevelCoordinator` | Orchestrates level execution |
| `PrismaticNabla.Blackboard` | Shared state between levels |
| `PrismaticNabla.SafetyGuards` | Prevents runaway processing |
| `PrismaticNabla.Types.Belief` | Belief data structure |
| `PrismaticNabla.Levels.*` | Individual level implementations |

## Usage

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
```

## Architecture

```
Input → Level 0 (Perception) → Level 1 (Belief Formation) → ... → Level ∞ (Convergence)
            ↓                         ↓                              ↓
        Blackboard ←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←
```

## Dependencies

- `prismatic_core` - Core types and utilities
- `prismatic_agents` - Agent integration
- `jason` - JSON encoding

## Testing

```bash
cd apps/prismatic_nabla
mix test
```

## Configuration

```elixir
config :prismatic_nabla,
  max_levels: 14,
  default_timeout: 30_000,
  safety_guards: true,
  max_beliefs_per_level: 1000
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
