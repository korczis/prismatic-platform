# Emotion-First Policy Integration Guide

## Quick Start

This guide shows how to integrate the emotion-first decision policy into Sparkline's existing analysis pipeline with minimal disruption.

---

## 1. Configuration

Add to `config/config.exs`:

```elixir
config :sparkline, :decision_policy,
  enabled: true,
  mode: :emotion_first,  # :traditional | :emotion_first | :hybrid
  virality_threshold: 0.35,
  counterfactual_delta: 0.20,
  confidence_floor: 0.15
```

---

## 2. CoreEngine Integration

### Option A: Parallel Processing (Recommended)

Add emotion-first processing as a parallel task in `CoreEngine.analyze_with_safety/4`:

```elixir
# lib/sparkline/analysis/core_engine.ex - Line 107
tasks = [
  Task.async(fn -> run_distribution_simulation(normalized_input, features) end),
  Task.async(fn -> evaluate_platform_gates(normalized_input, features, weak_signals) end),
  Task.async(fn -> generate_counterfactuals(normalized_input, features) end),
  Task.async(fn -> model_audience_resonance(normalized_input, features) end),
  Task.async(fn -> calculate_epistemic_split(normalized_input, features, weak_signals) end),
  Task.async(fn -> run_trait_analysis(features, weak_signals, input_metadata) end),
  # NEW: Add emotion-first decision task
  Task.async(fn -> run_emotion_first_decision(normalized_input, features) end)
]

# Line 118: Await results
[distribution, platform_gates, counterfactuals, audience, epistemic_split, trait_analysis, emotion_decision] =
  Task.await_many(tasks, 8000)
```

Add the processing function:

```elixir
# Add after line 617 in core_engine.ex
defp run_emotion_first_decision(input, features) do
  if emotion_first_enabled?() do
    # Build a lightweight analysis result for emotion processor
    analysis_stub = %{
      input_content: Map.get(input, :content, ""),
      features: features,
      input_metadata: Map.get(input, :input_metadata, %{}),
      confidence_score: 0.5  # Will be replaced by emotion-first logic
    }

    EmotionFirstPolicy.decide(analysis_stub)
  else
    nil
  end
end

defp emotion_first_enabled? do
  Application.get_env(:sparkline, :decision_policy, [])
  |> Keyword.get(:enabled, false)
end
```

### Option B: Post-Processing Override

Override decision brief generation after main analysis:

```elixir
# Line 233 in core_engine.ex - Replace decision brief generation
decision_brief = if emotion_first_enabled?() do
  # Pass full result to emotion-first policy
  EmotionFirstPolicy.generate_brief(result_with_emoji)
else
  DecisionBrief.generate_structured(result_with_emoji)
end
```

---

## 3. API Response Integration

Modify the result structure to include emotion-first data:

```elixir
# In core_engine.ex, after line 230
result_with_emotion = if emotion_decision do
  Map.merge(result_with_emoji, %{
    emotion_first_decision: emotion_decision,
    decision_policy: "emotion_first"
  })
else
  result_with_emoji
end
```

---

## 4. DecisionBrief Override

Update `DecisionBrief.determine_verdict/1` to check for emotion-first mode:

```elixir
# lib/sparkline/analysis/decision_brief.ex - Line 79
defp determine_verdict(result) do
  # Check for emotion-first override
  if emotion_first_verdict = get_in(result, [:emotion_first_decision, :decision]) do
    format_emotion_verdict(emotion_first_verdict)
  else
    # Original logic
    score = get_confidence_score(result)
    determine_verdict_from_confidence(score)
  end
end

defp format_emotion_verdict(:post), do: "Post immediately"
defp format_emotion_verdict(:post_with_caveats), do: "Post with improvements"
defp format_emotion_verdict(:needs_human_review), do: "Requires human review"
defp format_emotion_verdict(_), do: "Review recommended"
```

---

## 5. Controller Integration

Update the SparklineAnalyzeController to handle emotion-first mode:

```elixir
# lib/sparkline_web/controllers/sparkline_analyze_controller.ex

defp format_response(result, start_time) do
  # Check if emotion-first is enabled
  response = if emotion_decision = Map.get(result, :emotion_first_decision) do
    # Merge emotion-first decision into main response
    result
    |> Map.put(:decision, format_emotion_decision(emotion_decision))
    |> Map.put(:decision_policy, "emotion_first")
    |> Map.put(:emotional_triggers, emotion_decision.emotional_triggers)
    |> Map.put(:suggested_hooks, emotion_decision.suggested_hooks)
  else
    result
  end

  # Continue with normal formatting...
  Map.put(response, :processing_time_ms, calculate_processing_time(start_time))
end
```

---

## 6. Testing Integration

### Unit Test for Integration

```elixir
# test/sparkline/analysis/core_engine_emotion_test.exs
defmodule Sparkline.Analysis.CoreEngineEmotionTest do
  use ExUnit.Case

  setup do
    # Enable emotion-first for tests
    Application.put_env(:sparkline, :decision_policy,
      enabled: true,
      mode: :emotion_first,
      virality_threshold: 0.35
    )

    on_exit(fn ->
      Application.delete_env(:sparkline, :decision_policy)
    end)
  end

  test "emotion-first overrides low confidence with high virality" do
    input = %{
      content: "You won't believe what happened next",
      platform: "x"
    }

    result = CoreEngine.analyze(input, %{}, [])

    assert result.emotion_first_decision.decision == :post
    assert result.confidence_score >= 0.45  # Boosted
  end
end
```

