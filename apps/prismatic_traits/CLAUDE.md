# CLAUDE.md - Prismatic Traits

**Version**: 1.0.0
**Last Updated**: 2026-01-29
**App Statistics**: 949 traits | 43 categories | Psychological Traits Library

---

## Application Overview

`prismatic_traits` is a **Comprehensive Psychological Traits Library** for LLM personality modeling. It provides 949 trait modules across 43 categories for creating rich, psychologically-grounded personality models for LLM agents.

### Purpose

This library enables the creation of nuanced, consistent personality profiles for AI agents by providing a structured taxonomy of psychological traits that can be composed, weighted, and expressed through agent behavior.

---

## Architecture

### Category Overview (43 categories)

#### Core Trait Types
- **Cognitive** - Thinking patterns, problem-solving, analytical abilities
- **Emotional** - Emotional responses, states, and regulation
- **Behavioral** - Action patterns, habits, and behavioral tendencies
- **Motivational** - Drives, goals, and motivation patterns
- **Personality** - Big Five and extended personality dimensions

#### Specialized Types
- **Adaptive** - Flexibility and change response patterns
- **Interpersonal** - Social interaction and relationship styles
- **Ethical** - Moral reasoning and value patterns
- **Social** - Group behavior and social dynamics
- **Spiritual** - Transcendent and meaning-seeking traits
- **Resilience** - Stress coping and recovery patterns
- **Creative** - Innovation and creative thinking
- **Leadership** - Leadership styles and influence patterns

### Full Category List

```
adaptive, affective, artistic, behavioral, biological, civic,
cognitive, communication, communicative, conative, creative,
cultural, decision, economic, emotional, entrepreneurial,
environmental, ethical, health, intellectual, interpersonal,
leadership, learning, linguistic, memory, meta, moral,
motivational, perceptual, personal, personality, philosophical,
principled, professional, reflective, relational, resilience,
sensory, social, spiritual, technological, temporal
```

---

## Public API

### Querying Traits

```elixir
# List all categories
categories = PrismaticTraits.categories()
# => [:adaptive, :affective, :artistic, :behavioral, ...]

# Get library statistics
stats = PrismaticTraits.stats()
# => %{total_categories: 43, total_traits: 949, version: "0.1.0"}

# List traits in a category
traits = PrismaticTraits.list_category(:cognitive)
# => [AnalyticalTrait, LogicalReasoning, ...]

# Get specific trait module
{:ok, module} = PrismaticTraits.get(:cognitive, :analytical)

# Check if trait exists
PrismaticTraits.exists?(:cognitive, :analytical)
# => true

# Search for traits
results = PrismaticTraits.search("analytical")
results = PrismaticTraits.search("focus", category: :cognitive)
```

### Working with Traits

```elixir
# Create new trait state
state = PrismaticTraits.new_state(PrismaticTraits.Analytical)

# Check if module is a valid trait
PrismaticTraits.trait_module?(SomeModule)
# => true/false

# Get all loaded trait modules
modules = PrismaticTraits.all_modules()

# Group traits by type
by_type = PrismaticTraits.group_by_type()
```

### Using the Manager

```elixir
alias PrismaticTraits.Manager

# Create empty trait collection
traits = Manager.new([])

# Create with initial traits
traits = Manager.new([
  {AnalyticalTrait, state1},
  {CreativeTrait, state2}
])

# Add traits
traits = Manager.add(traits, EmotionalTrait, state)

# Get trait state
{:ok, state} = Manager.get(traits, AnalyticalTrait)

# Update trait
traits = Manager.update(traits, AnalyticalTrait, new_state)

# Remove trait
traits = Manager.remove(traits, SomeTrait)

# Check presence
Manager.has?(traits, AnalyticalTrait)
# => true
```

---

## Module Structure

```
lib/
├── prismatic_traits.ex              # Main API module
└── prismatic_traits/
    ├── application.ex               # OTP Application
    ├── trait_behaviour.ex           # Core trait behaviour definition
    ├── manager.ex                   # Trait collection management
    ├── mental.ex                    # Mental state integration
    ├── registry.ex                  # Dynamic trait discovery
    │
    ├── adaptive/                    # Adaptive traits (100+)
    ├── affective/                   # Affective traits
    ├── behavioral/                  # Behavioral traits (25+)
    ├── cognitive/                   # Cognitive traits (50+)
    ├── emotional/                   # Emotional traits (27+)
    ├── interpersonal/               # Social interaction traits
    ├── motivational/                # Motivational traits (25+)
    ├── personality/                 # Big Five + extensions
    └── ... (43 categories total)
```

---

## Trait Behaviour

All trait modules implement the `PrismaticTraits.TraitBehaviour`:

```elixir
defmodule PrismaticTraits.TraitBehaviour do
  @callback new_state() :: map() | struct()
  @callback trait_name() :: atom()
  @callback trait_type() :: atom()
  @callback category() :: atom()
  @callback description() :: String.t()
  @callback base_strength() :: float()
  @callback express(state :: map(), context :: map()) :: map()
end
```

### Creating Custom Traits

```elixir
defmodule MyTrait do
  @behaviour PrismaticTraits.TraitBehaviour

  @impl true
  def new_state, do: %{intensity: 0.5, active: true}

  @impl true
  def trait_name, do: :my_trait

  @impl true
  def trait_type, do: :custom

  @impl true
  def category, do: :behavioral

  @impl true
  def description, do: "A custom behavioral trait"

  @impl true
  def base_strength, do: 0.5

  @impl true
  def express(state, context) do
    %{behavior: state.intensity * context[:modifier]}
  end
end
```

---

## Protocols

### Expressible Protocol

```elixir
defprotocol PrismaticTraits.Expressible do
  @spec express(t, map()) :: map()
  def express(trait, context)
end
```

### Composable Protocol

```elixir
defprotocol PrismaticTraits.Composable do
  @spec compose(t, t) :: t
  def compose(trait1, trait2)
end
```

### Weighted Protocol

```elixir
defprotocol PrismaticTraits.Weighted do
  @spec weight(t) :: float()
  def weight(trait)

  @spec set_weight(t, float()) :: t
  def set_weight(trait, weight)
end
```

---

## Integration with Other Applications

### PrismaticModalities Integration

```elixir
alias PrismaticTraits.Manager, as: TraitManager
alias PrismaticModalities.Manager, as: ModalityManager

# Create trait profile
traits = TraitManager.new([{AnalyticalTrait, state}])

# Translate to behavioral modalities
modalities = ModalityManager.from_traits(traits, context)
```

### PrismaticAgents Integration

```elixir
# Agent with personality traits
agent_config = %{
  id: "analyst_agent",
  traits: PrismaticTraits.Manager.new([
    {CognitiveTraits.Analytical, %{intensity: 0.9}},
    {EmotionalTraits.Calm, %{intensity: 0.7}},
    {BehavioralTraits.Methodical, %{intensity: 0.8}}
  ])
}
```

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_traits/test

# Run with coverage
mix test apps/prismatic_traits/test --cover

# Run specific category tests
mix test apps/prismatic_traits/test/cognitive_test.exs
```

---

## Dependencies

### External Dependencies

- None - Pure Elixir implementation

---

## Source

Migrated from `garden/prismatic-legacy` repository.

---

## Related Documentation

- [PrismaticModalities](../prismatic_modalities/CLAUDE.md) - Behavioral expression framework
- [PrismaticAgents](../prismatic_agents/CLAUDE.md) - Agent integration
- [Root Documentation](../../CLAUDE.md) - Platform overview

---

*Documentation generated for Prismatic Platform Traits Library.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
