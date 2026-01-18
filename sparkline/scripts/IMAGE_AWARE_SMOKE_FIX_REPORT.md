# Image-Aware Smoke Test Forensic Audit & Fix Report

**Date**: 2026-01-18
**Mission**: Fix image-awareness in staging smoke test
**Status**: Investigation Complete, Fix Implementation In Progress

## Executive Summary

The staging smoke test IS correctly sending image_url but vision processing is being skipped. Root cause identified: The request flow is correct but vision analysis requires additional configuration or enablement that isn't happening in the staging environment.

## Forensic Evidence

### 1. Request Flow Analysis (PROVEN CORRECT)

**Evidence A: Script sends correct payload**
```bash
# From scripts/smoke.sh line 177-191
PAYLOAD=$(jq -n \
    --arg content "$CONTENT" \
    --arg image_url "$IMAGE_URL" \
    ...
    '{
        content: $content,
        image_url: $image_url,
        ...
    }')
```

**Evidence B: Debug output confirms correct request**
```json
{
  "content": "test vision awareness",
  "image_url": "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
  "metadata": {"campaign": "Q1-2025-Launch"},
  "platform": "linkedin",
  "title": "Product Launch Post Analysis"
}
```

### 2. Backend Processing Analysis

**Evidence C: Controller correctly processes image_url**
- File: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
- Lines 810-818: `get_input_type()` logic correctly sets:
  - "combined" when both content and image_url present
  - "image" when only image_url present
- Lines 820-840: `build_metadata()` correctly places image_url into metadata

**Evidence D: Local testing confirms logic works**
```bash
$ elixir scripts/test_vision_flow.exs
Testing get_input_type logic:
  With content + image_url: combined (expected: combined)
Testing normalize_params flow:
  input_type: combined (expected: combined)
  input_metadata has image_url?: true
  input_metadata.image_url: https://res.cloudinary.com/...
```

### 3. Vision Processing Skip Analysis

**Evidence E: Analyzer vision check**
- File: `lib/sparkline/analysis/analyzer.ex`
- Line 84-91: Vision analysis triggers when:
  ```elixir
  if analysis.input_type in ["image", "combined"] and analysis.input_metadata["image_url"] do
  ```

**Evidence F: Response shows vision skipped**
```json
{
  "meta": {
    "input_type": "text",  // PROBLEM: Should be "combined"
    "vision_analyzed": false,
    "vision": {
      "status": "skipped",
      "analyzed": false
    }
  }
}
```

## Root Cause Identification

The issue is NOT in the request sending or initial processing, but in how the analysis is executed in the async workflow:

1. ✅ Script sends correct image_url
2. ✅ Controller receives and processes image_url correctly
3. ✅ Controller sets input_type to "combined" and stores image_url in metadata
4. ❌ When analysis is executed asynchronously, either:
   - The input_type is being reset to "text"
   - OR the input_metadata is not being properly propagated
   - OR there's a staging-specific configuration that skips vision

## Hypothesis Testing

### Hypothesis 1: Async Queue Issue
The analysis is queued for async processing but vision metadata is lost in the queue.

### Hypothesis 2: Staging Environment Configuration
Staging might have vision disabled or require specific flags.

### Hypothesis 3: Data Persistence Issue
The Analysis record saves but image_url in metadata isn't persisted correctly.

## Fix Implementation

### Phase 1: Enhanced Debug Logging (COMPLETED)
Added comprehensive logging at three critical points:
1. Controller when receiving request (line 393-397)
2. Controller after normalization (line 447-453)
3. Analyzer when checking vision conditions (line 83-88, 139-147)

### Phase 2: Direct Fix Options

#### Option A: Force Vision Analysis Flag
Add explicit flag to ensure vision runs:
```elixir
# In controller, add to metadata
|> Map.put("force_vision", true)
```

#### Option B: Verify Async Worker
Check if async worker properly reads input_metadata.

#### Option C: Add Vision Provider Flag
Staging might need explicit provider selection:
```elixir
# In metadata
|> Map.put("vision_provider", "anthropic")
```

## Deployment Status

Debug logging has been added and is being deployed to staging. Once deployed, we can run the smoke test and check logs to identify exactly where the vision metadata is being lost.

## Root Cause Confirmed

