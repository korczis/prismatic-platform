# CLAUDE.md - Prismatic Modalities

**Version**: 1.0.0
**Last Updated**: 2026-01-29
**App Statistics**: 150+ modalities | 10 categories | Behavioral Expression Framework

---

## Application Overview

`prismatic_modalities` is a **Behavioral Expression Framework** that translates psychological trait scores from `PrismaticTraits` into observable agent behaviors across 150+ behavioral dimensions.

### Purpose

This application bridges the gap between abstract personality traits and concrete behavioral expressions, enabling LLM agents to exhibit consistent, psychologically-grounded behaviors based on their trait profiles.

---

## Architecture

### Modality Categories (10 categories, 150+ modalities)

| Category | Modalities | Description |
|----------|------------|-------------|
| Verbal Communication | 20 | Language and speech expression patterns |
| Nonverbal Communication | 16 | Body language and non-verbal expression |
| Cognitive Expression | 16 | Thinking and problem-solving style |
| Emotional Expression | 14 | Feeling manifestation and regulation |
| Social Interaction | 16 | Relationship and group behavior |
| Task Achievement | 16 | Work style and goal pursuit |
| Learning Knowledge | 16 | Information acquisition and sharing |
| Stress Coping | 14 | Pressure response and recovery |
| Adaptation Change | 12 | Flexibility and evolution patterns |
| Creative Expressive | 10 | Artistic and original expression |

### Core Concepts

- **Modality**: Observable behavioral dimension driven by underlying traits
- **Expression Level**: 0.0-1.0 intensity scale for behavioral manifestation
- **Trait Translation**: Mapping from trait scores to behavioral expressions
- **Context Adaptation**: Situation-sensitive behavior modification

---

## Public API

### Module Functions

```elixir
# List all categories
categories = PrismaticModalities.categories()
# => [:verbal_communication, :nonverbal_communication, ...]

# List modalities in a category
modalities = PrismaticModalities.list_category(:verbal_communication)
# => [VocabularyComplexity, SpeechPace, ...]

# Get specific modality module
{:ok, module} = PrismaticModalities.get(:verbal_communication, :vocabulary_complexity)

# Check if modality exists
PrismaticModalities.exists?(:cognitive_expression, :analytical_depth)
# => true

# Search modalities by name/description
results = PrismaticModalities.search("communication")

# Get library statistics
stats = PrismaticModalities.stats()
# => %{total_modalities: 150, total_categories: 10, ...}

# Get all modality modules
all = PrismaticModalities.all()

# Translate traits to modality expressions
expressions = PrismaticModalities.translate_traits(trait_profile, context)
```

### Working with Individual Modalities

```elixir
# Get modality module
{:ok, modality} = PrismaticModalities.get(:verbal_communication, :vocabulary_complexity)

# Create modality state
state = modality.new_state()

# Translate traits to expression
expression = modality.translate_traits(trait_profile, context)
```

---

## Integration with PrismaticTraits

```elixir
alias PrismaticTraits.Manager, as: TraitManager
alias PrismaticModalities.Manager, as: ModalityManager

# Create trait profile
traits = TraitManager.new([{AnalyticalTrait, state}])

# Translate to modalities
modalities = ModalityManager.from_traits(traits, context)

# Get behavioral expressions
expressions = ModalityManager.express(modalities, situation)
```

---

## Module Structure

```
lib/
├── prismatic_modalities.ex           # Main API module
└── prismatic_modalities/
    ├── registry.ex                   # Modality discovery and lookup
    ├── manager.ex                    # Modality collection management
    ├── definitions/                  # Modality category definitions
    │   ├── l1_biological.ex         # Biological modalities
    │   ├── l2_affective.ex          # Affective modalities
    │   ├── l3_cognitive.ex          # Cognitive modalities
    │   ├── l4_social.ex             # Social modalities
    │   ├── l5_metacognitive.ex      # Metacognitive modalities
    │   ├── l6_motivational.ex       # Motivational modalities
    │   ├── l7_attentional.ex        # Attentional modalities
    │   ├── l8_temporal.ex           # Temporal modalities
    │   ├── l9_spatial.ex            # Spatial modalities
    │   ├── l10_epistemic.ex         # Epistemic modalities
    │   ├── l11_existential.ex       # Existential modalities
    │   └── l12_transcendent.ex      # Transcendent modalities
    └── schema/
        └── modality_event.ex         # Event schema for modality changes
```

---

## Expression Level Scale

| Level | Range | Description |
|-------|-------|-------------|
| Minimal | 0.0 - 0.2 | Barely observable expression |
| Low | 0.2 - 0.4 | Subtle, understated expression |
| Moderate | 0.4 - 0.6 | Balanced, typical expression |
| High | 0.6 - 0.8 | Strong, prominent expression |
| Intense | 0.8 - 1.0 | Dominant, defining expression |

---

## Dependencies

### Umbrella Dependencies

- `prismatic_traits` - Source trait definitions (949 traits, 43 categories)

### External Dependencies

- None - Pure Elixir implementation

---

## Testing

```bash
# Run all tests
mix test apps/prismatic_modalities/test

# Run with coverage
mix test apps/prismatic_modalities/test --cover
```

---

## Related Documentation

- [PrismaticTraits](../prismatic_traits/CLAUDE.md) - Underlying trait system
- [PrismaticAgents](../prismatic_agents/CLAUDE.md) - Agent integration
- [Root Documentation](../../CLAUDE.md) - Platform overview

---

## Source

Based on IDEA-0013: Behavioral Expression Framework

---

*Documentation generated for Prismatic Platform Modalities Framework.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
