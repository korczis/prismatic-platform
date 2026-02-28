# CANONICAL JSON DIFF ANALYSIS - PATH-BASED

## GOLDEN v1.3.0 vs CURRENT API Response

### 1. TOP-LEVEL KEYS DIFF

**GOLDEN has (string keys):**
- `"meta"`
- `"analysis"`
- `"analysis_traits"`
- `"platform_intelligence"`
- `"interpretation"`
- `"counterfactuals"`
- `"counterfactuals_all"`
- `"explanations"`
- `"debug_available"`

**CURRENT has (atom keys):**
- `:meta`
- `:analysis`
- `:analysis_traits`
- `:platform_intelligence`
- `:interpretation`
- `:counterfactuals`
- `:counterfactuals_all`
- `:counterfactuals_total`
- `:debug_available`
- `:explanations`
- `:mode`
- `:keywords`
- `:language`
- `:summary`
- `:recommendations`
- `:confidence_score`
- `:viral_potential`
- `:audience_resonance`
- `:categories`
- `:decision_brief`
- `:distribution_simulation`
- `:emoji_signal`
- `:entities`
- `:epistemic`
- `:epistemic_split`
- `:platform_optimization`
- `:top_signals`

**Category: KEY TYPE MISMATCH** - GOLDEN uses string keys, CURRENT uses atom keys

### 2. META SUBTREE DIFF

Path | GOLDEN Type/Value | CURRENT Type/Value | Category
-----|-------------------|-------------------|----------
`meta` | map (string keys) | map (atom keys) | KEY TYPE
`meta.engine_version` | "1.3.0" | exists as `:engine_version` | KEY TYPE
`meta.deterministic` | true | exists as `:deterministic` | KEY TYPE
`meta.deterministic_seed` | 42 | exists as `:deterministic_seed` | KEY TYPE
`meta.timestamp` | "2024-01-15T10:00:00Z" | exists as `:timestamp` | KEY TYPE
`meta.processing_time_ms` | 1250 | exists as `:processing_time_ms` | KEY TYPE
`meta.input_type` | "text" | exists as `:input_type` | KEY TYPE
`meta.vision_analyzed` | false | exists as `:vision_analyzed` | KEY TYPE
`meta.warnings` | ["low_signal_count"] | exists as `:warnings` | KEY TYPE
`meta.counterfactuals_total` | 3 | exists as `:counterfactuals_total` | KEY TYPE

### 3. PLATFORM_INTELLIGENCE SUBTREE DIFF

