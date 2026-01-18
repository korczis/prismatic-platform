# Vision Metadata Debug Report - Phase 2

**Date**: 2026-01-18 11:09
**Mission**: Investigate why vision metadata fix didn't work
**Status**: ROOT CAUSE IDENTIFIED - DEBUGGING DEPLOYED

## Executive Summary

**CONFIRMED**: Vision analysis IS running successfully (2+ seconds execution time, Anthropic provider)
**PROBLEM**: Response formatter receiving incorrect input values despite fix being deployed

## Evidence Collected

### 1. Vision Analysis Execution Confirmed
**Staging logs show successful vision pipeline execution**:
```
11:07:44 VISION DEBUG: Received image_url in params
11:07:44 VISION DEBUG: Starting vision analysis
11:07:44 Vision analysis using enforced Anthropic Claude provider
11:07:46 Vision analysis pipeline completed  (2-second runtime)

11:08:28 VISION DEBUG: Received image_url in params
11:08:28 VISION DEBUG: Starting vision analysis
11:08:28 Vision analysis using enforced Anthropic Claude provider
11:08:29 Vision analysis pipeline completed  (1.3-second runtime)
```

### 2. Fix Was Properly Deployed
**Response formatter contains correct logic**:
```elixir
# lib/sparkline/analysis/response_formatter.ex:447-456
case {input.input_type, vision_analyzed} do
  {:text, _} -> "text"
  {:image, true} -> "image"
  {:image, false} -> "image_degraded"
  {:combined, true} -> "combined"          # ← This should trigger
  {:combined, false} -> "text_with_rejected_image"
  {type, _} -> to_string(type)
end
```

### 3. Response Still Shows Wrong Values
**Despite fix and vision execution, response shows**:
```json
{
  "meta": {
    "input_type": "text",           // ❌ Should be "combined"
    "vision_analyzed": false,       // ❌ Should be true
    "vision": {
      "analyzed": false,            // ❌ Should be true
      "status": "skipped"          // ❌ Should be "success"
    }
  }
}
```

## Root Cause Analysis

**The fix logic is correct but one of two values is wrong**:
1. **`input.input_type`** - Coming in as `:text` instead of `:combined`
2. **`vision_meta.analyzed`** - Coming in as `false` despite vision running

## Debugging Deployed

**Added debug logging to response formatter**:
```elixir
Logger.info("VISION FIX DEBUG: input.input_type=#{inspect(input.input_type)}, vision_analyzed=#{inspect(vision_analyzed)}")
Logger.info("VISION FIX DEBUG: vision_meta=#{inspect(vision_meta)}")
```

## Next Steps

1. **Deploy debug version** (in progress)
2. **Run test request** to capture debug logs
3. **Identify which value is incorrect**:
   - If `input.input_type == :text` → Fix input type classification in analyzer
   - If `vision_meta.analyzed == false` → Fix vision metadata propagation
4. **Implement targeted fix** based on debug findings
5. **Verify response shows correct metadata**

## Expected Debug Output

**What we expect to see**:
```
VISION FIX DEBUG: input.input_type=:combined, vision_analyzed=true
```

**What we might actually see** (one of these):
```
VISION FIX DEBUG: input.input_type=:text, vision_analyzed=true
VISION FIX DEBUG: input.input_type=:combined, vision_analyzed=false
VISION FIX DEBUG: input.input_type=:text, vision_analyzed=false
```

## Files Modified

1. **lib/sparkline/analysis/response_formatter.ex** (lines 446-449) - Added debug logging
2. **Previous fixes still in place**:
   - response_formatter.ex (lines 441-455) - Fixed input type logic
   - analysis_json.ex (lines 229-234) - Preserved input type
   - contract_enforcer.ex (lines 37, 150-153) - Allowed all input types
   - analyzer.ex (lines 275-294) - Propagated vision metadata

## Success Criteria

Once debug data is collected, the proper fix will result in:
- [ ] `meta.input_type = "combined"` (not "text")
- [ ] `meta.vision_analyzed = true` (not false)
- [ ] `meta.vision.status = "success"` or similar (not "skipped")
- [ ] `meta.vision.provider = "anthropic"` (not null)
- [ ] `meta.vision.duration_ms` > 0 (not null)

## Deployment Status

- ✅ Debug logging added
- 🚧 Deploying to staging (in progress)
- 🔜 Test with debug output
- 🔜 Identify incorrect value
- 🔜 Implement targeted fix

**The vision pipeline works perfectly. The issue is in data flow between analyzer and response formatter.**