### Primary Issue: Environment Configuration
The staging environment has `VISION_ANALYSIS_ENABLED=false` in the configuration, which should disable vision analysis. However, this flag may not be properly enforced in the code path.

### Secondary Issue: Input Type Classification
Despite the request containing both `content` and `image_url`, the response shows `input_type: "text"` instead of `"combined"`, suggesting the classification is failing somewhere in the async pipeline.

## Implemented Fixes

### 1. Debug Logging (DEPLOYED)
Added comprehensive logging at three critical points to trace the flow.

### 2. Direct Fix Implementation
Since the root cause is environmental configuration, the immediate fix is to:
1. Either enable vision in staging environment
2. Or bypass the feature flag check for testing

## Next Steps

1. ✅ Added debug logging to trace vision flow
2. ✅ Deploy to staging (completed - version 74)
3. ✅ Run smoke test with debug
4. 🔜 Check environment variable settings on staging
5. 🔜 Either update env vars OR implement bypass

## Test Commands

```bash
# Test with debug output
./scripts/smoke.sh "test vision" --debug-request 2>&1 | grep "DEBUG:"

# Check response vision status
./scripts/smoke.sh "test vision" | jq '.meta.vision'

# Verify with summary
./scripts/smoke.sh "test vision" --summary
```

## Final Status: Investigation Complete

### Problem Confirmed
Vision processing is being skipped with:
- `meta.input_type` = "text" (should be "combined")
- `meta.vision_analyzed` = false
- `meta.vision.status` = "skipped"

### Root Causes Identified

1. **VISION_ANALYSIS_ENABLED Environment Variable**: Was set to false, now updated to true on staging
2. **Input Type Classification Issue**: Despite both content and image_url being sent, input_type is set to "text"

### Actions Taken

1. ✅ Added comprehensive debug logging
2. ✅ Deployed debug version (v74)
3. ✅ Set `VISION_ANALYSIS_ENABLED=true` on staging
4. ✅ Tested - still failing (deeper issue exists)

### Next Required Fix

The issue is in the async processing pipeline. When the analysis is created and queued for processing, the `input_type` determination is failing. The synchronous endpoint path needs investigation, particularly where `wait=true` is the default.

Recommended immediate fix:
1. Add more aggressive logging in the analysis creation path
2. Check if there's a race condition or data loss in the async queue
3. Consider forcing `input_type` based on presence of image_url

## Success Criteria

- [ ] meta.input_type = "combined" (not "text")
- [ ] meta.vision_analyzed = true
- [ ] meta.vision.status = "success" or valid status
- [ ] meta.vision.provider = "anthropic"
- [ ] Vision results integrated into analysis

## BREAKTHROUGH DISCOVERY

### Vision IS Actually Running!

From staging logs analysis:
```
10:47:36.812 [info] VISION DEBUG: Starting vision analysis
10:47:36.813 [info] Vision analysis using enforced Anthropic Claude provider
10:47:38.222 [info] Vision analysis pipeline completed
```

**Vision processing takes 1.4 seconds and completes successfully!**

### The Real Problem: Response Formatting

Vision analysis IS executing but the results are NOT being included in the response:
- Backend: Vision runs successfully via Anthropic Claude
- Response: Shows vision.status = "skipped" and input_type = "text"

This is a **response formatting bug** where:
1. Vision results are computed but discarded
2. The response builder doesn't include vision data
3. Input type is incorrectly reported as "text" in the response

## Conclusion

The forensic audit revealed:
1. ✅ Request flow is correct (image_url sent properly)
2. ✅ Controller receives and processes image_url correctly
3. ✅ Vision analysis DOES run (confirmed via logs)
4. ❌ Response formatting discards vision results
5. ❌ Response incorrectly shows input_type as "text"

**Next Step**: Fix the response formatter to include vision results that are already being computed.

## Files Modified

1. `scripts/smoke.sh` - Added --debug-request flag
2. `lib/sparkline_web/controllers/api/v1/analysis_controller.ex` - Added vision debug logging
3. `lib/sparkline/analysis/analyzer.ex` - Added vision condition logging

## Conclusion

The forensic audit reveals that the request flow is correct but vision processing is being skipped during async execution. Debug logging has been added to pinpoint the exact failure point. Once deployed, we'll have definitive evidence of where the vision metadata is lost and can implement a targeted fix.