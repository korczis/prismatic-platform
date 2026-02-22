# ENGINE v1.6.1 P0 Bug Fix Plan: 500 Error on Output Validation Failure

**Priority**: P0 CRITICAL - Production Blocking
**Classification**: Output validation crash with JSON encoding failure
**Created**: 2026-01-20
**Strategic Command Analysis**: Complete

## Executive Summary

**BUSINESS IMPACT**: Critical user-facing failure causing 500 errors instead of proper validation responses. This breaks the Swagger demo experience and damages user trust. When the engine rejects content for containing forbidden words (e.g., "enhance"), the error handling fails catastrophically, exposing internal errors instead of returning a clean rejection response.

**ROOT CAUSE**: The InterpretationLayer raises a string exception when forbidden words are found. This exception contains position information that gets converted to a tuple `{66576, 6}` somewhere in the error propagation chain. When Phoenix tries to JSON-encode the error response, the tuple cannot be encoded, causing a Protocol.UndefinedError and resulting in a 500 error.

**IMMEDIATE ACTION REQUIRED**: Fix error handling to return proper JSON responses, not 500 errors.

## Root Cause Analysis

### 1. Primary Failure Chain
```
1. Image analyzed: 2049x2049 pixels (1px over 2048 threshold - WARNING only)
2. InterpretationLayer.interpret() called with "enhance" in headline
3. validate_output!() finds "enhance" in forbidden words list
4. RAISES string error: "Output validation failed for headline. Forbidden words found: enhance"
5. SparklineAnalyzeController catches error at line 2143
6. Error object contains position tuple {66576, 6} (likely string position/length)
7. Phoenix tries to JSON encode error for response
8. Jason.Encoder protocol not defined for tuple
9. 500 error returned to user
```

### 2. Code Evidence

**InterpretationLayer.ex (lines 273-281)**:
```elixir
defp validate_output!(output) do
  Enum.each(output, fn {key, value} ->
    case validate_text(value) do
      {:ok, _} -> :ok
      {:error, forbidden_words} ->
        raise "Output validation failed for #{key}. Forbidden words found: #{Enum.join(forbidden_words, ", ")}"
    end
  end)
  output
end
```

**SparklineAnalyzeController.ex (lines 2140-2157)**:
```elixir
try do
  InterpretationLayer.interpret(interpretation_input)
rescue
  error ->
    Logger.warning("Interpretation layer failed: #{inspect(error)}")
    # Return minimal fallback interpretation
    %{
      headline: "Analysis complete: #{format_decision_for_headline(decision_atom)}",
      what_is_happening: "Content analysis completed",
      why_this_limits: "Engagement analysis available in counterfactuals",
      summary: "Analysis decision: #{canonical_decision}"
    }
end
```

### 3. Verification Commands

```bash
# Verify forbidden words list includes "enhance"
rg -A5 '@forbidden_words' lib/sparkline/analysis/interpretation_layer.ex

# Check error handling in controller
rg -B2 -A10 'rescue.*error.*->' lib/sparkline_web/controllers/sparkline_analyze_controller.ex

# Find tuple creation patterns
rg '\{[0-9]+,\s*[0-9]+\}' lib --type elixir

# Check JSON encoding pipeline
rg 'Jason.encode|Protocol.UndefinedError' lib
```

## Priority-Ordered Fix Plan

### P0-A: Stop 500 Errors (IMMEDIATE)
**Goal**: Ensure ALL errors return proper JSON, never 500 with encoding failures

**Fix Location**: `lib/sparkline_web/controllers/fallback_controller.ex`

**Changes Required**:
1. Add specific handler for string exceptions containing forbidden words
2. Sanitize ALL error data before JSON encoding
3. Add tuple-to-map conversion for position information

**Implementation**:
```elixir
# In FallbackController.call/2, add before catch-all:
def call(conn, error) when is_exception(error) do
  message = Exception.message(error)
  if String.contains?(message, "Forbidden words found") do
    render_error(conn, 422, "forbidden_words",
                 "Content contains restricted terms",
                 %{details: sanitize_error_details(message)})
  else
    render_error(conn, 500, "internal_error", "An error occurred")
  end
end

defp sanitize_error_details(message) do
  # Extract just the forbidden words, no position tuples
  case Regex.run(~r/Forbidden words found: (.+)$/, message) do
    [_, words] -> %{forbidden_words: String.split(words, ", ")}
    _ -> %{message: String.slice(message, 0, 100)}
  end
end
```

### P0-B: Fix Output Validation Behavior
**Goal**: Return structured errors, not raise exceptions

**Fix Location**: `lib/sparkline/analysis/interpretation_layer.ex`

**Changes Required**:
1. Change validate_output! to return {:error, reason} instead of raising
2. Update interpret/1 to handle validation errors gracefully

**Implementation**:
```elixir
def interpret(input) do
  validate_input!(input)

  output = %{
    headline: generate_headline(input),
    what_is_happening: generate_what_is_happening(input),
    why_this_limits: generate_why_this_limits(input),
    summary: generate_summary(input)
  }

  case validate_output(output) do
    :ok -> output
    {:error, violations} ->
      {:error, {:forbidden_words, violations}}
  end
end

defp validate_output(output) do
  violations =
    Enum.reduce(output, [], fn {key, value}, acc ->
      case validate_text(value) do
        {:ok, _} -> acc
        {:error, words} -> [{key, words} | acc]
      end
    end)

  if violations == [], do: :ok, else: {:error, violations}
end
```

