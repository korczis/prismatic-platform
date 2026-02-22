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

## TASK 3 - PROPOSED CLEAN LLM DESIGN

### Design Principles

Based on evidence from `lib/sparkline/analysis/interpretation_llm.ex`:
- **Read-only post-processing** (Lines 5-6: "optional post-processing")
- **Non-blocking operation** (Line 7: "non-blocking and gracefully degrade")
- **Deterministic fallback** (Lines 234-241: hardcoded fallback values)
- **Strict timeout enforcement** (Line 23: 5000ms timeout)

### Clean Architecture Proposal

```
┌─────────────────────────────────────────────────────────────┐
│                     ENGINE OUTPUTS (IMMUTABLE)              │
│  decision, confidence, score, counterfactuals, diagnostics  │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                    RESPONSE FORMATTER                       │
│  Lines 243-285 in response_formatter.ex                     │
│  - Checks interpret flag (Line 248)                         │
│  - Builds core_analysis map (Lines 250-260)                 │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                  INTERPRETATION LLM                         │
│  Lines 46-68 in interpretation_llm.ex                       │
│  - Validates API key (Lines 49-53)                          │
│  - Builds prompt (Line 56)                                  │
│  - Makes API call with timeout (Lines 59-66)               │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                    VALIDATION LAYER                         │
│  Lines 212-232 in interpretation_llm.ex                     │
│  - Ensures 4 required fields (Lines 214-219)                │
│  - Type enforcement (Line 225: to_string)                   │
│  - Length limits (Line 225: max 500 chars)                 │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                 FALLBACK MECHANISM                          │
│  Lines 234-241 in interpretation_llm.ex                     │
│  - Returns hardcoded interpretation map                     │
│  - Always produces valid 4-field structure                 │
└─────────────────────────────────────────────────────────────┘
```

### Strict Guardrails

**Based on existing implementation evidence**:

1. **Input Validation** (Lines 78-116 in interpretation_llm.ex):
   - Extract only existing fields from engine response
   - Use Map.get with defaults for safety
   - Never introduce new data not in engine output

2. **Prompt Engineering** (Lines 98-127):
   - "Do NOT provide advice" (Line 102)
   - "Do NOT introduce new information" (Line 103)
   - "Ground all statements in provided data" (Line 104)

3. **Output Validation** (Lines 212-232):
   - Required fields with defaults if missing
   - String type coercion (Line 225)
   - 500 character truncation per field

4. **Timeout Protection** (Line 162):
   - Single HTTP call with 5-second timeout
   - No retries (evidence: no retry logic found)

### Data Flow Specification

```elixir
# 1. Engine Output (IMMUTABLE)
engine_response = %{
  decision: "post",           # From engine
  confidence: 0.85,          # From engine
  score: 87.5,              # From engine
  counterfactuals: [...],   # From engine
  diagnostics: %{...}       # From engine
}

# 2. Core Analysis Extraction (Lines 250-260 response_formatter.ex)
core_analysis = %{
  decision: engine_response.decision,
  confidence: engine_response.confidence,
  score: calculated_score,
  platform_intelligence: existing_data,
  counterfactuals: existing_list,
  diagnostics: existing_diagnostics
}

# 3. LLM Processing (IF interpret=true AND API key exists)
{:ok, interpretation} OR {:error, reason}

# 4. Validation ensures EXACT contract (Lines 214-219)
%{
  headline: String.t(),          # max 500 chars
  what_is_happening: String.t(), # max 500 chars
  why_this_limits: String.t(),   # max 500 chars
  summary: String.t()            # max 500 chars
}

# 5. Fallback on ANY error (Lines 234-241)
%{
  headline: "Analysis complete",
  what_is_happening: "Content analysis completed",
  why_this_limits: "Engagement analysis available in counterfactuals",
  summary: "Analysis completed successfully"
}
```

---

## TASK 4 - RISKS & SAFETY ANALYSIS

### Performance Risks

1. **API Latency** (Lines 159-162 interpretation_llm.ex)
   - **Risk**: Claude API may take up to 5 seconds
   - **Mitigation**: Strict 5000ms timeout (Line 23)
   - **Evidence**: `receive_timeout: @timeout_ms` (Line 162)

2. **Timeout Handling** (Lines 171-173)
   - **Risk**: Request may timeout, blocking response
   - **Mitigation**: Returns {:error, :timeout} immediately
   - **Evidence**: Pattern match on `Mint.TransportError{reason: :timeout}`

### Quality Risks

1. **LLM Hallucination** (Lines 98-105 prompt)
   - **Risk**: LLM may invent information not in analysis
   - **Mitigation**: Explicit prompt constraints
   - **Evidence**: "Do NOT introduce new information" (Line 103)

2. **Response Inconsistency** (Line 146)
   - **Risk**: temperature=0.3 allows variation
   - **Mitigation**: Low temperature reduces variation
   - **UNMITIGATED**: No caching for identical inputs (NOT FOUND IN CODEBASE)

3. **JSON Extraction Failure** (Lines 200-209)
   - **Risk**: LLM may not return valid JSON
   - **Mitigation**: Regex extraction + full text parsing fallback
   - **Evidence**: Two parsing attempts before fallback

### Security Risks

1. **API Key Exposure** (Lines 74-76)
   - **Risk**: Key in environment variable
   - **Mitigation**: Standard env var practice
   - **Evidence**: System.get_env or Application config

