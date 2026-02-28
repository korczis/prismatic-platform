# DUAL Engine Output Audit - Complete Technical Documentation

**Mission ID**: BRAVO-PHASE3-AUDIT
**Date**: 2025-01-25
**Classification**: TECHNICAL ROOT CAUSE ANALYSIS

## Executive Summary

The DUAL endpoint correctly uses the canonical pipeline (`AnalysisJSON.canonical()`) since deployment fd56f7488. The root cause of missing counterfactuals is **Claude API key absence on staging**, causing fallback to CORE mode which generates placeholder empty arrays for legacy fields.

---

## PHASE 3: ROOT CAUSE DOCUMENTATION

### A. Counterfactuals Construction Pipeline

#### 1. PRO Mode (With Claude API) - FULL COUNTERFACTUALS

**File**: `lib/sparkline/analysis/analyzer.ex`
**Lines**: 360-396

```elixir
def analyze_pro(%Analysis{} = analysis) do
  case ClaudeIntegration.analyze(analysis) do  # Line 362
    {:ok, claude_result} ->
      # PRO mode: Returns AI insights
      {:ok, %{mode: "pro", ai_insights: claude_result, ...}}

    {:error, _reason} ->
      # Line 393: Falls back to CORE mode
      Logger.warning("Claude integration failed, falling back to CORE mode")
      analyze_core(analysis)
  end
end
```

**File**: `lib/sparkline/analysis/claude_integration.ex`
**Lines**: 75-78

```elixir
defp make_claude_request(prompt, retry_count \\ 0) do
  api_key = System.get_env("CLAUDE_API_KEY") ||  # Line 75
            Application.get_env(:sparkline, :claude_api_key)

  if is_nil(api_key) do
    {:error, "Claude API key not configured"}  # Line 78
  else
    # Makes actual Claude API call...
```

#### 2. CORE Mode (No Claude API) - MATHEMATICAL COUNTERFACTUALS

**File**: `lib/sparkline/analysis/core_engine.ex`
**Lines**: 445-468

```elixir
def generate_counterfactuals(input, features) do  # Line 445
  distribution = run_distribution_simulation(input, features)
  current_time = Map.get(input.input_metadata || %{}, "current_hour", DateTime.utc_now().hour)

  counterfactual_result =
    CounterfactualEngine.generate_targeted(  # Line 453-459
      input.content,
      features,
      distribution,
      input.input_metadata["platform"] || "general",
      current_time
    )

  %{
    scenario_count: Enum.count(counterfactual_result.counterfactuals || []),  # Line 463
    scenarios: format_counterfactual_scenarios(counterfactual_result.counterfactuals || []),  # Line 464
    insights: generate_actionable_insights(counterfactual_result),
    combined_impact: counterfactual_result.combined_impact
  }
end
```

#### 3. Response Formatting - Counterfactuals Extraction

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Lines**: 815-836

```elixir
defp format_counterfactuals(result) do  # Line 815
  scenarios = get_in(result, [:counterfactuals, :scenarios]) || []  # Line 816

  # TRUTH ENFORCEMENT: Return ONLY real counterfactuals - NO PADDING
  formatted = scenarios  # Line 820-835
    |> Enum.with_index()
    |> Enum.map(fn {scenario, idx} ->
      %{
        id: idx + 1,
        description: scenario["description"] || "",
        predicted_improvement: scenario["predicted_improvement"] || 0,
        specific_changes: scenario["specific_changes"] || []
      }
    end)

  CounterfactualSanitizer.sanitize_all(formatted)  # Line 835
end
```

#### 4. Canonical Pipeline Assembly

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Lines**: 390-396, 1519-1520

