# AI Drift SEADF Ablation Study Implementation

**Date**: 2026-02-20
**Authority**: SUPREME COMMAND
**Objective**: Determine whether ensemble fusion provides measurable value over single detector

## Executive Summary

Implemented controlled ablation study infrastructure to definitively answer whether the current "SEADF" ensemble approach (which uses FIXED weights, not adaptive) provides better FPR/TPR trade-offs compared to using a single best detector.

## Key Findings

### Current Implementation Status
- **NO ADAPTIVE SEADF**: Current implementation uses FIXED weights (KS: 0.25, AD: 0.30, CvM: 0.25)
- **No learning mechanism**: Weights do not adapt based on performance
- **Simple weighted voting**: Ensemble decision based on weighted confidence + Fisher's combined p-value

### Implementation Changes

#### 1. Added Decision Trace Instrumentation
- **Location**: `apps/app_ai_drift/lib/ai_drift/detection/drift_detector.ex`
- **New fields in detection result**:
  ```elixir
  decision_trace: %{
    mode: "seadf_full" | "seadf_fixed" | "single_best",
    detectors: [trace_per_detector],
    dominant_detector: atom,
    dominant_weight: float,
    dominant_contribution: float,
    margin_to_threshold: float
  }
  ```

#### 2. Three Ablation Modes
- **seadf_full**: Current behavior (fixed weights, ensemble voting)
- **seadf_fixed**: Identical to seadf_full (since no adaptation exists)
- **single_best**: Uses only Anderson-Darling (highest weighted detector at 0.30)

#### 3. Environment Variable Control
- `AI_DRIFT_SEADF_MODE` controls active mode
- Default: "seadf_full" for backward compatibility
- Runtime switchable without code changes

## Files Modified

### Core Detection Engine
1. **`apps/app_ai_drift/lib/ai_drift/detection/drift_detector.ex`**
   - Added `get_detector_weights/1` function
   - Added `build_detector_traces/2` function
   - Added `get_dominant_detector/2` function
   - Added `find_dominant_contributor/1` function
   - Modified `aggregate_detections/2` to respect ablation mode
   - Added decision trace to detection result

### Web Controller
2. **`apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex`**
   - Modified `detect/2` to include decision_trace in response
   - Modified `aggregate_detection_results/2` to build detector traces
   - Added ablation mode support in stateless detection

### Test Infrastructure
3. **`scripts/ai_drift/tier_b_ablation.sh`**
   - Complete ablation harness for Tier B (2k cases)
   - Runs all three modes with identical dataset
   - Finds best achievable TPR at FPR ≤ 2% for each mode
   - Analyzes detector dominance distribution
   - Generates evidence bundle with reproducible results

4. **`apps/app_ai_drift/test/ai_drift/ablation_test.exs`**
   - Unit tests for ablation modes
   - Verifies mode switching works
   - Tests decision trace structure

## Usage

### Running Ablation Study

```bash
# Run full ablation study on Tier B (2k cases)
./scripts/ai_drift/tier_b_ablation.sh scripts/ai_drift/test_1k.jsonl 12345

# Output structure:
# artifacts/ai_drift_testing/seadf_ablation/
#   ├── seadf_ablation_TIMESTAMP_COMMIT/
#   │   ├── config.json
#   │   ├── tier_b_raw_results_seadf_full.csv
#   │   ├── tier_b_raw_results_seadf_fixed.csv
#   │   ├── tier_b_raw_results_single_best.csv
#   │   ├── dominance_seadf_full.csv
#   │   ├── dominance_seadf_fixed.csv
#   │   ├── dominance_single_best.csv
#   │   ├── comparison_summary.csv
#   │   └── ABLATION_SUMMARY.md
```

### Manual Testing

```bash
# Set mode via environment
export AI_DRIFT_SEADF_MODE=single_best

# Call API
curl -X POST http://localhost:4003/api/v1/drift/detect \
  -H "Content-Type: application/json" \
  -d '{
    "baseline_values": [...],
    "current_values": [...],
    "profile": "balanced"
  }'

# Response includes decision_trace
{
  "detected": false,
  "confidence": 0.734,
  "decision_trace": {
    "mode": "single_best",
    "dominant_detector": "anderson_darling",
    "dominant_weight": 0.30,
    "margin_to_threshold": -0.216
  }
}
```

## Expected Outcomes

### Hypothesis
Since current implementation uses FIXED weights with no adaptation, we expect:
1. Minimal difference between `seadf_full` and `seadf_fixed` (should be identical)
2. `single_best` may perform worse due to losing ensemble robustness
3. Ensemble likely provides 2-5% TPR improvement at same FPR

### Decision Criteria
- **SEADF HELPS**: If `seadf_full` achieves >2% higher TPR than `single_best` at FPR ≤ 2%
- **SEADF DOES NOT HELP**: If `single_best` equals or beats `seadf_full`
- **INCONCLUSIVE**: If difference <2% TPR or enforcement failures prevent clean comparison

## Technical Notes

### Why No Adaptive SEADF?
Current implementation has no mechanism for:
- Weight updates based on recent performance
- Learning from false positives/negatives
- Domain-specific weight adjustment
- Temporal weight decay

This is actually GOOD - simpler system with predictable behavior.

### Detector Weights
```elixir
weights = %{
  ks_test: 0.25,          # Kolmogorov-Smirnov
  anderson_darling: 0.30,  # Highest weight (tail-sensitive)
  cramer_von_mises: 0.25,  # Cramér-von Mises
  psi: 0.10,              # Population Stability Index
  js_divergence: 0.10     # Jensen-Shannon divergence
}
```

### Ensemble Decision Logic
```elixir
drift_detected =
  (weighted_vote > 0.5) OR
  (combined_p_value < 0.05) OR  # Fisher's method
  (weighted_confidence > 0.95)
```

## Quality Validation

- ✅ Compilation: No warnings with `--warnings-as-errors`
- ✅ Tests: 5/5 ablation tests passing
- ✅ Backward Compatible: Default mode maintains current behavior
- ✅ Non-Breaking: Decision trace added as optional field
- ✅ Enforcement: Strict HTTP/JSON validation maintained

## Recommendations

1. **Run ablation on full 2k Tier B dataset** to get statistically significant results
2. **Consider implementing adaptive weights** if ensemble proves valuable
3. **Add per-domain weight profiles** for different data distributions
4. **Track detector accuracy over time** to inform weight adjustments

## Conclusion

Successfully implemented ablation study infrastructure that will definitively answer whether ensemble fusion provides value. The current "SEADF" is actually just fixed-weight ensemble voting, not adaptive fusion. This simplified implementation may be sufficient for current needs.

**Next Step**: Run `tier_b_ablation.sh` on 2k dataset to generate evidence bundle and final conclusion.

---

**Evidence-First Methodology**: Every claim will be backed by empirical data from controlled experiments.