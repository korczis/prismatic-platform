# FORENSIC AUDIT: ENGINE vs API PARITY
**Date**: 2026-01-15
**Auditor**: Supreme Command
**Priority**: P0 - Source of Truth Integrity

## VERDICT: NOT 1:1 WITH ENGINE OUTPUT

The API response is **NOT** identical to raw engine output. There is a **transformation layer** (ResponseFormatter) that reshapes the data structure significantly.

## EVIDENCE: EXACT DATA FLOW

### 1. RAW ENGINE OUTPUT (CoreEngine.execute/1)
Location: `/lib/sparkline/analysis/core_engine.ex:192-333`

```elixir
# RAW ENGINE OUTPUT STRUCTURE
%{
  api_version: "1.0.0",
  analysis_mode: "core",
  processing_time_ms: nil,
  deterministic_seed: 12345,
  timestamp: DateTime,

  # FLAT STRUCTURE - Direct fields
  confidence_score: 0.75,
  confidence_metrics: %{...},
  epistemic_warnings: [...],
  top_reasons: [...],
  weak_signals: [...],
  epistemic: %{...},
  recommendations: [...],

  # SIMULATION RESULTS
  distribution_simulation: %{...},
  platform_gates: %{...},              # Legacy
  platform_decision_gates: %{...},     # New from PlatformGates
  counterfactuals: %{scenarios: [...]},
  audience_resonance: %{...},
  epistemic_split: %{...},
  trait_analysis: %{...},
  features: %{...},

  # Optional fields
  emoji_signal: %{...},
  decision_brief: %{...},
  algorithmic_lens: %{...},
  epistemic_metadata: %{...}
}
```

### 2. FORMATTER TRANSFORMATION
Location: `/lib/sparkline/analysis/response_formatter.ex:22-66`

```elixir
# ResponseFormatter.format_response() RESHAPES TO:
%{
  # NEW WRAPPER STRUCTURE
  meta: %{
    engine_version: "1.3.0",
    request_id: UUID,
    deterministic: true,
    timestamp: DateTime,
    processing_time_ms: Integer,
    input_type: String,
    vision_analyzed: Boolean,
    vision: %{...},
    warnings: [...],
    counterfactuals_total: Integer
  },

  # CONSOLIDATED ANALYSIS BLOCK
  analysis: %{
    score: Float,           # CALCULATED from distribution/confidence
    confidence: Float,      # Extracted from nested fields
    uncertainty: Float,     # CALCULATED from epistemic data
    decision: String,       # CALCULATED based on thresholds
    decision_label: String, # MAPPED from decision
    epistemic_status: String
  },

  # RESTRUCTURED TRAITS
  analysis_traits: %{
    virality_scores: %{...},  # Extracted from trait_analysis
    virality_score: Float,
    personality_traits: %{...},
    communication_traits: %{...},
    cognitive_traits: %{...},
    social_traits: %{...},
    dominant_traits: [...],
    trait_confidence: Float
  },

  # NEW INTERPRETATION LAYER
  interpretation: String or %{...},  # Generated via LLM or template

  # RESTRUCTURED INTELLIGENCE
  platform_intelligence: %{
    platform: String,
    optimal_platform: String,
    decision_gates_available: Boolean,
    decision_gates: %{...},
    platform_scores: %{...},
    cross_posting_strategy: %{...}
  },

  # FLATTENED COUNTERFACTUALS
  counterfactuals: [...],      # Top 3 only
  counterfactuals_all: [...],   # All scenarios

  # NEW EXPLANATIONS STRUCTURE
  explanations: %{
    why: [...],
    assumptions: [...],
    limits: [...]
  },

  debug_available: true
}
```