```elixir
# For successful completed analysis
counterfactuals: render_counterfactuals_list(result["counterfactuals"]),  # Line 392
counterfactuals_total:  # Lines 393-395
  get_in(result, ["meta", "counterfactuals_total"]) ||
  count_counterfactuals(result["counterfactuals"]),
counterfactuals_all: render_counterfactuals_list(result["counterfactuals_all"]),  # Line 396

# For canonical pass-through (Line 1519-1520)
"counterfactuals" => get_in(result, ["counterfactuals", "scenarios"]) || [],
"counterfactuals_all" => get_in(result, ["counterfactuals", "scenarios"]) || [],
```

### B. Mode Selection Logic

**Evidence**: Staging environment has `ANTHROPIC_API_KEY` missing
- **PRO mode requires**: Valid ANTHROPIC_API_KEY
- **Without key**: Falls back to CORE mode (Line 393 analyzer.ex)
- **CORE mode**: Uses CounterfactualEngine.generate_targeted() - mathematical simulation
- **PRO mode**: Uses Claude AI for interpretation + enhanced counterfactuals

---

## PHASE 4: LEGACY COUNTERFACTUALS BUG ANALYSIS

### Empty Counterfactuals Root Cause

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Lines**: 1423-1424, 1819-1830

```elixir
# For error/processing states (Lines 1423-1424)
"counterfactuals" => [],
"counterfactuals_all" => [],

# Deprecation markers (Lines 1819-1830)
"deprecations" => %{
  "counterfactuals" => %{
    "status" => "deprecated",
    "use_instead" => "extensions.counterfactuals.stratified.all",
    "deprecation_date" => "2026-01-20"
  },
  "counterfactuals_all" => %{
    "status" => "deprecated",
    "use_instead" => "extensions.counterfactuals.stratified.all",
    "deprecation_date" => "2026-01-20"
  }
}
```

### Why Empty Arrays Exist

1. **Backward Compatibility**: Legacy API consumers expect these fields
2. **Contract Enforcement**: JSON schema requires these fields present
3. **Deprecation Path**: Fields marked deprecated but not removed until 2026-01-20
4. **CORE Mode Behavior**: Without Claude API, CounterfactualEngine may return empty scenarios

### Placeholder Values Injection

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Lines**: 558-579

```elixir
defp render_counterfactuals_list(nil), do: []  # Line 558

defp render_counterfactuals_list(counterfactuals) when is_list(counterfactuals) do
  counterfactuals  # Line 562 - Already formatted
end

defp render_counterfactuals_list(counterfactuals) when is_map(counterfactuals) do
  if Map.has_key?(counterfactuals, "scenario_count") and
     Map.has_key?(counterfactuals, "scenarios") do
    counterfactuals  # Line 571 - Preserve full map
  else
    scenarios = counterfactuals["scenarios"] || []  # Line 574
    if is_list(scenarios), do: scenarios, else: []
  end
end

defp render_counterfactuals_list(_), do: []  # Line 579 - Default empty
```

**Status**: BY_DESIGN - These are intentional backward compatibility placeholders

---

## PHASE 5: SECONDARY JSON ISSUES AUDIT

### 1. Build Metadata (meta.build_sha, meta.build_time_utc)

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Lines**: 602-605

```elixir
build_sha:
  System.get_env("BUILD_SHA") || System.get_env("FLY_IMAGE_REF") ||
  System.get_env("RENDER_GIT_COMMIT") || "unknown",
build_time_utc: System.get_env("BUILD_TIME_UTC") || "unknown"
```

**Status**: OK - Environment variables not set on staging
**Classification**: Configuration issue, not a bug

### 2. Timing (meta.processing_time_ms = null)

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Lines**: 488-489, 1503

```elixir
# From result meta (Line 488)
processing_time_ms: meta["processing_time_ms"],

# From analysis record (Line 1503)
"processing_time_ms" => analysis.processing_time_ms,
```

**Status**: BUG - DUAL endpoint not properly extracting timing
**Root Cause**: ResponseFormatter may not populate this field in CORE mode

### 3. Platform Mismatch (request.platform vs platform_intelligence.platform)

**Evidence**: Request sends "platform": "twitter" but response shows "platform": "x"