### Integration Test

```bash
# Create test script
cat > test_emotion_first.sh << 'EOF'
#!/bin/bash

# Test emotion-first decision with high virality content
curl -X POST http://localhost:4000/api/v1/sparkline/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "BREAKING: Scientists discover shocking truth about coffee that changes everything we thought we knew",
    "platform": "x",
    "config": {
      "decision_policy": "emotion_first"
    }
  }' | jq '.decision, .virality_score, .emotional_triggers'
EOF

chmod +x test_emotion_first.sh
```

---

## 7. Feature Flag Implementation

For safe rollout, implement feature flags:

```elixir
defmodule Sparkline.FeatureFlags do
  def emotion_first_enabled?(user_id \\ nil) do
    cond do
      # Check user-specific override
      user_override?(user_id) -> true

      # Check percentage rollout
      in_rollout_percentage?(user_id) -> true

      # Check global flag
      global_enabled?() -> true

      # Default
      true -> false
    end
  end

  defp global_enabled? do
    Application.get_env(:sparkline, :decision_policy, [])
    |> Keyword.get(:enabled, false)
  end

  defp in_rollout_percentage?(nil), do: false
  defp in_rollout_percentage?(user_id) do
    percentage = Application.get_env(:sparkline, :emotion_first_rollout, 0)
    :erlang.phash2(user_id, 100) < percentage
  end
end
```

---

## 8. Monitoring & Telemetry

Add telemetry events for emotion-first decisions:

```elixir
# In EmotionFirstPolicy.decide/1
:telemetry.execute(
  [:sparkline, :emotion_first, :decision],
  %{
    virality_score: decision.virality_score,
    confidence_boost: decision.confidence - epistemic_confidence,
    emotional_triggers: length(decision.emotional_triggers)
  },
  %{
    decision: decision.decision,
    override_applied: decision.decision != traditional_decision
  }
)
```

Dashboard queries:

```sql
-- Emotion-first override rate
SELECT
  DATE(created_at) as date,
  COUNT(*) FILTER (WHERE decision_policy = 'emotion_first') as emotion_decisions,
  COUNT(*) as total_decisions,
  ROUND(100.0 * COUNT(*) FILTER (WHERE decision_policy = 'emotion_first') / COUNT(*), 2) as percentage
FROM content_analyses
GROUP BY DATE(created_at);

-- Virality threshold effectiveness
SELECT
  CASE
    WHEN virality_score >= 0.35 THEN 'mandatory_post'
    WHEN virality_score >= 0.25 THEN 'suggest_post'
    ELSE 'review'
  END as threshold_band,
  COUNT(*) as count,
  AVG(actual_engagement) as avg_engagement
FROM content_analyses
WHERE decision_policy = 'emotion_first'
GROUP BY threshold_band;
```

---

## 9. Rollback Plan

If issues arise, disable emotion-first without code changes:

```elixir
# Runtime configuration via environment variable
config :sparkline, :decision_policy,
  enabled: System.get_env("EMOTION_FIRST_ENABLED", "false") == "true"
```

Rollback command:
```bash
# Disable emotion-first immediately
export EMOTION_FIRST_ENABLED=false
# Restart application
```

---

## 10. A/B Testing Setup

Compare traditional vs emotion-first:

```elixir
defmodule Sparkline.ABTest do
  def assign_variant(request_id) do
    if :rand.uniform() < 0.5 do
      {:control, :traditional}
    else
      {:treatment, :emotion_first}
    end
  end

  def track_outcome(request_id, variant, engagement_metrics) do
    :telemetry.execute(
      [:sparkline, :ab_test, :emotion_first],
      engagement_metrics,
      %{variant: variant, request_id: request_id}
    )
  end
end
```

---

## Migration Checklist

- [ ] Add EmotionFirstPolicy module
- [ ] Update CoreEngine with integration point
- [ ] Add configuration settings
- [ ] Update API response formatting
- [ ] Add telemetry events
- [ ] Create feature flags
- [ ] Write integration tests
- [ ] Update documentation
- [ ] Deploy to staging
- [ ] Run A/B test (1 week)
- [ ] Analyze results
- [ ] Full rollout or iterate

---

## Performance Considerations

The emotion-first policy adds minimal overhead:
- ~10ms for emotional signal extraction
- ~5ms for decision override logic
- ~15ms for hook generation (if applicable)

Total: ~30ms additional latency in worst case

Optimization opportunities:
- Cache trait profiles (5ms savings)
- Precompute emotional templates (3ms savings)
- Parallel hook generation (7ms savings)

---

## Support & Troubleshooting

Common issues:

1. **Decision conflicts**: Check `decision_policy` config
2. **Missing emotional triggers**: Verify feature extraction
3. **Low confidence boosts**: Check trait profile data
4. **Hook generation failures**: Ensure content has extractable subjects

Debug mode:
```elixir
Logger.configure(level: :debug)
# Check logs for [debug] Emotion-first decision:
```

---

**Document Version**: 1.0.0
**Integration Complexity**: Medium
**Rollout Risk**: Low (with feature flags)
**Expected Timeline**: 1-2 weeks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
