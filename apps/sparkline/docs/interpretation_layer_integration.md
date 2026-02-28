# Sparkline Interpretation Layer Integration Guide

## Overview

The Interpretation Layer (`Sparkline.Analysis.InterpretationLayer`) is a pure deterministic translator that converts Sparkline engine analysis outputs into structured, template-based interpretations. It operates with strict boundaries, no creativity, and no opinion injection.

## Design Principles

1. **Template-Only Output**: All text is generated from predefined templates
2. **Deterministic**: Same input always produces identical output
3. **No Value Judgments**: No forbidden words or recommendations
4. **Pure Function**: No external dependencies or side effects
5. **Strict Validation**: Enforces boundary conditions on all inputs/outputs

## Input Contract

```elixir
%{
  decision: :approve | :reject | :review,
  confidence: float(),  # 0.0 to 1.0
  platform: atom(),      # :twitter, :linkedin, :facebook, etc.
  failure_reasons: [
    %{
      code: atom(),      # One of the 10 predefined codes
      confidence: float() # 0.0 to 1.0
    }
  ]
}
```

## Output Contract

```elixir
%{
  headline: String.t(),           # "Analysis complete: Decision (confidence level)"
  what_is_happening: String.t(),  # Factual description of identified pattern
  why_this_limits: String.t(),    # Explanation of impact on engagement
  summary: String.t()              # Concise summary of main issue
}
```

## Failure Reason Codes

The system recognizes exactly 10 failure reason codes:

1. **content_closed** - Post written as closed observation
2. **conflict_absent** - No tension/disagreement introduced
3. **author_interpretation_missing** - Data without personal stance
4. **emotional_range_narrow** - Muted emotional tone
5. **engagement_trigger_absent** - No triggers for replies/reactions
6. **observational_only** - Describes what, not why it matters now
7. **weak_opening_hook** - Opening lacks curiosity/urgency
8. **low_social_signal_density** - Lacks amplification signals
9. **time_sensitivity_underutilized** - Doesn't leverage immediacy
10. **audience_role_undefined** - Reader not invited into role

## Integration Example

```elixir
defmodule SparklineWeb.AnalysisController do
  alias Sparkline.Analysis.{CoreEngine, InterpretationLayer}

  def analyze(conn, params) do
    # Step 1: Run core analysis
    analysis_result = CoreEngine.analyze(params.content, params.platform)

    # Step 2: Convert to interpretation input
    interpretation_input = %{
      decision: map_decision(analysis_result.decision),
      confidence: analysis_result.confidence,
      platform: params.platform,
      failure_reasons: map_failure_reasons(analysis_result.signals)
    }

    # Step 3: Generate interpretation
    interpretation = InterpretationLayer.interpret(interpretation_input)

    # Step 4: Return combined result
    json(conn, %{
      decision: analysis_result.decision,
      confidence: analysis_result.confidence,
      interpretation: interpretation
    })
  end

  defp map_decision("post"), do: :approve
  defp map_decision("revise_content"), do: :review
  defp map_decision("do_not_post"), do: :reject

  defp map_failure_reasons(signals) do
    signals
    |> Enum.filter(& &1.negative)
    |> Enum.map(&map_to_failure_code/1)
    |> Enum.reject(&is_nil/1)
  end
end
```

## Forbidden Words

The interpretation layer enforces a strict ban on the following words:

- **Recommendations**: should, could, try, consider, recommend, suggest
- **Value Judgments**: better, worse, good, bad, best, worst
- **Obligations**: ought, must, need, want, wish, hope
- **Uncertainty**: advice, advise, maybe, perhaps, possibly, potentially
- **Improvements**: improve, optimization, optimize, enhance, increase, decrease

Any output containing these words will raise a validation error.

## Testing

The interpretation layer includes comprehensive test coverage:

```bash
# Run tests
mix test test/sparkline/analysis/interpretation_layer_test.exs

# Test categories:
# - Basic interpretation scenarios (approve/reject/review)
# - All 10 failure reason codes
# - Confidence level formatting
# - Deterministic behavior verification
# - Input validation (invalid values)
# - Output validation (forbidden words)
# - Edge cases (empty reasons, boundaries)
```

## Usage Examples

### Approval (No Issues)

```elixir
input = %{
  decision: :approve,
  confidence: 0.95,
  platform: :twitter,
  failure_reasons: []
}

InterpretationLayer.interpret(input)
# => %{
#   headline: "Analysis complete: Approval (Very high confidence)",
#   what_is_happening: "No specific issues identified in content",
#   why_this_limits: "Content meets platform engagement patterns",
#   summary: "Content analysis complete without identified issues"
# }
```

### Rejection (With Issues)

```elixir
input = %{
  decision: :reject,
  confidence: 0.85,
  platform: :linkedin,
  failure_reasons: [
    %{code: :weak_opening_hook, confidence: 0.9},
    %{code: :content_closed, confidence: 0.7}
  ]
}

InterpretationLayer.interpret(input)
# => %{
#   headline: "Analysis complete: Rejection (High confidence)",
#   what_is_happening: "First lines do not create curiosity or urgency",
#   why_this_limits: "Weak openings reduce read-through rates",
#   summary: "Opening does not establish engagement momentum"
# }
```

Note: When multiple failure reasons exist, the system selects the one with highest confidence.

### Text Validation

```elixir
# Valid text
InterpretationLayer.validate_text("Analysis complete")
# => {:ok, "Analysis complete"}

# Invalid text with forbidden words
InterpretationLayer.validate_text("You should improve this")
# => {:error, ["should", "improve"]}
```

## Error Handling

The interpretation layer raises `ArgumentError` for invalid inputs:

- Invalid decision value (not :approve/:reject/:review)
- Invalid confidence (not float between 0.0-1.0)
- Invalid platform (not atom)
- Invalid failure reasons structure
- Unknown failure reason codes

## Performance Characteristics

- **Time Complexity**: O(n) where n = number of failure reasons
- **Space Complexity**: O(1) - fixed template storage
- **Deterministic**: No randomness or external calls
- **Pure Function**: Thread-safe, cacheable results

## Maintenance

To add a new failure reason code:

1. Add the code to `@failure_codes` map in the module
2. Define its template with headline, what, why, and summary
3. Add test coverage for the new code
4. Update this documentation

## Deployment Considerations

1. **No Database Required**: Pure function with no persistence needs
2. **No Configuration**: All templates hardcoded in module
3. **No External Services**: Completely self-contained
4. **Thread-Safe**: Can be called concurrently without issues
5. **Cacheable**: Identical inputs produce identical outputs

## Monitoring

Key metrics to track:

- Most common failure reasons
- Confidence distribution
- Decision distribution by platform
- Validation failures (forbidden words)

## Version History

- **v1.0.0** (2026-01-04): Initial implementation with 10 failure codes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