### P0-C: Image Dimension Audit
**Goal**: Verify dimension measurement accuracy

**Investigation Required**:
1. Is 2049x2049 the actual dimension or a measurement error?
2. Should threshold be 2048 or should we allow exactly 2048?

**Commands**:
```bash
# Check threshold definition
rg '@downscale_threshold_px' lib/sparkline/vision/

# Find dimension extraction logic
rg 'extract.*dimensions|image.*width.*height' lib/sparkline/vision/

# Check EXIF handling
rg 'Exif|exif|orientation' lib/sparkline/
```

**Potential Fix**: Change threshold comparison from `>` to `>=` if 2048 should trigger downscaling.

## Test Plan

### Unit Tests

1. **Test forbidden word handling**:
```elixir
# test/sparkline/analysis/interpretation_layer_test.exs
test "returns error tuple for forbidden words" do
  input = %{
    decision: :reject,
    confidence: 0.8,
    platform: :twitter,
    failure_reasons: []
  }

  # Mock generate_headline to return forbidden word
  with_mock generate_headline, [], fn(_) -> "enhance your content" end do
    assert {:error, {:forbidden_words, _}} = interpret(input)
  end
end
```

2. **Test FallbackController forbidden word handling**:
```elixir
# test/sparkline_web/controllers/fallback_controller_test.exs
test "handles forbidden word errors gracefully" do
  conn = build_conn()
  error = {:error, {:forbidden_words, [headline: ["enhance"]]}}

  conn = FallbackController.call(conn, error)

  assert conn.status == 422
  assert json = json_response(conn, 422)
  assert json["error"]["code"] == "forbidden_words"
end
```

### Integration Tests

```elixir
# test/sparkline_web/controllers/sparkline_analyze_controller_test.exs
test "returns proper error for content with forbidden words" do
  # Create content that will trigger forbidden word detection
  conn =
    build_conn()
    |> put_req_header("authorization", "Bearer #{api_key}")
    |> post("/api/sparkline/v1/analyze", %{
      content: "5 ways to enhance your social media presence",
      platform: "linkedin"
    })

  assert json = json_response(conn, 422)
  assert json["error"]["code"] == "forbidden_words"
  refute conn.status == 500
end
```

### Manual Testing
```bash
# Test forbidden word detection
curl -X POST https://sparkline-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"content": "How to enhance your content", "platform": "twitter"}'

# Verify response is 422, not 500
# Verify error message is clean JSON
```

## Safety Checklist

### ✅ NO API Contract Changes
- Error response structure remains unchanged
- Status codes follow existing patterns (422 for validation)
- All successful responses maintain existing format

### ✅ Backward Compatibility
- Existing error handling for other errors unchanged
- Fallback interpretation still works for non-forbidden-word errors
- No changes to successful analysis flow

### ✅ No Data Loss
- All error details logged before sanitization
- Request IDs preserved for debugging
- Original error accessible in logs

### ✅ Rollback Plan
1. Revert InterpretationLayer changes
2. Revert FallbackController changes
3. Deploy previous version
4. No data migration required

## Impact Analysis

### Without This Fix
- **USER IMPACT**: 500 errors break user experience, damage trust
- **BUSINESS IMPACT**: Swagger demo fails, potential customer loss
- **TECHNICAL DEBT**: Error handling remains fragile, future issues likely
- **MONITORING**: Can't distinguish validation errors from system errors

### With This Fix
- **USER IMPACT**: Clean error messages, professional API behavior
- **BUSINESS IMPACT**: Reliable demo experience, maintained trust
- **TECHNICAL DEBT**: Robust error handling, prevent similar issues
- **MONITORING**: Clear error codes for metrics and alerting

## Implementation Order

1. **IMMEDIATE** (30 minutes):
   - P0-A: Add FallbackController handlers
   - Deploy to staging
   - Verify 500 → 422 conversion

2. **TODAY** (2 hours):
   - P0-B: Refactor InterpretationLayer
   - Add comprehensive tests
   - Deploy to staging

3. **TOMORROW** (1 hour):
   - P0-C: Audit image dimensions
   - Fix threshold if needed
   - Monitor for edge cases

## Monitoring & Verification

### Success Metrics
- Zero 500 errors for validation failures
- All forbidden word rejections return 422
- Error messages properly formatted as JSON
- No Protocol.UndefinedError in logs

### Monitoring Commands
```bash
# Check for 500 errors
fly logs --app sparkline-staging | grep "status=500"

# Check for Protocol.UndefinedError
fly logs --app sparkline-staging | grep "Protocol.UndefinedError"

# Monitor forbidden word detections
fly logs --app sparkline-staging | grep "forbidden_words"
```

## Conclusion

This P0 bug represents a critical failure in error handling that damages user experience. The fix is straightforward: sanitize error data before JSON encoding and return structured errors instead of raising exceptions. Implementation should begin immediately with P0-A to stop 500 errors, followed by the proper refactoring in P0-B.

**Strategic Command Recommendation**: Execute P0-A immediately on staging, monitor for 1 hour, then deploy to production. Complete P0-B refactoring within 24 hours.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
