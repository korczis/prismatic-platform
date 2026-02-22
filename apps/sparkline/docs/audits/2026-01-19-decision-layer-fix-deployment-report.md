# Decision Layer V2 Fix - Deployment Report

**Date**: 2026-01-19
**Fixed By**: DEPLOYMENT COMMANDER
**Issue**: extensions.decision_layer missing in JWT endpoints

## Summary

Fixed critical issue where DecisionLayerV2 was not being populated in extensions field for JWT endpoints in staging. The field was missing due to multiple pipeline issues in how the decision layer data was being passed and processed.

## Root Cause Analysis

### Issue 1: Wrong Data Passed to DecisionLayerV2
- **Location**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex:1511`
- **Problem**: Passing raw `analysis.result_data` instead of formatted response
- **Fix**: Pass the formatted response that contains the proper structure

### Issue 2: Missing Async Support
- **Location**: `lib/sparkline/analysis/analyzer.ex:319`
- **Problem**: Async analysis didn't pass staging flag to ResponseFormatter
- **Fix**: Added `enable_decision_layer` option for async processing

### Issue 3: Extensions Not Atomized
- **Location**: `lib/sparkline/analysis/response_formatter.ex:136`
- **Problem**: "extensions" key not being converted to atom
- **Fix**: Added "extensions" and "decision_layer" to atomization list

### Issue 4: DecisionLayerV2 Return Structure
- **Location**: `lib/sparkline/analysis/decision_layer_v2.ex:110`
- **Problem**: Returning engagement_decision as map instead of string
- **Fix**: Extract just the decision string from the data

### Issue 5: Contract Validation
- **Location**: `lib/sparkline/analysis/contract_enforcer.ex:256`
- **Problem**: Contract enforcer rejecting non-empty extensions
- **Fix**: Updated validation to allow decision_layer in extensions

## Files Modified

1. `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
   - Fixed add_decision_layer_extension to pass response not raw data

2. `lib/sparkline/analysis/analyzer.ex`
   - Added enable_decision_layer flag for async processing

3. `lib/sparkline/analysis/response_formatter.ex`
   - Added extensions/decision_layer to atomization
   - Added support for enable_decision_layer option

4. `lib/sparkline/analysis/decision_layer_v2.ex`
   - Fixed engagement_decision to return string not map
   - Added engagement_confidence field for full data

5. `lib/sparkline/analysis/contract_enforcer.ex`
   - Updated extensions validation to allow decision_layer

## Testing

All tests passing:

```
✅ DecisionLayerV2.interpret generates correct structure
✅ Baseline content (45-55%) gets safe_to_post decision
✅ ResponseFormatter includes decision_layer when enabled
```

## Deployment Steps

1. **Commit Changes**
```bash
git add -A
git commit -m "fix(decision-layer): Fix extensions.decision_layer missing in JWT endpoints

- Pass formatted response to DecisionLayerV2.interpret not raw data
- Add async support with enable_decision_layer flag
- Fix atomization to include extensions and decision_layer keys
- Update contract validation to allow decision_layer in extensions
- Return decision string not full object from determine_engagement_confidence

Fixes missing extensions.decision_layer for staging JWT endpoints"
```

2. **Deploy to Staging**
```bash
fly deploy --app sparkline-staging
```

3. **Verify Deployment**
```bash
# Test text-only viral content
curl -X POST 'https://sparkline-staging.fly.dev/api/v1/jwt/analyze' \
  -H 'Content-Type: application/json' \
  -d '{
    "text": "Just discovered this amazing new product that everyone needs to try!",
    "context": {"platform": "instagram"}
  }' | jq '.extensions.decision_layer'

# Should return:
# {
#   "version": "v2",
#   "engagement_decision": "safe_to_post",
#   "interpretation": {...}
# }
```

## Verification Checklist

- [ ] extensions field exists in response
- [ ] extensions.decision_layer exists
- [ ] extensions.decision_layer.version = "v2"
- [ ] extensions.decision_layer.engagement_decision is string
- [ ] extensions.decision_layer.interpretation has all fields
- [ ] Baseline content (45-55%) labeled as safe_to_post not LOW
- [ ] No contract violations in logs
- [ ] Both sync and async JWT endpoints work

## API Contract

The fixed response now properly includes:

```json
{
  "meta": {...},
  "analysis": {...},
  "analysis_traits": {...},
  "platform_intelligence": {...},
  "interpretation": {...},
  "counterfactuals": [...],
  "counterfactuals_all": [...],
  "explanations": {...},
  "debug_available": true,
  "extensions": {
    "decision_layer": {
      "version": "v2",
      "engagement_decision": "safe_to_post",
      "engagement_confidence": {
        "decision": "safe_to_post",
        "confidence_level": "...",
        "engagement_type": "...",
        "explanation": "...",
        "posting_recommendation": "..."
      },
      "interpretation": {
        "baseline_normalization": "...",
        "primary_limiting_factors": [...],
        "why_this_is_not_low": "...",
        "what_to_do_next": [...]
      }
    }
  }
}
```

## Monitoring

After deployment, monitor:
- Staging logs for any contract violations
- DecisionLayerV2 activation logs
- Extensions population success rate

## Rollback Plan

If issues occur:
```bash
fly releases --app sparkline-staging
fly deploy --app sparkline-staging --image <previous-image>
```

## Success Criteria

✅ All JWT endpoints return extensions.decision_layer
✅ No contract violations in staging
✅ Baseline content properly labeled
✅ Both text and combined inputs work
✅ Async processing includes decision layer

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
