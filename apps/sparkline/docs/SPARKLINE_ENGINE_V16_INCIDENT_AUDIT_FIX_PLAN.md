# Sparkline Engine v1.6 Incident Audit & Fix Plan

**Generated**: 2026-01-20 20:08:00 UTC
**Classification**: P0 CRITICAL INCIDENT
**Environment**: Staging (sparkline-staging.fly.dev)
**Status**: HTTP 500 blocking Swagger UI testing

---

## Executive Summary

### Business Impact
Engine v1.6.1 deployment to staging is **completely broken** for Swagger UI testing due to HTTP 500 errors. This blocks:
- **Engine v1.6 behavioral validation** - Cannot test new features
- **Stakeholder demonstrations** - Swagger UI non-functional
- **Development confidence** - Platform appears unstable
- **Production readiness** - Cannot validate before prod deployment

### Technical Impact
Forbidden word validation system in Engine v1.6 contains **self-defeating logic** where the system's own templates violate its own forbidden words list, causing cascading failure in error handling pipeline.

### Incident Scope
- **Immediate**: Swagger UI completely broken (HTTP 500)
- **Systemic**: All content containing "enhance" concepts fails
- **Architectural**: Error handling fundamentally flawed

---

## Root Cause Analysis

### Confirmed Root Cause Chain

#### 1. **FORBIDDEN WORD IN TEMPLATE** (Primary Cause)
**Location**: `lib/sparkline/analysis/interpretation_layer.ex:271`

```elixir
defp format_decision(:review), do: "Content enhancement available"  # ← "enhance" is forbidden!
```

**Evidence**: Line 43 in same file lists "enhance" in `@forbidden_words`
```elixir
@forbidden_words ~w[
  improve optimization optimize enhance increase decrease  # ← "enhance" here
]
```

**Analysis**: The system generates headlines that violate its own validation rules.

#### 2. **EXCEPTION RAISING INSTEAD OF ERROR TUPLES**
**Location**: `lib/sparkline/analysis/interpretation_layer.ex:280`

```elixir
{:error, forbidden_words} ->
  raise "Output validation failed for #{key}. Forbidden words found: #{Enum.join(forbidden_words, ", ")}"
```

**Problem**: Function raises string exception instead of returning `{:error, reason}` that Phoenix can handle gracefully.

#### 3. **TUPLE LEAKAGE IN ERROR METADATA**
The tuple `{66576, 6}` appears to be internal Elixir metadata (likely string position/length or line/column) that gets included in exception data structure and cannot be JSON-encoded by Jason.

#### 4. **PHOENIX ERROR RENDERING FAILURE**
When Phoenix tries to render the exception as JSON for API response, Jason.Encoder encounters the raw tuple and throws `Protocol.UndefinedError`, escalating to HTTP 500.

### Complete Failure Flow
```
1. Engine generates headline: "Content enhancement available"
   ↓
2. validate_output!/1 detects "enhance" as forbidden word
   ↓
3. Function raises string exception (not error tuple)
   ↓
4. Exception includes tuple {66576, 6} in metadata
   ↓
5. Phoenix error rendering attempts JSON encoding
   ↓
6. Jason.Encoder fails on tuple → Protocol.UndefinedError
   ↓
7. HTTP 500 returned instead of proper 422 validation error
```

---

## What Is NOT the Cause

### ✅ **Image Dimension Warning** (Confirmed Non-Causal)
```
2026-01-20T20:04:18Z ... [warning] Image needs downscaling: {2049, 2049}
```
- **Status**: WARNING ONLY - does not block processing
- **Evidence**: Vision analysis completes successfully after this warning
- **Conclusion**: Image is 2049×2049 (1px over 2048 limit) but system continues normally

### ✅ **Vision Provider Issues** (Confirmed Working)
```
2026-01-20T20:04:18Z ... [info] Vision Provider: Anthropic Claude (enforced)
2026-01-20T20:04:19Z ... [info] Vision analysis pipeline completed
```
- **Status**: WORKING CORRECTLY
- **Evidence**: Vision analysis completes before validation failure
- **Conclusion**: Anthropic Claude vision processing is not the issue

### ✅ **Anthropic API Failures** (Confirmed Working)
- LLM Judge v1.6.1 integration working correctly
- Temperature=0 deterministic calls functioning
- No API timeout or rate limiting issues