### 3. API RESPONSE WRAPPER
Location: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex:56-86`

```elixir
# ASYNC API ADDS ANOTHER LAYER:
%{
  data: %{
    id: UUID,
    permalink: String,
    external_id: String,
    status: "completed",
    mode: String,
    platform: String,

    # NESTED INPUT BLOCK
    input: %{
      type: String,
      content: String,
      metadata: %{...},
      character_count: Integer,
      word_count: Integer
    },

    # THE FORMATTED RESULT (from ResponseFormatter)
    result: %{
      # ALL ResponseFormatter fields here
      meta: %{...},
      analysis: %{...},
      analysis_traits: %{...},
      platform_intelligence: %{...},
      interpretation: %{...},
      counterfactuals: [...],
      explanations: %{...}
    },

    # PROCESSING METADATA
    processing: %{
      started_at: DateTime,
      completed_at: DateTime,
      processing_time_ms: Integer,
      retry_count: Integer
    },

    metadata: %{...},
    tags: [...],
    created_at: DateTime,
    updated_at: DateTime
  }
}
```

## DIVERGENCE ANALYSIS

### STRUCTURAL DIVERGENCES

1. **NESTING CHANGES**
   - Engine: FLAT structure with direct field access
   - API: HIERARCHICAL with `meta`, `analysis`, `result` wrappers

2. **FIELD RELOCATIONS**
   - `confidence_score` → `result.analysis.confidence`
   - `weak_signals` → REMOVED from API (not exposed)
   - `distribution_simulation` → REMOVED from API (internal only)
   - `epistemic` → REMOVED from direct access
   - `features` → REMOVED from API (internal only)

3. **CALCULATED FIELDS** (Not in engine output)
   - `analysis.score` - Computed from viral_prob + platform_score + confidence
   - `analysis.uncertainty` - Computed from epistemic data
   - `analysis.decision` - Computed from thresholds
   - `analysis.decision_label` - Mapped from decision

4. **SYNTHESIZED BLOCKS** (Not in engine)
   - `interpretation` - Generated via LLM or template
   - `explanations` - Generated from various sources
   - `platform_intelligence` - Restructured from multiple fields

5. **DATA TRANSFORMATIONS**
   - Counterfactuals: `{scenarios: [...]}` → `[...]` (flattened)
   - Vision confidence: Rich object → Simple float
   - Platform gates: Complex structure → Normalized format
   - Trait analysis: Direct → Categorized into trait groups

### POSITIONAL DIVERGENCES

- ENGINE: Single-level access (`result.confidence_score`)
- API: Multi-level access (`data.result.analysis.confidence`)

### TYPE CHANGES

- Various atom keys → String keys for JSON safety
- Rich confidence objects → Simple floats
- Nested maps → Flattened structures

## ROOT CAUSES OF DIVERGENCE

1. **ResponseFormatter Layer** (Line 271 in Analyzer)
   - Intentionally reshapes for "better UX"
   - Adds calculated fields
   - Removes internal-only fields
   - Creates hierarchical structure

2. **AnalysisJSON View Layer**
   - Adds API wrapper (`data` key)
   - Adds request metadata
   - Truncates content
   - Ensures JSON safety

3. **Design Decision**
   - Engine output = Internal representation
   - API response = User-facing representation
   - Transform deemed "necessary" for usability

## MINIMAL FIX SURFACE

To achieve true 1:1 parity with engine output:

### Option 1: BYPASS ResponseFormatter (Smallest Change)
**File**: `/lib/sparkline/analysis/analyzer.ex:271`
```elixir
# CURRENT (Line 271):
formatted_result = ResponseFormatter.format_response(result, input, interpret)

# CHANGE TO:
formatted_result = result  # Direct passthrough
```

### Option 2: Add Raw Mode Flag
**File**: `/lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
```elixir
# Add query param: ?format=raw
if params["format"] == "raw" do
  render(conn, :raw, analysis: analysis)  # Direct engine output
else
  render(conn, :show, analysis: analysis)  # Current formatted
end
```

### Option 3: Preserve Both
Store both raw and formatted in database:
- `result_data_raw`: Engine output
- `result_data`: Formatted output

## CONFIRMATION OF PREVIOUS WORK

**Previous fixes were INCORRECT** in claiming canonical parity:
1. They preserved ResponseFormatter's structure, not engine output
2. The "canonical" format is actually the FORMATTED version, not raw
3. Claims of "1:1 parity" refer to sync vs async consistency, not engine parity

## RECOMMENDATION

The divergence is **BY DESIGN**. ResponseFormatter intentionally transforms engine output for API consumption. If true engine parity is required:

1. **Immediate**: Add `format=raw` parameter for unmodified engine output
2. **Systematic**: Store both raw and formatted versions
3. **Documentation**: Clearly distinguish "canonical" (formatted) vs "raw" (engine)

---

**VERDICT**: NOT 1:1 - Intentional transformation layer exists
**FIX REQUIRED**: Yes, if raw engine output needed
**FIX SURFACE**: Single line change possible (bypass formatter)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
