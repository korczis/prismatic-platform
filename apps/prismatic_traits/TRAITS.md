# Prismatic Traits System

A comprehensive personality and behavioral trait modeling system for AI agents and social simulations.

## Overview

Prismatic Traits provides a structured framework for modeling complex personality characteristics, behavioral patterns, and cognitive traits. The system supports 43 trait categories with over 950 individual trait modules.

## Architecture

### TraitBehaviour

All traits implement the `PrismaticTraits.TraitBehaviour` which defines:

- `handle_event/2` - Process events that affect trait state
- `prompt_instructions/1` - Generate AI prompt instructions based on trait state
- `validate_state/1` - Validate trait state consistency

### Trait Categories

| Category | Description | Example Traits |
|----------|-------------|----------------|
| **Cognitive** | Mental processing and thinking patterns | Analytical thinking, Problem solving |
| **Emotional** | Affective responses and feelings | Anxiety proneness, Emotional stability |
| **Behavioral** | Action patterns and habits | Stubbornness, Risk-taking |
| **Social** | Interpersonal interaction styles | Extroversion, Reserved nature |
| **Communication** | Expression and language patterns | Assertiveness, Listening |
| **Motivational** | Drive and goal-oriented behaviors | Achievement orientation |
| **Creative** | Innovation and artistic expression | Imagination, Originality |
| **Adaptive** | Flexibility and change response | Adaptability, Resilience |

## Usage

### Creating a Trait Instance

```elixir
alias PrismaticTraits.Emotional.AnxietyProneness

# Initialize with default values
state = %AnxietyProneness{}

# Or with custom initial values
state = %AnxietyProneness{
  vigilance: 0.7,
  worry: 0.5,
  emotional_response: 0.6
}
```

### Handling Events

```elixir
alias PrismaticTraits.Behavioral.Stubbornness

initial_state = %Stubbornness{
  decision_consistency: 0.85,
  resistance_to_persuasion: 0.8
}

# Process an event
updated_state = Stubbornness.handle_event(
  initial_state,
  %{type: :positive_feedback}
)
```

### Managing Multiple Traits

```elixir
alias PrismaticTraits.Manager

# Create a trait collection
traits = Manager.new([
  {PrismaticTraits.Cognitive.AnalyticalThinking, %{}},
  {PrismaticTraits.Emotional.Empathy, %{level: 0.8}}
])

# Add a trait
traits = Manager.add_trait(
  traits,
  PrismaticTraits.Social.Extroversion,
  %{energy: 0.7}
)

# Remove a trait
traits = Manager.remove_trait(traits, PrismaticTraits.Social.Extroversion)
```

## Trait State Values

All trait state values are normalized floats between 0.0 and 1.0:

- **0.0** - Minimum/absent
- **0.5** - Moderate/balanced
- **1.0** - Maximum/dominant

## Event Types

Common event types that traits respond to:

| Event Type | Description |
|------------|-------------|
| `:positive_feedback` | Encouraging or affirming interaction |
| `:negative_feedback` | Critical or discouraging interaction |
| `:stress_increase` | Environmental or situational pressure |
| `:stress_decrease` | Relief or relaxation |
| `:social_interaction` | Engagement with others |
| `:isolation` | Reduced social contact |
| `:challenge` | Difficult situation or problem |
| `:success` | Achievement or positive outcome |
| `:failure` | Setback or negative outcome |

## Integration

### With AI Prompt Systems

```elixir
# Generate trait-aware prompt instructions
instructions = AnxietyProneness.prompt_instructions(state)
# Returns trait-specific guidance for AI behavior
```

### With Social Simulations

Traits can be combined to create realistic agent personalities that evolve based on simulated experiences and interactions.

## License

Part of the Prismatic Platform. See main repository for license information.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