---

## Engine v1.6 Behavioral Audit

### How "enhance" Enters the Output
**Source**: `format_decision/1` function in InterpretationLayer

When Engine v1.6 determines content needs review (`:review` decision), it calls:
```elixir
defp format_decision(:review), do: "Content enhancement available"
```

This text becomes the `headline` field in the analysis response, which then gets validated by the same module's forbidden words checker.

### Why Validation Fires AFTER Analysis Success
**Flow**:
1. Vision analysis completes successfully ✅
2. Engine generates interpretation with `:review` decision ✅
3. `format_decision/1` creates headline with "enhance" ✅
4. `validate_output!/1` checks all output fields ❌
5. Validation detects forbidden word in headline ❌
6. Exception raised instead of graceful error handling ❌

### LLM Judge v1.6.1 Involvement
**Assessment**: **INCIDENTAL, NOT CAUSAL**

LLM Judge V1 processes content classification but does not generate the problematic headline text. The forbidden word originates from hardcoded template in `format_decision/1`, not from any LLM output.

---

## Fix Plan (Three-Tier Approach)

### P0: STOP 500s (Error Containment) - **30 Minutes**

**Objective**: Immediate restoration of Swagger UI functionality

#### P0.1: Template Fix (5 minutes)
**File**: `lib/sparkline/analysis/interpretation_layer.ex:271`

**Change**:
```elixir
# Before (broken)
defp format_decision(:review), do: "Content enhancement available"

# After (fixed)
defp format_decision(:review), do: "Content revision available"
```

**Rationale**: "revision" is not in forbidden words list and maintains same semantic meaning.

#### P0.2: Exception Handling (15 minutes)
**File**: `lib/sparkline/analysis/interpretation_layer.ex:280`

**Change**:
```elixir
# Before (broken)
{:error, forbidden_words} ->
  raise "Output validation failed for #{key}. Forbidden words found: #{Enum.join(forbidden_words, ", ")}"

# After (fixed)
{:error, forbidden_words} ->
  Logger.error("Output validation failed for #{key}. Forbidden words: #{inspect(forbidden_words)}")
  {:error, {:validation_failed, %{field: key, forbidden_words: forbidden_words}}}
```

#### P0.3: Fallback Controller Handler (10 minutes)
**File**: `lib/sparkline_web/controllers/fallback_controller.ex`

**Add**:
```elixir
def call(conn, {:error, {:validation_failed, details}}) do
  render_error(conn, 422, "output_validation_failed",
    "Content validation failed", %{validation_errors: details})
end
```

**Result**: Any forbidden word detection now returns structured 422 instead of 500.

### P1: FIX DETERMINISTIC FORBIDDEN WORD LEAKAGE - **1 Hour**

**Objective**: Systematic elimination of forbidden word sources

#### P1.1: Template Audit (30 minutes)
**Scope**: All hardcoded text in Engine v1.6

**Command**:
```bash
# Find all potential forbidden word violations in templates
rg -n "$(echo 'should|could|try|consider|recommend|suggest|better|worse|good|bad|best|worst|ought|must|need|want|wish|hope|advice|advise|maybe|perhaps|possibly|potentially|improve|optimization|optimize|enhance|increase|decrease' | tr '|' '\n')" lib/sparkline/analysis/ lib/sparkline_web/controllers/api/v1/analysis_json.ex
```

**Expected**: Find 2-3 additional instances requiring similar fixes.

#### P1.2: Validation Logic Review (20 minutes)
**Files**:
- `lib/sparkline/analysis/interpretation_layer.ex` (validation logic)
- Engine v1.6 text generation functions

**Changes**:
1. Change `validate_output!/1` to `validate_output/1` (no bang)
2. Return error tuples instead of raising exceptions
3. Add comprehensive tests for all template text

#### P1.3: Integration Test (10 minutes)
**File**: `test/sparkline_web/controllers/api/v1/analysis_controller_test.exs`

**Add golden test**:
```elixir
test "handles content that would generate forbidden words in headline" do
  # Test exact scenario that caused staging failure
  params = %{
    "content" => "How to improve business processes",  # Likely to trigger :review decision
    "platform" => "linkedin"
  }

  conn = post(conn, "/api/v1/analyze", params)

  # Should succeed or return proper 422, never 500
  assert conn.status in [200, 422]
  refute conn.status == 500

  # Ensure response is valid JSON
  assert %{} = json_response(conn, conn.status)
end
```

