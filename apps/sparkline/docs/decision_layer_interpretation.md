# Decision Layer Interpretation Framework (Wave 4)

## Overview

The enhanced Decision Layer Interpretation Framework transforms neutral Prismatic engine outputs into actionable user guidance while maintaining strict epistemic integrity. This system provides calm, confident recommendations grounded in actual signals, not heuristics.

## Core Philosophy

### Epistemic Principles

1. **Neutral measurements are truth** - Engine outputs are never reinterpreted or modified
2. **Baseline normalization** - ~50% viral potential is NORMAL, not failure
3. **Signal grounding** - All recommendations tied to measurable weak signals
4. **Explicit uncertainty** - Clear communication of analysis boundaries
5. **No viral promises** - Avoid marketing language and guarantees

### Key Design Decisions

- **50% baseline is normal**: Most content clusters around platform baselines (45-55%)
- **Platform algorithms dominate**: Content quality is secondary to distribution decisions
- **Controllable vs uncontrollable**: Focus only on what users can actually change
- **Measurement vs prediction**: We measure signals, not predict outcomes

## Architecture

```elixir
Analysis Result
    ↓
DecisionInterpretationV2.interpret/1
    ↓
Signal Analysis ← Extract measurements
    ↓           ← Categorize signal strengths
    ↓           ← Determine relative position
    ↓
InterpretationTemplates.get_template/2
    ↓           ← Pattern matching on signals
    ↓           ← Select appropriate template
    ↓
Generate Sections
    ├─ What this score means
    ├─ What is limiting performance
    ├─ What you can realistically improve
    ├─ Recommended next action
    └─ Confidence & limits
```

## Module Structure

### Core Modules

1. **DecisionInterpretationV2** - Main interpretation engine
   - Extracts and normalizes measurements
   - Analyzes signal patterns
   - Generates structured interpretations

2. **InterpretationTemplates** - Pattern-based guidance templates
   - High-performing content
   - Baseline normal content
   - Improvable weak content
   - Low signal coverage
   - Platform mismatch
   - Missing engagement

3. **InterpretationBridge** - Integration and backward compatibility
   - Routes to enhanced or legacy systems
   - Provides unified API
   - Enables A/B testing

### Mandatory Output Structure

Every interpretation MUST include:

```markdown
# Decision Layer Interpretation

## What this score means
Plain explanation of score placement without judgment

## What is limiting performance
Concrete factors from signals and platform gates only

## What you can realistically improve
1-3 specific, controllable levers tied to weak signals

## Recommended next action
One specific recommendation: publish/revise/test with justification

## Confidence & limits
Explicit uncertainty and analysis boundaries
```

## Usage Examples

### Basic Interpretation

```elixir
# Analyze content
analysis = Sparkline.Analysis.Core.analyze(content, platform)

# Generate interpretation
interpretation = Sparkline.Analysis.DecisionInterpretationV2.interpret(analysis)

# Format for display
brief = Sparkline.Analysis.DecisionInterpretationV2.format_interpretation(interpretation)
```

### With Template System

```elixir
# Use bridge for full enhancement
response = Sparkline.Analysis.InterpretationBridge.build_api_response(
  analysis,
  use_enhanced: true,
  use_templates: true
)

# Access interpretation
IO.puts(response.decision_brief)
```

### Platform-Specific Guidance

```elixir
# Templates automatically adjust for platform
analysis = %{
  viral_potential: 0.48,
  platform_intelligence: %{primary_platform: "instagram"},
  subscores: %{
    emotional_contagion: 0.3,
    social_amplification: 0.6,
    content_shareability: 0.5,
    engagement_triggers: 0.2
  }
}

interpretation = DecisionInterpretationV2.interpret(analysis)
# Will recognize Instagram's 45% baseline and provide platform-specific guidance
```

## Signal-to-Recommendation Mapping

| Weak Signal | Recommended Improvement | Expected Uplift |
|------------|------------------------|-----------------|
| emotional_contagion < 0.3 | Add personal story or emotional hook | 20-30% |
| social_amplification < 0.3 | Include question or discussion prompt | 15-25% |
| content_shareability < 0.3 | Restructure with clear hook and takeaway | 15-20% |
| engagement_triggers < 0.3 | Add interactive elements (poll/question) | 25-35% |

## Platform Baselines

| Platform | Normal Baseline | Strong Performance | Weak Performance |
|----------|----------------|-------------------|------------------|
| X/Twitter | 50% | >65% | <35% |
| Instagram | 45% | >60% | <30% |
| LinkedIn | 55% | >70% | <40% |
| TikTok | 42% | >57% | <27% |
| Facebook | 48% | >63% | <33% |

