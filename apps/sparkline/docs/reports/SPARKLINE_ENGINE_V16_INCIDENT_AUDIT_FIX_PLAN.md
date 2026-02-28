# SPARKLINE ENGINE v1.6.1 INCIDENT AUDIT & FIX PLAN

## Executive Summary

**Business Impact**: Swagger UI completely unusable for API testing on staging environment, blocking developer productivity and QA testing.

**Technical Impact**: HTTP 500 errors returned instead of proper validation responses, exposing internal implementation details through tuple leakage in JSON responses.

**Root Cause**: Engine v1.6.0 behavioral update introduced the word "enhance" in InterpretationLayer template text, which violates the module's own forbidden word validation, causing an exception that's not properly caught and transformed into a user-facing error.

## Complete Root Cause Chain

### 1. FORBIDDEN WORD LEAKAGE (Primary Cause)
**Location**: `/lib/sparkline/analysis/interpretation_layer.ex:271`
```elixir
defp format_decision(:review), do: "Content enhancement available"  # Contains "enhance"
```

**Validation Rule Violated**: `/lib/sparkline/analysis/interpretation_layer.ex:43`
```elixir
@forbidden_words ~w[
  ...
  improve optimization optimize enhance increase decrease
  ...
]
```

### 2. EXCEPTION RAISING VS ERROR TUPLE RETURNING
**Location**: `/lib/sparkline/analysis/interpretation_layer.ex:280`
```elixir
{:error, forbidden_words} ->
  raise "Output validation failed for #{key}. Forbidden words found: #{Enum.join(forbidden_words, ", ")}"
```
The module raises an exception instead of returning an error tuple, breaking error flow expectations.

### 3. INCOMPLETE ERROR HANDLING IN RESPONSE_FORMATTER
**Location**: `/lib/sparkline/analysis/response_formatter.ex:426`
```elixir
template_result = InterpretationLayer.interpret(interpretation_input)
```
No try/catch block around the interpret call - assumes it always succeeds.

### 4. GENERIC CATCH IN ANALYZER
**Location**: `/lib/sparkline/analysis/analyzer.ex:342`
```elixir
rescue
  error ->
    Logger.error("CORE analysis failed: #{Exception.message(error)}")
    {:error, "CORE analysis failed - please retry"}
```
Catches the exception but returns a generic error message, losing specific context.

### 5. CONTROLLER ERROR PATTERN MATCHING FAILURE
**Location**: `/lib/sparkline_web/controllers/sparkline_analyze_controller.ex:661`
```elixir
{:error, reason} ->
  Logger.error("Sparkline CORE analysis failed", error: reason)
  # Attempts to return 500 with JSON response
```
When exception is raised, Phoenix framework returns the raw error tuple `{66576, 6}` instead of a structured error.

### 6. JASON.ENCODER PROTOCOL ERROR
The tuple `{66576, 6}` (likely internal Phoenix/Erlang error codes) cannot be encoded to JSON, causing:
```
** (Protocol.UndefinedError) protocol Jason.Encoder not implemented for {66576, 6} of type Tuple
```

## Explicit Non-Causal Factors

These issues are confirmed to NOT be the cause of the 500 errors:

1. **Image Dimension Warnings** - The `{2049, 2049}` warnings in logs are informational only, not errors
2. **Vision Provider Issues** - Anthropic Claude is configured correctly and working
3. **API Communication Failures** - Vision analysis completes successfully before the error
4. **Network/Infrastructure** - All services reachable and responding normally

## Engine v1.6 Behavioral Audit

### Where "enhance" Originates
- **Added in**: Engine v1.6.0 behavioral update for "Editorial review available" messaging
- **Intent**: Soften rejection language to be less harsh
- **Implementation**: Changed from "Optimization available" to "Content enhancement available"
- **Problem**: Developer forgot "enhance" was in forbidden words list

### Why Validation Fires AFTER Success
1. Vision analysis completes successfully
2. Core analysis completes successfully
3. ResponseFormatter calls InterpretationLayer at the END of processing
4. Only then does the forbidden word validation trigger
5. This is a post-processing validation failure, not an analysis failure

### LLM Judge v1.6.1 Contribution
The LLM Judge is NOT contributing to this issue. It operates earlier in the pipeline and doesn't generate the problematic text. The issue is purely in the deterministic template layer.

