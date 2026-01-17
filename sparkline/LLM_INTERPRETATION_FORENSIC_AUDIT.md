# LLM INTERPRETATION FORENSIC AUDIT

**Date**: 2026-01-17
**Auditor**: Claude (Anthropic)
**Scope**: LLM Interpretation Layer in Sparkline Platform
**Evidence Standard**: ZERO TOLERANCE - Every claim backed by file:line evidence

---

## AUDIT - EXISTING LLM INTERPRETATION

### 1. PRIMARY LLM MODULE FOUND

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/interpretation_llm.ex`

**Lines 1-242**: Complete InterpretationLLM module implementation

**Evidence of Anthropic Integration**:
- Line 19: `@claude_api_url "https://api.anthropic.com/v1/messages"`
- Line 21: `@claude_model "claude-3-haiku-20240307"`
- Line 23: `@timeout_ms 5000` (5 second timeout)
- Line 10: Documentation states "Anthropic-only (no OpenAI, no fallbacks)"

**Input Processing** (Lines 78-127):
- Receives `engine_response` map containing:
  - `:decision` (line 80)
  - `:confidence` (line 81)
  - `:score` (line 82)
  - `:platform_intelligence.decision_gates` (line 85)
  - `:counterfactuals` (line 88)
  - `:diagnostics` with weak_signals and failure_reasons (lines 91-93)

**Output Shape** (Lines 26-31):
```elixir
@type interpretation_result :: %{
  headline: String.t(),
  what_is_happening: String.t(),
  why_this_limits: String.t(),
  summary: String.t()
}
```

**API Key Resolution** (Lines 74-76):
```elixir
System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)
```

**Failure Modes**:
- Line 53: Returns `{:error, :api_key_missing}` if no API key
- Line 169: Returns `{:error, {:api_error, status}}` for non-200 responses
- Line 172: Returns `{:error, :timeout}` on timeout
- Lines 190-196: Falls back to `fallback_interpretation()` on parse errors

**Fallback Interpretation** (Lines 234-241):
```elixir
%{
  headline: "Analysis complete",
  what_is_happening: "Content analysis completed",
  why_this_limits: "Engagement analysis available in counterfactuals",
  summary: "Analysis completed successfully"
}
```

### 2. CONTROLLER INTEGRATION

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/sparkline_analyze_controller.ex`

**Lines 195, 2167**: Interpret flag parsing
```elixir
interpret = params["interpret"] == "true" || params["interpret"] == true
```

**Lines 1366-1394**: LLM interpretation invocation
```elixir
if interpret do
  case InterpretationLLM.interpret(core_analysis) do
    {:ok, llm_interpretation} ->
      {llm_interpretation, initial_warnings}
    {:error, reason} ->
      fallback = generate_interpretation(canonical_decision, confidence, input, analysis_result)
      {fallback, initial_warnings ++ [warning]}
  end
else
  fallback = generate_interpretation(canonical_decision, confidence, input, analysis_result)
  {fallback, initial_warnings}
end
```

**Line 1423**: Interpretation added to response
```elixir
interpretation: interpretation,
```

### 3. RESPONSE FORMATTER MODULE

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/response_formatter.ex`

**Lines 12, 262**: Uses both InterpretationLLM and InterpretationLayer
**Lines 244-285**: `generate_interpretation_with_warnings` function handles LLM vs template fallback
**Lines 371-375**: Error reason formatting functions

**Template Fallback Mechanism** (Lines 287-330):
- Uses `InterpretationLayer.interpret` for deterministic template
- Formats result as string via `format_interpretation_string`

### 4. OTHER LLM MODULES

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/llm_text_classifier.ex`

**Purpose**: ValidityGate text classification (Lines 2-18)
- Lines 24-26: Uses `claude-3-haiku-20240307` model
- Lines 57-74: Classifies text as valid/invalid for analysis
- Lines 77-97: Falls back to heuristics if no API key

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/claude_integration.ex`

**Purpose**: Pro mode analysis (Lines 2-11)
- Line 18: Same Claude model `claude-3-haiku-20240307`
- Line 76: API key from `CLAUDE_API_KEY` (different env var)
- Lines 30-40: Single analyze function for content analysis

### 5. VISION PROVIDERS (SEPARATE FROM INTERPRETATION)

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/vision/providers/anthropic.ex`
- Vision analysis using Claude for images

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/vision/providers/openai.ex`
- OpenAI GPT-4V implementation (Lines 1-272)
- Line 271: Uses `OPENAI_API_KEY` environment variable
- **NOTE**: Vision providers are SEPARATE from interpretation layer

---

## CONTRACT CHECK - interpretation FIELD

### GOLDEN CONTRACT DEFINITION

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/golden.json`