## Confidence Levels

| Confidence Score | Level | Interpretation Reliability |
|-----------------|-------|---------------------------|
| ≥0.70 | High | Strong signal detection, reliable guidance |
| ≥0.45 | Moderate | Acceptable signal coverage, standard variance |
| <0.45 | Limited | Weak signals, high uncertainty, directional only |

## Template Selection Logic

```mermaid
graph TD
    A[Analysis Result] --> B{Signal Analysis}
    B --> C{High Performing?}
    C -->|Yes| D[High Performance Template]
    C -->|No| E{At Baseline?}
    E -->|Yes| F[Baseline Normal Template]
    E -->|No| G{Improvable?}
    G -->|Yes| H[Improvement Template]
    G -->|No| I{Low Signals?}
    I -->|Yes| J[Low Signal Template]
    I -->|No| K{Platform Mismatch?}
    K -->|Yes| L[Platform Template]
    K -->|No| M[Default Template]
```

## Epistemic Validation

The framework enforces epistemic integrity through:

1. **Forbidden terms** - No "viral", "guarantee", "will", "explosive"
2. **No probability conversion** - 75% score ≠ "75% chance"
3. **Explicit uncertainty** - Every interpretation includes limits
4. **Signal grounding** - Recommendations tied to measurable signals
5. **Baseline normalization** - 50% presented as normal, not failure

### Validation Example

```elixir
interpretation = %{
  what_this_means: "Content will likely go viral with 75% chance.",
  # ... other fields
}

{:error, violations} = DecisionInterpretationV2.validate_interpretation(interpretation)
# => ["Reinterpreted scores as probabilities", "Contains marketing terms: viral"]
```

## API Response Structure

```json
{
  "engine_output": {
    "viral_potential": 0.52,
    "subscores": {...},
    "platform": "x",
    "confidence": 0.65
  },
  "interpretation": {
    "what_this_means": "Content measures at 52%, aligning with...",
    "limiting_factors": "• Platform visibility algorithms...",
    "improvement_levers": "1. Add emotional hook...",
    "recommended_action": "Publish during peak hours...",
    "confidence_and_limits": "Moderate confidence (0.65). Measurements..."
  },
  "decision_brief": "# Decision Layer Interpretation\n\n...",
  "metadata": {
    "interpretation_method": "enhanced_with_templates",
    "engine_version": "2.0.0",
    "timestamp": "2024-01-18T..."
  }
}
```

## Testing

```bash
# Run interpretation tests
mix test test/sparkline/analysis/decision_interpretation_v2_test.exs

# Test epistemic integrity
mix test --only epistemic_integrity

# Compare enhanced vs legacy
iex> alias Sparkline.Analysis.InterpretationBridge
iex> comparison = InterpretationBridge.compare_interpretations(analysis)
```

## Configuration

```elixir
# config/config.exs
config :sparkline,
  use_enhanced_interpretation: true,  # Use V2 interpretation
  use_template_system: true,         # Use pattern templates
  baseline_normalization: true       # Present 50% as normal
```

## Performance Considerations

- Interpretation adds ~2-5ms to analysis time
- Template selection is O(1) with pattern matching
- No external dependencies or API calls
- Pure functions enable caching if needed

## Migration from Legacy

The framework is fully backward compatible:

```elixir
# Legacy still works
decision = DecisionLayer.interpret(analysis)

# Progressive enhancement
interpretation = InterpretationBridge.interpret_analysis(
  analysis,
  use_enhanced: feature_flag?(:enhanced_interpretation)
)
```

## Future Enhancements

1. **ML-based template selection** - Learn optimal templates from outcomes
2. **User preference learning** - Adapt language to user style
3. **Multi-language support** - Localized interpretation templates
4. **Industry-specific baselines** - Vertical-specific normalizations
5. **Temporal adjustments** - Time-of-day/week baseline variations

## Conclusion

The enhanced Decision Layer Interpretation Framework provides:
- ✅ Calm, confident guidance without hype
- ✅ Epistemic integrity and explicit uncertainty
- ✅ Baseline normalization (50% is normal)
- ✅ Signal-grounded recommendations
- ✅ Platform-aware guidance
- ✅ Backward compatibility
- ✅ Comprehensive testing

This framework transforms neutral engine measurements into actionable insights while maintaining absolute honesty about what we can and cannot predict.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