## Three-Tier Fix Plan

### P0: STOP 500s (Error Containment) - 30 minutes

**Objective**: Return proper 4xx validation errors instead of 500s

#### 1. Fix InterpretationLayer Word Choice
```elixir
# /lib/sparkline/analysis/interpretation_layer.ex:271
defp format_decision(:review), do: "Content revision available"  # Remove "enhance"
```

#### 2. Add Error Handling in ResponseFormatter
```elixir
# /lib/sparkline/analysis/response_formatter.ex:426
template_result =
  try do
    InterpretationLayer.interpret(interpretation_input)
  rescue
    error in [RuntimeError, ArgumentError] ->
      Logger.error("Interpretation layer failed: #{inspect(error)}")
      # Return safe fallback interpretation
      %{
        headline: "Analysis complete: #{format_decision(decision_atom)}",
        what_is_happening: "Content analysis completed with standard evaluation",
        why_this_limits: "Standard engagement patterns detected",
        summary: "Analysis results available for review"
      }
  end
```

#### 3. Improve Analyzer Error Response
```elixir
# /lib/sparkline/analysis/analyzer.ex:342
rescue
  error ->
    error_message = Exception.message(error)
    Logger.error("CORE analysis failed: #{error_message}")

    # Return structured error for better handling
    {:error, %{
      type: :analysis_failed,
      message: "Analysis processing error",
      details: if Mix.env() == :dev, do: error_message, else: nil
    }}
```

#### 4. Fix Controller Error Handling
```elixir
# /lib/sparkline_web/controllers/sparkline_analyze_controller.ex:661
{:error, %{type: type, message: message} = error_map} ->
  Logger.error("Sparkline CORE analysis failed", error: error_map)

  conn
  |> put_status(:unprocessable_entity)
  |> JsonUtils.safe_json(%{
    error: %{
      code: to_string(type),
      message: message,
      details: Map.get(error_map, :details)
    }
  })

{:error, reason} ->
  # Legacy error format fallback
  Logger.error("Sparkline CORE analysis failed", error: reason)

  conn
  |> put_status(:unprocessable_entity)
  |> JsonUtils.safe_json(%{
    error: %{
      code: "analysis_failed",
      message: "Analysis engine validation error",
      details: if(is_binary(reason), do: reason, else: nil)
    }
  })
```

### P1: FIX FORBIDDEN WORD LEAKAGE - 1 hour

**Objective**: Prevent forbidden words from appearing in generated text

#### 1. Review ALL InterpretationLayer Templates
- Audit all template strings for forbidden words
- Create unit test that validates all templates
- Add compile-time validation

#### 2. Implement Template Validation Test
```elixir
# /test/sparkline/analysis/interpretation_layer_templates_test.exs
defmodule Sparkline.Analysis.InterpretationLayerTemplatesTest do
  use ExUnit.Case
  alias Sparkline.Analysis.InterpretationLayer

  test "all templates are free of forbidden words" do
    # Test all decision types
    for decision <- [:approve, :reject, :review] do
      for confidence <- [0.1, 0.5, 0.9] do
        input = %{
          decision: decision,
          confidence: confidence,
          platform: :x,
          failure_reasons: []
        }

        result = InterpretationLayer.interpret(input)

        # Validate each field
        for {field, text} <- result do
          assert {:ok, _} = InterpretationLayer.validate_text(text),
            "Field #{field} contains forbidden words in text: #{text}"
        end
      end
    end
  end

  test "failure reason templates are free of forbidden words" do
    # Test all failure reason codes
    failure_codes = [
      :content_closed, :conflict_absent, :author_interpretation_missing,
      :emotional_range_narrow, :engagement_trigger_absent, :observational_only,
      :weak_opening_hook, :low_social_signal_density, :time_sensitivity_underutilized,
      :audience_role_undefined
    ]

    for code <- failure_codes do
      input = %{
        decision: :reject,
        confidence: 0.7,
        platform: :x,
        failure_reasons: [%{code: code, confidence: 0.8}]
      }

      result = InterpretationLayer.interpret(input)

      for {field, text} <- result do
        assert {:ok, _} = InterpretationLayer.validate_text(text),
          "Failure code #{code} produces forbidden words in #{field}: #{text}"
      end
    end
  end
end
```

