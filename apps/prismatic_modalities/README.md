# Prismatic Modalities
## Abstract

[PROMPT: Describe this application.]



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Behavioral expression modality framework translating psychological trait scores into observable agent behaviors across 150+ behavioral dimensions.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Traits](../prismatic_traits/README.md)** - Psychological traits library

---

## Overview

PrismaticModalities provides a comprehensive system for mapping psychological traits to observable behaviors. This enables AI agents to express consistent, personality-driven behaviors based on underlying trait profiles.

## Modality Categories (10 Categories, 150 Modalities)

| Category | Count | Description |
|----------|-------|-------------|
| **Verbal Communication** | 20 | Language & speech expression patterns |
| **Nonverbal Communication** | 16 | Body language & physical expression |
| **Cognitive Expression** | 16 | Thinking & problem-solving style |
| **Emotional Expression** | 14 | Feeling manifestation & regulation |
| **Social Interaction** | 16 | Relationship & group behavior |
| **Task Achievement** | 16 | Work style & goal pursuit |
| **Learning Knowledge** | 16 | Information acquisition & sharing |
| **Stress Coping** | 14 | Pressure response & recovery |
| **Adaptation Change** | 12 | Flexibility & evolution |
| **Creative Expressive** | 10 | Artistic & original expression |

## Installation

Add to your umbrella dependencies:

```elixir
def deps do
  [
    {:prismatic_modalities, in_umbrella: true}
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

## Usage

### Basic Usage

```elixir
# Get available categories
categories = PrismaticModalities.categories()

# List modalities in a category
modalities = PrismaticModalities.list_category(:verbal_communication)

# Get specific modality
{:ok, module} = PrismaticModalities.get(:verbal_communication, :vocabulary_complexity)

# Get library stats
stats = PrismaticModalities.stats()
# => %{total_modalities: 150, total_categories: 10, ...}
```elixir

### Trait-to-Modality Translation

```elixir
alias PrismaticModalities.Manager

# Create trait profile
trait_profile = %{
  analytical_rigor: 0.85,
  verbal_fluency: 0.75,
  creativity: 0.7,
  empathy: 0.8
}

# Generate modality collection from traits
modalities = Manager.from_traits(trait_profile)

# Get behavioral profile by category
profile = Manager.behavioral_profile(modalities)
# => %{verbal_communication: 0.78, cognitive_expression: 0.82, ...}

# Generate behavioral prompt for LLM
prompt = Manager.to_behavioral_prompt(modalities,
  name: "AnalyticalAdvisor",
  format: :detailed
)
```elixir

### Integration with PrismaticTraits

```elixir
alias PrismaticTraits.Manager, as: TraitManager
alias PrismaticModalities.TraitBridge

# Create trait collection
traits = TraitManager.new([
  {PrismaticTraits.Cognitive.Analytical, %{...}},
  {PrismaticTraits.Emotional.Calm, %{...}}
])

# Translate to modalities
modalities = TraitBridge.translate_to_modalities(traits, %{type: :professional})

# Get dominant behavioral modalities
dominant = TraitBridge.dominant_modalities(traits, %{}, 5)

# Generate combined behavioral description
description = TraitBridge.behavioral_description(traits, %{},
  name: "TechAdvisor",
  format: :detailed
)
```text

### Expressing Behaviors

```elixir
alias PrismaticModalities.Manager

# Create modality collection
modalities = Manager.from_traits(trait_profile)

# Express behaviors for a situation
situation = %{type: :stressful, context: :deadline}
expressions = Manager.express(modalities, situation)

# Each expression contains:
# %{
#   modality: "Decision Speed",
#   category: :cognitive_expression,
#   level: 0.72,
#   context: %{type: :stressful, context: :deadline},
#   timestamp: ~U[2026-01-01 12:00:00Z]
# }
```text

## Modality Behaviour

Each modality implements `PrismaticModalities.ModalityBehaviour`:

```elixir
defmodule PrismaticModalities.VerbalCommunication.VocabularyComplexity do
  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Vocabulary Complexity"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Word sophistication and technical language use"
  end

  @impl true
  def driving_traits do
    [:analytical_rigor, :verbal_fluency, :education_level]
  end

  @impl true
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
```text

## Architecture

```text
PrismaticModalities
├── Main module (category listing, stats)
├── ModalityBehaviour (behaviour definition)
├── Registry (ETS-based discovery)
├── Manager (collection management)
├── TraitBridge (PrismaticTraits integration)
└── 10 Category Modules
    ├── VerbalCommunication (20 modalities)
    ├── NonverbalCommunication (16 modalities)
    ├── CognitiveExpression (16 modalities)
    ├── EmotionalExpression (14 modalities)
    ├── SocialInteraction (16 modalities)
    ├── TaskAchievement (16 modalities)
    ├── LearningKnowledge (16 modalities)
    ├── StressCoping (14 modalities)
    ├── AdaptationChange (12 modalities)
    └── CreativeExpressive (10 modalities)
```

## Source

Based on IDEA-0013: Modalities System Architecture specification from Sig project.

## AIAD Integration

### Related Agents
- **[behavior-modeling-specialist](.aiad/agents/)** - Behavioral modeling expertise
- **[agent-expression-coordinator](.aiad/agents/)** - Agent expression management

### Related Commands
- **/agents** - Agent discovery and management

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Traits](../prismatic_traits/README.md)** - Psychological traits
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

## License

Prismatic Platform proprietary license.

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