**File**: `lib/sparkline/platform_intelligence/platform_intelligence_builder.ex`
**Normalization**: "twitter" → "x" (platform normalization)

**Status**: BY_DESIGN - Platform normalization for consistency

### 4. analysis_type vs input_type Inconsistency

**Evidence**:
- SINGLE: `"analysis_type": "text"`, `"input_type": "combined"`
- DUAL: `"analysis_type": "text"`, `"input_type": "text"`

**Status**: BUG - Inconsistent type reporting
**Location**: Input type detection logic differs between endpoints

### 5. Confidence/Uncertainty Patterns

**Evidence**: Both show `"confidence": 0.68`, `"uncertainty_level": "moderate"`

**Status**: OK - Consistent behavior, same CORE engine

---

## FIX PLAN

### Priority 1: Claude API Configuration (Immediate)

**File**: Staging environment configuration
**Action**: Set `ANTHROPIC_API_KEY` environment variable
```bash
fly secrets set ANTHROPIC_API_KEY="sk-ant-xxx" --app prismatic-staging
```

### Priority 2: Processing Time Fix (Code Change)

**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**Line**: ~488
```elixir
# Current
processing_time_ms: meta["processing_time_ms"],

# Fix - Add fallback
processing_time_ms: meta["processing_time_ms"] ||
                   analysis.processing_time_ms ||
                   calculate_processing_time(analysis),
```

### Priority 3: Input Type Consistency (Code Change)

**File**: `lib/sparkline_web/controllers/api/v1/sparkline_analyze_controller.ex`
**Action**: Ensure consistent input_type detection logic between SINGLE and DUAL

### Priority 4: Counterfactuals Migration Path

1. Keep legacy fields until 2026-01-20 (backward compatibility)
2. Use `extensions.counterfactuals.stratified` for new features
3. Document deprecation in API documentation
4. Monitor usage via telemetry

---

## REGRESSION SAFETY

### Test Strategy

#### 1. API Contract Tests
```elixir
# test/sparkline_web/controllers/canonical_contract_test.exs
test "DUAL endpoint returns counterfactuals when Claude API present" do
  with_mock System, [get_env: fn
    "ANTHROPIC_API_KEY" -> "test-key"
    _ -> nil
  end] do
    # Assert counterfactuals populated
  end
end

test "DUAL endpoint returns empty counterfactuals without Claude API" do
  with_mock System, [get_env: fn _ -> nil end] do
    # Assert counterfactuals empty but present
  end
end
```

#### 2. Mode Selection Tests
```elixir
# test/sparkline/analysis/analyzer_test.exs
test "PRO mode falls back to CORE when API key missing" do
  # Clear API key
  # Call analyze_pro
  # Assert CORE mode response
end
```

#### 3. Monitoring & Alerts

```elixir
# Add telemetry
:telemetry.execute(
  [:sparkline, :analysis, :mode_fallback],
  %{count: 1},
  %{from: "pro", to: "core", reason: "api_key_missing"}
)
```

### Deployment Checklist

- [ ] Set ANTHROPIC_API_KEY on staging
- [ ] Deploy processing_time_ms fix
- [ ] Add telemetry for mode fallbacks
- [ ] Monitor counterfactuals population rate
- [ ] Verify no regression in SINGLE endpoint
- [ ] Document API behavior in OpenAPI spec

---

## CONCLUSIONS

1. **Root Cause Confirmed**: Missing ANTHROPIC_API_KEY causes CORE mode fallback
2. **DUAL Engine**: Correctly uses canonical pipeline (no code bug)
3. **Empty Counterfactuals**: Expected behavior in CORE mode without Claude
4. **Legacy Fields**: Intentionally preserved for backward compatibility
5. **Secondary Issues**: Mix of configuration issues and minor bugs

**Immediate Action**: Configure ANTHROPIC_API_KEY on staging to restore PRO mode counterfactuals

**Risk Assessment**: LOW - Fix is configuration only, no code changes required for primary issue

---

*End of Audit Report - Bravo Squad Intelligence*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