#### 3. Change Validation Strategy
Instead of raising, return error tuple:
```elixir
# /lib/sparkline/analysis/interpretation_layer.ex:273
defp validate_output!(output) do
  errors = Enum.reduce(output, [], fn {key, value}, acc ->
    case validate_text(value) do
      {:ok, _} -> acc
      {:error, forbidden_words} ->
        [{key, forbidden_words} | acc]
    end
  end)

  if errors == [] do
    output
  else
    error_details = Enum.map(errors, fn {key, words} ->
      "#{key}: #{Enum.join(words, ", ")}"
    end)
    {:error, {:validation_failed, error_details}}
  end
end

# Update interpret/1 to handle the error
def interpret(input) do
  validate_input!(input)

  result = %{
    headline: generate_headline(input),
    what_is_happening: generate_what_is_happening(input),
    why_this_limits: generate_why_this_limits(input),
    summary: generate_summary(input)
  }

  case validate_output!(result) do
    {:error, reason} -> {:error, reason}
    validated -> {:ok, validated}
  end
end
```

### P2: HARDENING (Regression Prevention) - 2 hours

**Objective**: Ensure this class of error never happens again

#### 1. Comprehensive Error Boundary
Create error boundary module for all interpretation operations:
```elixir
defmodule Sparkline.Analysis.InterpretationBoundary do
  require Logger

  def safe_interpret(input) do
    try do
      case Sparkline.Analysis.InterpretationLayer.interpret(input) do
        {:ok, result} -> {:ok, result}
        {:error, reason} -> handle_interpretation_error(reason)
      end
    rescue
      error ->
        Logger.error("Interpretation crashed: #{Exception.message(error)}")
        {:ok, fallback_interpretation(input)}
    catch
      :exit, reason ->
        Logger.error("Interpretation exited: #{inspect(reason)}")
        {:ok, fallback_interpretation(input)}
    end
  end

  defp handle_interpretation_error({:validation_failed, details}) do
    Logger.warning("Interpretation validation failed: #{inspect(details)}")
    # Return safe fallback that definitely has no forbidden words
    {:ok, %{
      headline: "Analysis complete",
      what_is_happening: "Content has been analyzed",
      why_this_limits: "Engagement patterns identified",
      summary: "Results available for review"
    }}
  end

  defp fallback_interpretation(%{decision: decision}) do
    %{
      headline: "Analysis result: #{decision}",
      what_is_happening: "Processing completed",
      why_this_limits: "Standard patterns detected",
      summary: "Review complete"
    }
  end
end
```

#### 2. Add Validation to CI Pipeline
```yaml
# .gitlab-ci.yml or GitHub Actions
test:interpretation:
  stage: test
  script:
    - mix test test/sparkline/analysis/interpretation_layer_templates_test.exs
  only:
    changes:
      - lib/sparkline/analysis/interpretation_layer.ex
      - lib/sparkline/analysis/interpretation_templates.ex
```

#### 3. Monitoring and Alerting
```elixir
# Add to ResponseFormatter
defp track_interpretation_errors(error) do
  :telemetry.execute(
    [:sparkline, :interpretation, :error],
    %{count: 1},
    %{
      error_type: elem(error, 0),
      details: elem(error, 1)
    }
  )
end
```

#### 4. Integration Test Coverage
```elixir
# /test/sparkline_web/controllers/api/v1/analysis_validation_errors_test.exs
defmodule SparklineWeb.Api.V1.AnalysisValidationErrorsTest do
  use SparklineWeb.ConnCase

  @tag :integration
  test "returns 422 for interpretation validation failures", %{conn: conn} do
    # Inject a scenario that would trigger forbidden words
    params = %{
      "content" => "Test content",
      "platform" => "x",
      # Force a decision path that might trigger forbidden words
      "test_override" => "force_interpretation_error"
    }

    conn = post(conn, "/api/v1/analyze", params)

    assert %{
      "error" => %{
        "code" => code,
        "message" => message
      }
    } = json_response(conn, 422)

    assert code in ["validation_failed", "analysis_failed"]
    refute String.contains?(message, "forbidden")
    refute conn.status == 500
  end
end
```

## Rollback Strategy

### For Each Fix Level:

**P0 Rollback**:
- Revert InterpretationLayer word change
- Remove error handling wrappers
- Restart services
- Time: 5 minutes

