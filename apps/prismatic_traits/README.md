# Prismatic Traits
## Abstract

[PROMPT: Describe this application.]



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Comprehensive psychological traits and modalities library for LLM personality modeling.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Modalities](../prismatic_modalities/README.md)** - Behavioral expression framework

---

## Overview

PrismaticTraits provides **947 trait modules** across **42 categories** for creating rich, psychologically-grounded personality models for LLM agents.

## Installation

Add `prismatic_traits` to your dependencies:

```elixir
def deps do
  [
    {:prismatic_traits, in_umbrella: true}
  ]
end
```elixir


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Quick Start

```elixir
alias PrismaticTraits.{Manager, Cognitive, Emotional}

# Create a trait collection
traits = Manager.new([
  {Cognitive.Analytical, Cognitive.Analytical.new_state()},
  {Emotional.Calm, Emotional.Calm.new_state()}
])

# Process events that modify trait states
updated = Manager.process_event(traits, %{type: :complex_problem})

# Generate system message for LLM
system_msg = Manager.to_system_message(traits, %{topic: :technical}, name: "Assistant")
```elixir

## Trait Categories

### Core Types
| Category | Count | Description |
|----------|-------|-------------|
| **Cognitive** | 402 | Thinking patterns, problem-solving, analytical abilities |
| **Behavioral** | 154 | Action patterns, habits, behavioral tendencies |
| **Emotional** | 138 | Emotional responses, states, regulation |
| **Social** | 95 | Group behavior and social dynamics |
| **Personality** | 40 | Big Five and extended dimensions |
| **Communicative** | 31 | Communication styles |
| **Affective** | 21 | Affective states |
| **Motivational** | 18 | Drives and goals |
| **Interpersonal** | 14 | Social interaction styles |
| **Moral** | 8 | Moral reasoning patterns |
| **Personal** | 7 | Personal characteristics |
| **Ethical** | 4 | Ethical reasoning |

## Creating Custom Traits

```elixir
defmodule MyApp.Traits.Enthusiastic do
  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :enthusiastic,
    base_strength: 75,
    description: "High energy and excitement",
    compatible_traits: [PrismaticTraits.Emotional.Happy],
    opposing_traits: [PrismaticTraits.Emotional.Sad],
    influence_aspects: [:energy, :engagement],
    context_modifiers: %{
      topic: %{exciting: 1.5, boring: 0.5}
    },
    state: [
      energy_level: 0.8,
      excitement: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :good_news}) do
    %__MODULE__{
      state
      | energy_level: min(1.0, state.energy_level + 0.2),
        excitement: min(1.0, state.excitement + 0.3)
    }
  end

  def handle_event(state, _), do: state
end
```text

## Manager API

### Creating Collections

```elixir
# From list of tuples
traits = Manager.new([
  {Cognitive.Analytical, Cognitive.Analytical.new_state()},
  {Emotional.Calm, %{serenity: 0.9}}
])

# Add traits
traits = Manager.add_trait(traits, Behavioral.Assertive)

# Remove traits
traits = Manager.remove_trait(traits, Emotional.Calm)

# Update trait state
traits = Manager.update_trait(traits, Cognitive.Analytical, %{focus: 0.95})
```text

### Event Processing

```elixir
# Process single event
updated = Manager.process_event(traits, %{type: :success})

# Chain events
final = traits
  |> Manager.process_event(%{type: :challenge})
  |> Manager.process_event(%{type: :breakthrough})
```text

### Weight Calculation

```elixir
# Get weights for current context
weights = Manager.calculate_weights(traits, %{topic: :technical})

# Get dominant trait
{module, weight} = Manager.dominant_trait(traits, %{})

# Filter by type
cognitive_traits = Manager.filter_by_type(traits, :cognitive)
```text

### System Message Generation

```elixir
# Default format
msg = Manager.to_system_message(traits, %{}, name: "Bot")

# Different formats
msg = Manager.to_system_message(traits, %{}, name: "Bot", format: :minimal)
msg = Manager.to_system_message(traits, %{}, name: "Bot", format: :detailed)
msg = Manager.to_system_message(traits, %{}, name: "Bot", format: :instructional)

# Include weights
msg = Manager.to_system_message(traits, %{}, name: "Bot", include_weights: true)
```

## Source

Migrated from `garden/prismatic-legacy/lib/prismatic/traits/` - comprehensive psychological modeling library developed for AI personality simulation.

## AIAD Integration

### Related Agents
- **[personality-modeling-specialist](.aiad/agents/)** - Trait modeling expertise
- **[agent-behavior-coordinator](.aiad/agents/)** - Agent behavior management

### Related Commands
- **/agents** - Agent discovery and management

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Modalities](../prismatic_modalities/README.md)** - Behavioral expression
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