Path | GOLDEN Type/Value | CURRENT Type/Value | Category
-----|-------------------|-------------------|----------
`platform_intelligence` | map | map (atom key) | KEY TYPE
`platform_intelligence.decision_gates` | map (string keys) | exists as `:decision_gates` (atom) | KEY TYPE
`platform_intelligence.decision_gates.x` | map | map (string keys preserved) | COMPATIBLE
`platform_intelligence.decision_gates.x.gate_pass_probability` | 0.78 | "gate_pass_probability" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.gate_type` | "viral_threshold" | "gate_type" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.threshold` | 0.6 | "threshold" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.measured_value` | 0.78 | "measured_value" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.passes_gate` | true | "passes_gate" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.expected_reach_multiplier` | 2.5 | "expected_reach_multiplier" (string) | COMPATIBLE
`platform_intelligence.decision_gates.x.reasons` | ["high_engagement", "viral_potential"] | "reasons" (string) | COMPATIBLE
`platform_intelligence.decision_gates_summary` | map | exists as `:decision_gates_summary` | KEY TYPE
`platform_intelligence.decision_gates_summary.best_platform` | "x" | exists as `:best_platform` | KEY TYPE
`platform_intelligence.decision_gates_summary.best_platform_probability` | 0.78 | exists as `:best_platform_probability` | KEY TYPE

### 4. ANALYSIS_TRAITS SUBTREE DIFF

Path | GOLDEN Type/Value | CURRENT Type/Value | Category
-----|-------------------|-------------------|----------
`analysis_traits` | map | map (atom key) | KEY TYPE
`analysis_traits.virality_scores` | map (string keys) | exists as `:virality_scores` (atom) | KEY TYPE
`analysis_traits.virality_scores.viral_potential` | 0.62 | exists as `:viral_potential` | KEY TYPE
`analysis_traits.virality_scores.subscores` | map | exists as `:subscores` | KEY TYPE
`analysis_traits.virality_scores.subscores.emotional_contagion` | 0.71 | exists as `:emotional_contagion` | KEY TYPE
`analysis_traits.virality_scores.subscores.social_amplification` | 0.58 | exists as `:social_amplification` | KEY TYPE
`analysis_traits.virality_scores.subscores.content_shareability` | 0.65 | exists as `:content_shareability` | KEY TYPE
`analysis_traits.virality_scores.subscores.engagement_triggers` | 0.54 | exists as `:engagement_triggers` | KEY TYPE
`analysis_traits.virality_scores.reach_score` | 0.68 | exists as `:reach_score` | KEY TYPE
`analysis_traits.virality_scores.share_score` | 0.59 | exists as `:share_score` | KEY TYPE
`analysis_traits.virality_scores.comment_score` | 0.52 | exists as `:comment_score` | KEY TYPE
`analysis_traits.virality_scores.risk_score` | 0.15 | exists as `:risk_score` | KEY TYPE
`analysis_traits.virality_scores.confidence` | 0.72 | exists as `:confidence` | KEY TYPE
`analysis_traits.virality_scores.dominant_category` | "emotional" | exists as `:dominant_category` | KEY TYPE

### 5. COUNTERFACTUALS_ALL ITEM SCHEMA DIFF

Path | GOLDEN Type/Value | CURRENT Type/Value | Category
-----|-------------------|-------------------|----------
`counterfactuals_all[0]` | map (string keys) | map (string keys) | COMPATIBLE
`counterfactuals_all[0].change` | "Post at peak hours" | "change" (string key) | COMPATIBLE
`counterfactuals_all[0].delta` | 0.25 | "delta" (string key) | COMPATIBLE
`counterfactuals_all[0].explanation` | "Post at peak hours could..." | "explanation" (string key) | COMPATIBLE
`counterfactuals_all[0].confidence` | 0.7 | "confidence" (string key) | COMPATIBLE

### 6. COMPATIBILITY VERDICT

**NO** - Not compatible without key mapping

**Primary Issue**: Systematic string vs atom key mismatch
- GOLDEN uses string keys throughout ("meta", "analysis", etc.)
- CURRENT uses atom keys throughout (:meta, :analysis, etc.)

**Secondary Issues**:
- CURRENT has many extra top-level keys that should be nested
- Some nested structures maintain string keys (decision_gates items) while parent uses atoms

### 7. MINIMAL CHANGES FOR 1:1 GOLDEN RESTORATION

To achieve exact GOLDEN v1.3.0 structure:

1. **render_result/1 in AnalysisJSON** (line ~89-106):
   - When `is_canonical_response?(result)` is true
   - Call `ensure_string_keys(result)` to convert ALL keys to strings
   - Currently only converts some keys, not systematic

2. **ensure_string_keys/1** (line ~119-131):
   - Must recursively convert ALL atom keys to strings
   - Currently incomplete - preserves some atoms

3. **Remove extra top-level keys** in render_legacy_result/2:
   - Move these inside appropriate nested structures:
     - `:mode` → inside `"analysis"`
     - `:keywords`, `:entities`, `:categories` → inside `"meta"`
     - `:summary` → inside `"interpretation"`
     - `:viral_potential` → already in `"analysis_traits.virality_scores"`
     - `:confidence_score` → already in `"analysis.confidence"`

4. **Standardize nested key conversion**:
   - ALL nested maps must use string keys consistently
   - Currently mixed (some string, some atom)

**Exact paths to modify:**
- `/sparkline/lib/sparkline_web/controllers/api/v1/analysis_json.ex:100-101` - Apply full string conversion
- `/sparkline/lib/sparkline_web/controllers/api/v1/analysis_json.ex:119-131` - Fix recursive conversion
- `/sparkline/lib/sparkline_web/controllers/api/v1/analysis_json.ex:136-204` - Restructure legacy path

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