**P1 Rollback**:
- Revert template validation changes
- Remove test files
- Restart services
- Time: 10 minutes

**P2 Rollback**:
- Remove boundary module
- Revert monitoring
- Remove CI changes
- Time: 15 minutes

## Testing Plan

### P0 Validation (Immediate)
1. Deploy P0 fix to staging
2. Test via Swagger UI with known failing request
3. Verify 422 response instead of 500
4. Check JSON structure is valid

### P1 Validation (Post-fix)
1. Run template validation test suite
2. Test all decision paths via API
3. Verify no forbidden words in any response
4. Load test with 100 varied inputs

### P2 Validation (Hardening)
1. Inject deliberate template errors
2. Verify graceful degradation
3. Check monitoring/alerting triggers
4. Run chaos testing scenarios

## Version Management Strategy

### Version Bump Decision
- **Current**: v1.6.1
- **After P0**: v1.6.2 (patch - bug fix only)
- **After P1**: v1.6.2 (same - internal improvement)
- **After P2**: v1.7.0 (minor - added error boundaries and monitoring)

### API Response Changes
```json
{
  "meta": {
    "engine_version": "1.6.2",  // After P0
    "engine_patch_notes": "Validation error handling improved"
  }
}
```

## Monitoring Requirements

### Key Metrics to Track
1. **500 Error Rate**: Should drop to 0 after P0
2. **422 Error Rate**: May increase slightly (proper validation)
3. **Interpretation Fallback Rate**: Track when fallback templates used
4. **Response Time**: Should not increase by more than 5ms

### Alert Thresholds
- 500 errors > 0.1% of requests → P0 CRITICAL
- Interpretation failures > 1% → P1 WARNING
- Fallback usage > 5% → P2 INVESTIGATION

## Success Criteria

### P0 Success (Immediate)
✅ No 500 errors for validation failures
✅ Swagger UI fully functional
✅ All errors return valid JSON
✅ Error messages don't expose internals

### P1 Success (Short-term)
✅ Zero forbidden words in any response
✅ All templates pass validation
✅ Test coverage > 95% for templates
✅ CI pipeline catches template violations

### P2 Success (Long-term)
✅ Zero unhandled exceptions in interpretation
✅ Graceful fallbacks for all error cases
✅ Full observability of interpretation errors
✅ Regression impossible due to boundaries

## Timeline

- **P0 Implementation**: 30 minutes
- **P0 Testing**: 15 minutes
- **P0 Deployment**: 15 minutes
- **P1 Implementation**: 1 hour
- **P1 Testing**: 30 minutes
- **P2 Implementation**: 2 hours
- **P2 Testing**: 1 hour
- **Full Completion**: 5.5 hours

## Risk Assessment

### P0 Risks
- **Risk**: Fallback template also has forbidden words
- **Mitigation**: Use minimal, validated template
- **Probability**: Low (10%)

### P1 Risks
- **Risk**: Performance impact from validation
- **Mitigation**: Cache validation results
- **Probability**: Low (15%)

### P2 Risks
- **Risk**: Error boundary masks real issues
- **Mitigation**: Comprehensive logging/monitoring
- **Probability**: Medium (30%)

## Recommendations

1. **Immediate Action**: Deploy P0 fix within next hour to restore Swagger UI
2. **Follow-up**: Complete P1 within 24 hours to prevent recurrence
3. **Hardening**: Schedule P2 for next sprint for long-term reliability
4. **Process Change**: Add "forbidden word check" to PR checklist
5. **Documentation**: Update engine development guide with template requirements

## Appendix: Evidence

### Production Log Sample
```
[error] GenServer #PID<0.8844.0> terminating
** (RuntimeError) Output validation failed for headline. Forbidden words found: enhance
    (sparkline 0.1.0) lib/sparkline/analysis/interpretation_layer.ex:280
```

### Swagger UI Error
```
{
  "errors": {
    "detail": "Internal Server Error"
  }
}
```

### Raw Phoenix Error
```
** (Protocol.UndefinedError) protocol Jason.Encoder not implemented for {66576, 6} of type Tuple
```

---

**Document Version**: 1.0.0
**Author**: Incident Response Team
**Date**: 2024-01-20
**Classification**: P0 Critical - Production Impact

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
