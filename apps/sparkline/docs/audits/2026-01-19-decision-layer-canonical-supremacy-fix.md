# Decision Layer Canonical Supremacy Fix - Audit Report

**Date**: 2026-01-19
**Priority**: CRITICAL
**Status**: DEPLOYED TO STAGING

## Executive Summary

Critical fix implemented to enforce canonical decision supremacy in DecisionLayerV2. The decision layer can no longer contradict the canonical `analysis.decision` by outputting "safe_to_post" when the canonical decision is "do_not_post".

## Root Cause Analysis

### The Problem

**File**: `lib/sparkline/analysis/decision_layer_v2.ex` (lines 365-397)
**Issue**: Independent decision logic that ignored canonical decision

DecisionLayerV2's `determine_engagement_confidence` function made decisions based solely on engagement metrics without considering the canonical `analysis.decision`. This led to contradictions where:
- Canonical: `"do_not_post"` (due to low quality)
- Decision Layer: `"safe_to_post"` (due to moderate engagement metrics)

### Data Flow Issue

**File**: `lib/sparkline/analysis/response_formatter.ex` (line 805)
**Issue**: Passing wrong data to DecisionLayerV2

ResponseFormatter was passing raw `analysis_result` to DecisionLayerV2.interpret(), which didn't contain the canonical decision. The canonical decision was computed in ResponseFormatter but never passed to DecisionLayerV2.

## Implementation Details

### 1. Response Flow Fix

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Lines Modified**: 47-75, 786-819

Changed the flow to:
1. Build formatted response WITH canonical decision first
2. Pass formatted response (containing canonical) to DecisionLayerV2
3. DecisionLayerV2 now receives full context

```elixir
# OLD: Passed raw analysis_result
decision_layer_data = DecisionLayerV2.interpret(analysis_result)

# NEW: Passes formatted_response with canonical decision
decision_layer_data = DecisionLayerV2.interpret(formatted_response)
```

### 2. Canonical Supremacy Enforcement

**File**: `lib/sparkline/analysis/decision_layer_v2.ex`
**Lines Modified**: 89-109, 369-432, 495-532, 534-561

Implemented canonical decision gate:

```elixir
# CANONICAL SUPREMACY GATE
decision = case canonical_decision do
  "do_not_post" ->
    # NEVER say "safe" when canonical says "do not post"
    case raw_decision do
      "high_engagement_potential" -> "engagement_blocked_by_quality"
      "safe_to_post" -> "not_recommended"
      "safe_but_weak_signal" -> "not_recommended"
    end

  "revise_content" ->
    # Be cautious when canonical says revise
    case raw_decision do
      "high_engagement_potential" -> "high_potential_needs_revision"
      "safe_to_post" -> "revision_recommended"
      _ -> raw_decision
    end

  _ ->
    # "post" or nil - use raw decision
    raw_decision
end
```

### 3. New Decision Types

Added new engagement decision types that respect canonical authority:
- `"not_recommended"` - When canonical blocks posting
- `"engagement_blocked_by_quality"` - High engagement but quality issues
- `"high_potential_needs_revision"` - High engagement needs revision
- `"revision_recommended"` - Baseline engagement needs revision

### 4. Invariant Documentation

Added to all responses:
```json
{
  "canonical_decision": "do_not_post",
  "authority": "interpretation_only",
  "invariants": ["canonical_supremacy_enforced"]
}
```

### 5. Unified Label Mapping

**New File**: `lib/sparkline/analysis/engagement_labels.ex`

Created single source of truth for engagement labels:
- < 0.35: MINIMAL
- 0.35-0.45: LOW
- 0.45-0.55: BASELINE
- 0.55-0.65: MODERATE
- >= 0.65: HIGH

## Test Coverage

**File**: `test/sparkline/analysis/canonical_supremacy_test.exs`

Comprehensive test suite verifying:
1. ✅ `do_not_post` canonical prevents `safe_to_post` engagement
2. ✅ `revise_content` produces cautious engagement decisions
3. ✅ `post` allows positive engagement decisions
4. ✅ Invariants are documented in response
5. ✅ Label consistency around thresholds
6. ✅ Handles nil canonical gracefully

Test Results:
```
6 tests, 0 failures
```

## Deployment Status

### Staging (DEPLOYED)
- **App**: sparkline-staging
- **Version**: deployment-01KFBT3B7JZFP80DBWF9TMFVM0
- **URL**: https://sparkline-staging.fly.dev
- **Status**: ✅ Deployed successfully at 2026-01-19

### Production (PENDING)
- Awaiting staging validation
- Recommended deployment after 24-hour staging soak

## Invariants Enforced

1. **Canonical Supremacy**: Decision layer MUST respect canonical decision
2. **No Safe When Blocked**: Never output "safe_to_post" when canonical is "do_not_post"
3. **Cautious on Revision**: Use cautious language when canonical is "revise_content"
4. **Authority Declaration**: Always declare "interpretation_only" authority
5. **Invariant Documentation**: Always include "canonical_supremacy_enforced" in invariants

## Files Modified

1. `lib/sparkline/analysis/decision_layer_v2.ex` - Core enforcement logic
2. `lib/sparkline/analysis/response_formatter.ex` - Data flow fix
3. `lib/sparkline/analysis/engagement_labels.ex` - Unified label mapping (NEW)
4. `test/sparkline/analysis/canonical_supremacy_test.exs` - Test coverage (NEW)
5. `lib/sparkline_web/controllers/api/v1/auth_controller.ex` - Function ordering fix

## Example: Before vs After

### Before (CONTRADICTION)
```json
{
  "analysis": {
    "decision": "do_not_post",
    "confidence": 0.3
  },
  "extensions": {
    "decision_layer": {
      "engagement_decision": "safe_to_post",
      "engagement_confidence": {
        "posting_recommendation": "Safe to post - baseline engagement expected"
      }
    }
  }
}
```

### After (CONSISTENT)
```json
{
  "analysis": {
    "decision": "do_not_post",
    "confidence": 0.3
  },
  "extensions": {
    "decision_layer": {
      "engagement_decision": "not_recommended",
      "engagement_confidence": {
        "canonical_decision": "do_not_post",
        "posting_recommendation": "Not recommended for posting - content does not meet quality standards",
        "authority": "interpretation_only",
        "invariants": ["canonical_supremacy_enforced"]
      }
    }
  }
}
```

## Validation Commands

```bash
# Run tests locally
mix test test/sparkline/analysis/canonical_supremacy_test.exs

# Test on staging (requires JWT token)
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content":"Buy now!!! Amazing offer!!!","platform":"x"}'
```

## Risk Assessment

- **Risk Level**: LOW
- **Breaking Changes**: None (additive only)
- **Backward Compatibility**: ✅ Maintained
- **Performance Impact**: Negligible
- **Memory Impact**: Negligible

## Recommendations

1. **Monitor** decision_layer responses for 24 hours on staging
2. **Validate** with real user content samples
3. **Deploy** to production after staging validation
4. **Document** new decision types in public API documentation

## Conclusion

The canonical supremacy invariant is now enforced. DecisionLayerV2 can no longer contradict the canonical decision, ensuring consistent and trustworthy responses. The fix is backward compatible and adds valuable invariant documentation to all responses.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