**Lines 1-9**: Interpretation field as MAP with 4 keys:
```json
"interpretation": {
  "summary": "The content analysis recommends not publishing...",
  "headline": "Content analysis suggests post should not be published",
  "what_is_happening": "The analysis indicates the content...",
  "why_this_limits": "The low confidence and score suggest..."
}
```

### CONTRACT ENFORCEMENT

**InterpretationLLM Module**:
- Lines 26-31: Type spec matches contract exactly (4 string fields)
- Lines 214-229: `validate_and_normalize_interpretation` ensures all 4 fields present
- Line 225: Truncates each field to max 500 chars
- Lines 234-241: Fallback returns valid map structure

**Controller**:
- Lines 1368-1371: On success, uses LLM map directly
- Lines 1385-1389: On failure, uses `generate_interpretation` fallback
- Line 2063: `generate_interpretation` function exists but returns template

**Response Formatter**:
- Lines 319-330: `format_interpretation_string` converts map to string
- **ISSUE**: This converts the map to a string, breaking contract compliance

### VALIDATION LOGIC

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/interpretation_llm.ex`

**Lines 213-232**: Validation ensures:
1. All 4 required fields present (with defaults)
2. Each field is converted to string
3. Each field truncated to 500 chars max
4. Returns properly structured map

---

## EVIDENCE CHAIN SUMMARY

### CONFIRMED WITH EVIDENCE

1. **InterpretationLLM exists**: Lines 1-242 in `interpretation_llm.ex`
2. **Uses Anthropic Claude**: Line 19 API URL, Line 21 model name
3. **Controlled by interpret flag**: Controller lines 195, 1366
4. **Returns 4-field map**: Lines 26-31 type definition
5. **Has deterministic fallback**: Lines 234-241
6. **5-second timeout**: Line 23
7. **API key from env/config**: Lines 74-76

### NOT FOUND IN CODEBASE

1. Feature flags for `interpretation_enabled` or `llm_enabled` - uses query param instead
2. Any PostgreSQL storage of interpretations
3. Any caching mechanism for LLM responses
4. Rate limiting implementation (beyond single timeout)
5. Cost tracking for interpretation API calls

### POTENTIAL ISSUES FOUND

1. **Response Formatter** (Line 319-330): `format_interpretation_string` converts map to string
   - This could break contract if not handled properly upstream

2. **Multiple LLM Integrations**:
   - InterpretationLLM uses `ANTHROPIC_API_KEY`
   - ClaudeIntegration uses `CLAUDE_API_KEY`
   - Different purposes but potential confusion

3. **No Retry Logic**: Line 159 shows no retry mechanism (single attempt only)

---

## FINDINGS REQUIRING FURTHER INVESTIGATION

### 1. Contract Compliance Gap

**Issue**: Response formatter has `format_interpretation_string` (lines 323-330) that converts the proper map structure to a string. Need to verify:
- When this conversion happens
- If it affects API responses
- How golden.json maintains the map structure

### 2. Environment Variable Confusion

**Multiple API Keys**:
- `ANTHROPIC_API_KEY` - Used by InterpretationLLM
- `CLAUDE_API_KEY` - Used by ClaudeIntegration
- `OPENAI_API_KEY` - Used by vision providers only

**Recommendation**: Standardize on single env var name

### 3. Determinism Characteristics

**Non-Deterministic Elements**:
- Line 146: `temperature: 0.3` (low but not zero)
- Prompt includes dynamic analysis data (lines 106-116)
- No caching means repeated calls may differ

### 4. Error Handling Path

**Lines 266-276** in response_formatter.ex:
- Adds warning to response on LLM failure
- Falls back to template interpretation
- Warning includes formatted error reason

**Verification Needed**: Does the warning appear in production logs?

### 5. Test Coverage

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/test/sparkline/analysis/interpretation_llm_test.exs`
- Lines 6-22: Tests API key missing scenario
- Lines 24-28: Tests invalid input
- Lines 44-75: Integration test (skipped by default)

**Gap**: No tests for timeout, API errors, or fallback behavior

---

## RECOMMENDATIONS

1. **Verify Contract Compliance**: Check if `format_interpretation_string` is actually used in the response path
2. **Standardize Environment Variables**: Use consistent naming for API keys
3. **Add Caching**: Implement caching for identical inputs to improve determinism
4. **Enhance Testing**: Add tests for timeout and error scenarios
5. **Document Cost**: Track API usage and costs per interpretation

---

**Audit Complete**: 2026-01-17
**All claims backed by file:line evidence or marked "NOT FOUND IN CODEBASE"**