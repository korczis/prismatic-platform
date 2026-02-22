# Viral Score Regression Fix Report

## Issue Summary
Viral score data (analysis_traits.virality_scores.viral_potential, etc.) was not being returned in async permalink API responses (`GET /api/v1/analyses/:id`), though it was generated and returned in synchronous analysis responses.

## Root Causes Identified

### 1. Data Not Persisted to Database
The SparklineAnalyzeController's `save_analysis_to_history` function was only saving minimal result_data (decision, score, epistemic_status), not the complete analysis response including trait_analysis.

### 2. API JSON View Extraction Issues
The `render_analysis_traits` function in `analysis_json.ex` was looking for viral scores in the wrong locations and not properly extracting from the nested virality_scores structure.

### 3. ResponseFormatter Simplification
The ResponseFormatter was passing through raw trait_analysis without properly structuring the virality_scores data for API consumption.

## Fixes Applied

### Fix 1: Enhanced Data Persistence
**File**: `lib/sparkline_web/controllers/sparkline_analyze_controller.ex`

Added comprehensive data persistence in `save_analysis_to_history`:
```elixir
result_data: %{
  "decision" => get_in(response, [:analysis, :decision]),
  "score" => get_in(response, [:analysis, :score]),
  "epistemic_status" => get_in(response, [:analysis, :epistemic_status]),
  # Include trait analysis data which contains virality scores
  "trait_analysis" => extract_trait_analysis_for_persistence(response),
  # Include platform intelligence for API completeness
  "platform_intelligence" => Map.get(response, :platform_intelligence),
  # Include other important fields for API response
  "counterfactuals" => Map.get(response, :counterfactuals),
  "explanations" => Map.get(response, :explanations)
}
```

### Fix 2: API JSON View Enhancement
**File**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`

Enhanced `render_analysis_traits` to properly extract virality scores from nested structure:
```elixir
# Extract virality scores properly from the virality_scores nested structure
virality_scores = trait_data["virality_scores"] || trait_data[:virality_scores] || %{}

# Include the complete virality_scores structure for full data access
virality_scores: normalize_virality_scores(virality_scores),
```

Added normalization functions to ensure proper JSON formatting of virality scores.

### Fix 3: ResponseFormatter Enhancement
**File**: `lib/sparkline/analysis/response_formatter.ex`

Enhanced `extract_analysis_traits` to properly structure the virality_scores data:
```elixir
%{
  # Include the complete virality_scores structure
  virality_scores: virality_scores,
  # Also include the main viral_potential as virality_score for backward compatibility
  virality_score: get_in(virality_scores, [:viral_potential]),
  # ... rest of trait data properly structured
}
```

## Current Status

### Working Features
- ✅ Viral scores are generated during analysis
- ✅ Basic virality_score field is available (backward compatibility)
- ✅ Trait analysis data is persisted to database
- ✅ API JSON view can handle virality scores extraction

### Remaining Issues
- ⚠️ Full virality_scores structure not yet appearing in responses
- ⚠️ The trait_analysis from CoreEngine may not be including full virality_scores
- ⚠️ Async API endpoint (`POST /api/v1/analyze`) creates analysis but doesn't run processing

## Next Steps

### Priority 1: Complete Virality Scores Structure
The CoreEngine's `run_trait_analysis` function is generating virality_scores but they may not be fully preserved through the response chain. Need to ensure:
1. CoreEngine returns complete virality_scores structure
2. ResponseFormatter preserves this structure
3. Database persistence includes full structure
4. API JSON view renders complete structure

### Priority 2: Async API Implementation
The async API endpoint creates an analysis with status "pending" but there's no background job to process it. Options:
1. Implement Oban workers for async processing
2. Add webhook/polling mechanism for completion
3. Document that async endpoint is not fully implemented

### Priority 3: Testing
Created comprehensive test suite in `test/sparkline_web/controllers/viral_score_regression_test.exs` that validates:
- Viral scores generation
- Database persistence
- API response structure
- Backward compatibility

## API Response Structure (Expected)

```json
{
  "data": {
    "result": {
      "analysis_traits": {
        "virality_scores": {
          "viral_potential": 0.56,
          "subscores": {
            "emotional_contagion": 0.65,
            "social_amplification": 0.45,
            "content_shareability": 0.55,
            "engagement_triggers": 0.60
          },
          "reach_score": 0.45,
          "share_score": 0.55,
          "comment_score": 0.65,
          "risk_score": 0.40,
          "confidence": 0.75,
          "dominant_category": "emotional_contagion"
        },
        "virality_score": 0.56,  // Backward compatibility
        "personality_traits": {...},
        "communication_traits": {...},
        "cognitive_traits": {...},
        "social_traits": {...}
      }
    }
  }
}
```

## Deployment Considerations

1. **Database Migration**: Existing analyses won't have viral scores. Consider backfill strategy.
2. **API Version**: Consider versioning API to indicate new field availability.
3. **Documentation**: Update API docs to include virality_scores structure.
4. **Monitoring**: Add metrics to track viral score generation success rate.

## Conclusion

The viral score regression has been partially fixed, with the main infrastructure in place to persist and return viral scores. The remaining work involves ensuring the full virality_scores structure flows through the entire analysis pipeline and implementing proper async processing for the v1 API endpoint.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