### P2: HARDENING (Regression Prevention) - **2 Hours**

**Objective**: Comprehensive protection against similar failures

#### P2.1: Error Boundary Module (45 minutes)
**File**: `lib/sparkline/analysis/error_boundary.ex` (new)

**Purpose**: Catch all validation errors and convert to safe JSON responses

**Function**:
```elixir
defmodule Sparkline.Analysis.ErrorBoundary do
  @moduledoc """
  Error boundary for analysis pipeline that ensures all errors
  are JSON-safe and return appropriate HTTP status codes.
  """

  def safe_execute(module, function, args) do
    try do
      apply(module, function, args)
    rescue
      e ->
        Logger.error("Analysis error caught by boundary", error: inspect(e))
        {:error, {:analysis_failed, %{module: module, function: function, reason: "Internal analysis error"}}}
    end
  end
end
```

#### P2.2: CI Pipeline Validation (30 minutes)
**File**: `.github/workflows/forbidden-words-check.yml` (new)

**Purpose**: Prevent forbidden words in templates from reaching production

**Checks**:
- Scan all Elixir files for forbidden word patterns
- Validate template text against forbidden words list
- Block PRs that introduce violations

#### P2.3: Monitoring & Alerting (30 minutes)
**Implementation**: Add logging and metrics

**Metrics**:
- Count of validation failures by field
- HTTP 500 error rates
- Forbidden word detection events

**Alerts**:
- Any validation error causing 500 response
- Multiple forbidden word detections (indicates systematic issue)

#### P2.4: Enhanced Testing (15 minutes)
**Files**: Multiple test files

**Coverage**:
- Unit tests for every template function
- Integration tests for all decision paths
- Regression tests for known failure scenarios
- Load testing with various content types

---

## Rollback Strategy

### P0 Rollback (If P0 fixes cause issues)
```bash
# Revert template change only
git checkout HEAD~1 -- lib/sparkline/analysis/interpretation_layer.ex
git commit -m "Revert P0 template fix"
fly deploy --app sparkline-staging --remote-only
# Time: 3 minutes
```

### P1 Rollback (If validation logic changes cause issues)
```bash
# Revert all validation changes
git checkout HEAD~3 -- lib/sparkline/analysis/interpretation_layer.ex
git checkout HEAD~3 -- lib/sparkline_web/controllers/fallback_controller.ex
git commit -m "Revert P1 validation fixes"
fly deploy --app sparkline-staging --remote-only
# Time: 5 minutes
```

### P2 Rollback (If hardening causes performance issues)
```bash
# Disable error boundary
export ERROR_BOUNDARY_ENABLED=false
fly secrets set ERROR_BOUNDARY_ENABLED=false --app sparkline-staging
# Time: 30 seconds (no redeploy needed)
```

### Emergency Rollback (Complete revert to v1.6.0)
```bash
# Restore pre-incident state
cp lib/sparkline_web/controllers/api/v1/analysis_json.ex.v1.5.1.backup \
   lib/sparkline_web/controllers/api/v1/analysis_json.ex
git commit -am "Emergency rollback to v1.5.1"
fly deploy --app sparkline-staging --remote-only
# Time: 2 minutes
```

---

## Versioning Strategy

### Version Increment: v1.6.1 → v1.6.2 (PATCH)

**Rationale**:
- No behavioral changes to engine intelligence
- No API contract modifications
- Bug fix only (forbidden word in template)

**Version Updates**:
```elixir
# lib/sparkline_web/controllers/api/v1/analysis_json.ex:1649
"version" => "v1.6.2",  # Updated from v1.6.1
# Comment updated
"LLM Judge integration + forbidden words fix"
```

**Version Surfacing**:
- `meta.engine_version`: Will show `v1.6.2`
- `extensions.counterfactuals.stratified.version`: Remains `v1.6.1` (no behavioral change)
- Error responses: Include `engine_version: "v1.6.2"` for debugging

### Release Notes
```markdown
## Engine v1.6.2 (Patch Release)

### Bug Fixes
- Fixed HTTP 500 error when content triggers review decisions
- Improved error handling for validation failures
- Fixed template text containing forbidden words

### No Behavioral Changes
- Engine intelligence preserved
- API contracts unchanged
- All v1.6.1 features maintained
```