2. **Prompt Injection** (Lines 106-116)
   - **Risk**: Engine data included in prompt
   - **Mitigation**: Jason.encode! sanitizes data
   - **Partial**: No explicit injection detection

3. **Response Injection** (Line 182)
   - **Risk**: Malicious content in LLM response
   - **Mitigation**: JSON parsing + field extraction only
   - **Evidence**: Only extracts specific text field

### Cost Risks

1. **API Usage Costs** (Line 21 model selection)
   - **Risk**: Unbounded API calls cost money
   - **Mitigation**: Using cheapest model (haiku)
   - **UNMITIGATED**: No rate limiting (NOT FOUND IN CODEBASE)
   - **UNMITIGATED**: No cost tracking (NOT FOUND IN CODEBASE)

2. **Token Usage** (Line 144)
   - **Risk**: Large prompts consume tokens
   - **Mitigation**: max_tokens: 300 limit
   - **Evidence**: Small response limit enforced

### Reliability Risks

1. **Service Dependency** (Line 19 API URL)
   - **Risk**: Anthropic API may be down
   - **Mitigation**: Fallback interpretation (Lines 234-241)
   - **Evidence**: Always returns valid response

2. **Missing API Key** (Lines 49-53)
   - **Risk**: Key not configured
   - **Mitigation**: Returns error, triggers fallback
   - **Evidence**: Explicit check with logging

3. **Network Failures** (Lines 174-176)
   - **Risk**: Network issues
   - **Mitigation**: Generic error handler
   - **Evidence**: Catches all errors, returns fallback

### Summary of Unmitigated Risks

1. **No response caching** - Identical inputs may get different interpretations
2. **No rate limiting** - Could exhaust API quota
3. **No cost tracking** - No visibility into interpretation costs
4. **No explicit prompt injection detection** - Relies on JSON encoding only

---

## TASK 5 - MINIMAL REGRESSION TEST PLAN

### Test Scope

Based on existing test file (`test/sparkline/analysis/interpretation_llm_test.exs`) and production code.

### 1. Contract Shape Tests

```elixir
# Verify 4-field structure is ALWAYS returned
describe "contract compliance" do
  test "successful interpretation returns exactly 4 fields" do
    # Mock successful API response
    # Assert keys: headline, what_is_happening, why_this_limits, summary
    # Assert all values are strings
    # Assert max 500 chars per field
  end

  test "fallback interpretation returns exactly 4 fields" do
    # Force fallback (no API key)
    # Assert same 4-field structure
    # Assert deterministic values from Lines 235-240
  end
end
```

### 2. Fallback Behavior Tests

```elixir
describe "fallback scenarios" do
  test "falls back when API key missing" do
    # Already exists: Lines 6-22 in test file
  end

  test "falls back on timeout" do
    # Mock timeout response
    # Assert returns fallback interpretation
    # Assert warning added to response
  end

  test "falls back on API error" do
    # Mock 429/500 status codes
    # Assert returns fallback interpretation
  end

  test "falls back on malformed JSON response" do
    # Mock response with invalid JSON
    # Assert returns fallback interpretation
  end
end
```

### 3. LLM Failure Scenarios

```elixir
describe "error handling" do
  test "handles network failure gracefully" do
    # Mock network error
    # Assert {:error, reason} returned
    # Assert ResponseFormatter uses fallback
  end

  test "handles partial JSON response" do
    # Mock response with only 2 of 4 fields
    # Assert missing fields get defaults (Lines 215-218)
  end

  test "truncates overly long interpretations" do
    # Mock response with 1000+ char fields
    # Assert truncated to 500 chars (Line 225)
  end
end
```

### 4. Integration Points

```elixir
describe "integration with ResponseFormatter" do
  test "interpret=false skips LLM entirely" do
    # Call with interpret: false
    # Assert InterpretationLLM never called
    # Assert template interpretation used
  end

  test "interpret=true with API key uses LLM" do
    # Mock successful LLM call
    # Assert interpretation in response
  end

  test "warnings added on LLM failure" do
    # Force LLM failure
    # Assert warning in response (Lines 269-273)
    # Assert fallback interpretation used
  end
end
```

### 5. Determinism Verification

```elixir
describe "deterministic behavior" do
  test "fallback always returns same values" do
    # Call fallback multiple times
    # Assert identical responses (Lines 235-240)
  end

  test "engine data never mutated" do
    # Pass engine response to interpret
    # Assert original map unchanged
    # Verify read-only operation
  end
end
```

### Test Execution Strategy

1. **Unit Tests**: Run interpretation_llm_test.exs in isolation
2. **Integration Tests**: Test ResponseFormatter → InterpretationLLM flow
3. **Contract Tests**: Verify golden.json contract compliance
4. **Failure Tests**: Force each error path to verify fallbacks

### Critical Assertions

Based on evidence from implementation:
- ALWAYS returns 4-field map (never nil, never different structure)
- ALWAYS completes within 5 seconds (timeout enforced)
- NEVER blocks on missing API key (immediate error)
- NEVER mutates engine response (read-only)
- ALWAYS has fallback values (Lines 234-241)

---

**Audit Complete with All Tasks**: 2026-01-17
**All claims backed by file:line evidence or marked "NOT FOUND IN CODEBASE"**
**Tasks 3-5 based strictly on forensic evidence from Tasks 1-2**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
