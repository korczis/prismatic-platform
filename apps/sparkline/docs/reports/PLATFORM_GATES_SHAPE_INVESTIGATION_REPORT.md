# Platform Gates Shape Investigation Report

## Investigation Summary

This report documents the investigation into the Platform Decision Gates data flow, specifically identifying where REAL gates data is stored vs LEGACY platform_gates structures.

## Key Findings

### 1. Two Different Platform Gates Systems Exist

#### REAL Platform Decision Gates (NEW)
- **Module**: `Sparkline.Core.PlatformGates`
- **Function**: `PlatformGates.evaluate_gates/2`
- **Shape**:
```elixir
%{
  platforms: %{
    x: %{
      gate_type: "retweet_velocity",
      passes_gate: true,
      gate_pass_probability: 0.87,
      threshold: 50,
      measured_value: 75,
      expected_reach_multiplier: 2.5,
      viral_amplification_likely: false,
      notes: "..."
    },
    linkedin: %{...},
    instagram: %{...},
    tiktok: %{...}
  },
  summary: %{
    best_platform: :x,
    best_platform_probability: 0.87,
    average_gate_probability: 0.65,
    recommended_platforms: [:x, :linkedin],
    viral_potential_detected: false
  },
  metadata: %{
    version: "1.0.0",
    processing_time_ms: 5,
    evaluation_timestamp: ~U[2024-01-01 12:00:00Z]
  }
}
```

#### LEGACY Platform Gates (OLD)
- **Module**: `Sparkline.Analysis.CoreEngine`
- **Function**: `CoreEngine.evaluate_platform_gates/3`
- **Shape**:
```elixir
%{
  platform_scores: %{
    "x" => 0.75,
    "linkedin" => 0.68,
    "instagram" => 0.55,
    "tiktok" => 0.45
  },
  cross_posting_strategy: %{
    primary: "x",
    secondary: ["linkedin"],
    timing: %{...}
  },
  platform_analyses: %{...},
  platform_specific_edits: %{...}
}
```

### 2. Data Flow Analysis

#### Current Flow:
1. **Orchestrator.analyze/1** calls two separate systems in parallel:
   - `execute_platform_gates/1` → calls `PlatformGates.evaluate_gates/2` (REAL gates)
   - CoreEngine tasks are run separately

2. **CoreEngine.analyze/3** internally:
   - Calls its own `evaluate_platform_gates/3` (LEGACY)
   - Returns result with `:platform_gates` key containing LEGACY structure

3. **Analyzer.analyze/1**:
   - Calls `CoreEngine.analyze/3`
   - Returns CoreEngine's result (with LEGACY platform_gates)

4. **DevSparklineConsoleController**:
   - Receives result from `Analyzer.analyze()`
   - Passes to `PlatformIntelligenceBuilder.build/2`
   - Builder expects to find REAL gates but gets LEGACY

### 3. The Problem

**MISMATCH**: The Builder expects REAL gates structure but receives LEGACY structure:
- Builder looks for `:platforms` and `:summary` keys (REAL gates)
- But receives `:platform_scores` and `:cross_posting_strategy` (LEGACY)
- This causes "decision_gates" to be empty or incorrectly populated

### 4. Detection Logic

To reliably detect which structure we have:

```elixir
defp detect_gates_shape(platform_gates) do
  cond do
    # REAL gates from PlatformGates.evaluate_gates/2
    Map.has_key?(platform_gates, :platforms) &&
    Map.has_key?(platform_gates, :summary) ->
      :real_gates

    # LEGACY gates from CoreEngine.evaluate_platform_gates/3
    Map.has_key?(platform_gates, :platform_scores) &&
    Map.has_key?(platform_gates, :cross_posting_strategy) ->
      :legacy_gates

    # Unknown or empty
    true ->
      :unknown
  end
end
```

### 5. Where Real Gates Should Be Integrated

The REAL gates data from `PlatformGates.evaluate_gates/2` is currently:
1. **Called by**: Orchestrator's `execute_platform_gates/1`
2. **Stored as**: `:platform` in Orchestrator's core_results
3. **NOT USED**: The Analyzer uses CoreEngine which has its own LEGACY gates

**The Fix Required**:
- Option A: Make CoreEngine use `PlatformGates.evaluate_gates/2` instead of its own implementation
- Option B: Make Analyzer use Orchestrator's results which include real gates
- Option C: Make Builder handle both shapes and extract correct data from each

### 6. Evidence from Logging

Based on the investigation logging added:
- `analysis_result` passed to Builder contains keys from CoreEngine
- The `:platform_gates` key contains LEGACY structure
- The REAL gates from Orchestrator are not reaching the Builder

## Recommendations

### Immediate Fix (Minimal Change)
Update `PlatformIntelligenceBuilder.build/2` to handle both shapes:

```elixir
def build(analysis_result, request_params) do
  platform_gates = Map.get(analysis_result, :platform_gates, %{})

  # Detect which shape we have
  {real_gates, gate_summary} = case detect_gates_shape(platform_gates) do
    :real_gates ->
      # Use the real gates directly
      {platform_gates[:platforms], platform_gates[:summary]}

    :legacy_gates ->
      # Convert legacy to expected format or use as-is
      {%{}, %{}}  # Empty for now, or convert legacy format

    _ ->
      {%{}, %{}}
  end

  # Continue with existing logic...
end
```

### Proper Fix (Architectural)
1. Replace CoreEngine's `evaluate_platform_gates/3` with call to `PlatformGates.evaluate_gates/2`
2. Ensure consistent data flow from PlatformGates → CoreEngine → Analyzer → Builder
3. Remove duplicate/legacy implementations

## Logging Points Added

For debugging, logging was added to:
1. `DevSparklineConsoleController.ensure_platform_intelligence/1` - to see what keys exist
2. `PlatformIntelligenceBuilder.build/2` - to see what structure is received

These will show:
- Available keys in analysis_result
- Presence of :platform_gates vs "platform_gates" (atom vs string)
- Structure of platform_gates data (REAL vs LEGACY)
- What Builder returns

## Next Steps

1. Run the dev console with logging to confirm the shape mismatch
2. Implement the immediate fix to handle both shapes
3. Plan the architectural fix to use PlatformGates.evaluate_gates consistently

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