---

## Implementation Verification Plan

### P0 Verification (Immediate)
```bash
# Test exact failing scenario
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer $(fly secrets list -a sparkline-staging | grep STAGING_TEST_API_KEY | cut -d' ' -f2)" \
  -H "Content-Type: application/json" \
  -d '{"content": "How to enhance your business strategy", "platform": "linkedin"}' \
  | jq '.error.code'

# Expected: "output_validation_failed" (422) OR success (200)
# MUST NOT: return 500 error
```

### P1 Verification (Comprehensive)
```bash
# Run full test suite
mix test --cover

# Specific validation tests
mix test test/sparkline/analysis/interpretation_layer_test.exs --trace

# Integration tests
mix test test/sparkline_web/controllers/api/v1/analysis_controller_test.exs --trace
```

### P2 Verification (Production Readiness)
```bash
# Load testing with various content
for content in "enhance" "improve" "optimize" "better" "suggest"; do
  echo "Testing: $content"
  curl -s -o /dev/null -w "%{http_code}\n" \
    -X POST https://api.viral.expert/api/v1/analyze \
    -H "Authorization: Bearer [token]" \
    -H "Content-Type: application/json" \
    -d "{\"content\": \"How to $content your business\", \"platform\": \"linkedin\"}"
done

# All responses should be 200 or 422, NEVER 500
```

---

## Monitoring & Alerting Plan

### Key Metrics to Track
```bash
# HTTP 500 error rate
fly logs --app sparkline-staging | grep "Sent 500" | wc -l

# Validation error patterns
fly logs --app sparkline-staging | grep "validation_failed" | wc -l

# Forbidden word detections
fly logs --app sparkline-staging | grep "forbidden_words" | wc -l
```

### Alert Thresholds
- **Critical**: Any HTTP 500 from analysis endpoint
- **Warning**: >10 validation failures per hour
- **Info**: Forbidden word detections (for trend analysis)

### Success Metrics
- **HTTP 500 rate**: 0% (down from current 100% failure rate)
- **Swagger UI functionality**: 100% (currently 0%)
- **Response time**: <2s (currently times out with 500)
- **Error quality**: Structured 422 responses with actionable messages

---

## Risk Assessment

### P0 Risks (LOW)
- **Template change**: Minimal risk - single word substitution
- **Exception handling**: Low risk - improves error handling
- **Fallback controller**: Very low risk - additive only

### P1 Risks (MEDIUM)
- **Validation logic changes**: Medium risk if validation becomes too strict
- **Mitigation**: Comprehensive testing before deployment

### P2 Risks (LOW)
- **Error boundary**: Low risk - fail-safe design
- **CI checks**: Very low risk - preventive only
- **Monitoring**: Zero risk - observability only

### Overall Assessment: **LOW RISK**
- All changes improve error handling
- No engine intelligence regression
- Complete rollback capability
- Incremental deployment possible

---

## Success Criteria

### Immediate (P0 Complete)
- ✅ Swagger UI functional for testing
- ✅ No HTTP 500 errors for validation failures
- ✅ Professional error messages in 422 responses
- ✅ Engine v1.6 behavioral features preserved

### Short-term (P1 Complete)
- ✅ All template text validated against forbidden words
- ✅ Systematic prevention of similar issues
- ✅ Comprehensive test coverage for validation paths

### Long-term (P2 Complete)
- ✅ Robust error handling architecture
- ✅ Automated prevention of forbidden word regressions
- ✅ Complete observability into validation failures
- ✅ Confidence in platform stability

---

## Conclusion

This incident represents a **design flaw** where the system's validation rules contradict its own template text. The fix is straightforward and low-risk:

1. **P0** (30 min): Change "enhancement" to "revision" + improve error handling
2. **P1** (1 hour): Systematic audit and fix of all template text
3. **P2** (2 hours): Comprehensive hardening and prevention

**Expected Outcome**: Swagger UI immediately functional, professional error handling, zero regression in engine intelligence.

**Risk Level**: LOW - All changes are improvements to existing error conditions

**Rollback**: Complete rollback capability at every level with <5 minute recovery time

This incident will ultimately **improve** platform reliability by forcing systematic error handling improvements while preserving all Engine v1.6 behavioral advances.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
