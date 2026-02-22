# JWT Analysis Contract Invariants Report

**Generated**: 2026-01-16 13:42:00
**Source**: Static analysis of `analysis_json.ex` canonical function
**Purpose**: Document guaranteed invariants across all response states

## Core Invariants (Always True)

### 1. Top-Level Structure Invariant
**Location**: Lines 43-72 (`canonical/1` function)
```elixir
# ALWAYS returns these top-level keys regardless of status
%{
  "meta" => Map,
  "analysis" => Map,
  "platform_intelligence" => Map,
  "interpretation" => Map,
  "counterfactuals" => List,
  "counterfactuals_all" => List,
  "explanations" => Map,
  "debug_available" => Boolean
}
```
**Guarantee**: These 8 keys ALWAYS exist in response

### 2. Meta Object Invariants
**Location**: Lines 1109-1127
```
ALWAYS contains:
- engine_version: String (never null)
- request_id: String (never null)
- deterministic: Boolean (never null)
- timestamp: DateTime (never null)
- processing_time_ms: Integer >= 0
- warnings: Array (may be empty, never null)
```

### 3. Analysis Object Invariants
**Location**: Lines 1128-1135
```
ALWAYS contains:
- confidence: Number (0.0 for non-completed)
- uncertainty: Number (1.0 for non-completed)
- epistemic_status: String (never null)

MAY be null:
- score: Number|null
- decision: String|null
- decision_label: String|null
```

### 4. Platform Intelligence Invariants
**Location**: Lines 1137-1146
```
ALWAYS contains:
- platform: String (defaults to "x" if not specified)
- decision_gates_available: Boolean
- decision_gates: Object (may be empty {})
- platform_scores: Object (may be empty {})

MAY be null:
- optimal_platform: String|null
- decision_gates_summary: Object|null
- cross_posting_strategy: Object|null
```

### 5. Interpretation Invariants
**Location**: Lines 1147, 1182-1213
```
ALWAYS contains:
- summary: String (never null, context-aware)
- headline: String (never null, context-aware)
- what_is_happening: String (never null)
- context: String (never null)
- recommendations: Array (may be empty, never null)

MAY be null:
- why_this_limits: String|null
```

## State-Dependent Invariants

### Completed State Invariants
```
When status = "completed":
- analysis.score: Number (0.0 - 1.0)
- analysis.decision: String (non-null)
- analysis_traits: Object (non-null)
- counterfactuals: Array with items
- debug_available: true
```

### Processing State Invariants
```
When status = "processing":
- analysis.score: null
- analysis.decision: null
- analysis_traits: null
- meta.warnings: Contains processing warning
- epistemic_status: "processing"
- interpretation.headline: "Processing..."
```

### Failed State Invariants
```
When status = "failed":
- analysis.score: null
- analysis.decision: null
- analysis_traits: null
- meta.warnings: Contains error details
- epistemic_status: "failed"
- interpretation.headline: "Error"
```

## Type Safety Invariants

### String Normalization
**Location**: Lines 138-149
```elixir
defp ensure_string_keys(map) when is_map(map) do
  # ALL keys converted from atoms to strings
  # Recursive through entire structure
  # Preserves nil values
end
```
**Guarantee**: JSON response has ONLY string keys, never atoms

### Enum Value Invariants
**Location**: Lines 799-810

#### Gate Type Normalization
```elixir
# ALWAYS returns String or nil, never atom
defp normalize_gate_type(atom) -> String
defp normalize_gate_type(String) -> String
defp normalize_gate_type(nil) -> nil
```

#### Platform Normalization
```elixir
# ALWAYS returns String or nil, never atom
defp normalize_platform_value(atom) -> String
defp normalize_platform_value(String) -> String
defp normalize_platform_value(nil) -> nil
```

## Numeric Invariants

### Score Ranges
```
confidence: 0.0 <= value <= 1.0
uncertainty: 0.0 <= value <= 1.0
viral_potential: 0.0 <= value <= 1.0
gate_pass_probability: 0.0 <= value <= 1.0
All trait scores: 0.0 <= value <= 1.0
```

### Count Invariants
```
processing_time_ms: >= 0
counterfactuals_total: >= 0
word_count: >= 0 (when present)
character_count: >= 0 (when present)
```

## Structural Invariants

### Decision Gates Structure
**When decision_gates present (non-empty)**:
```
Each gate MUST have:
- gate_pass_probability: Number
- gate_type: String

Each gate MAY have:
- threshold: Number
- measured_value: Number
- passes_gate: Boolean
- expected_reach_multiplier: Number
- notes: String
- reasons: Array
```

### Virality Scores Structure
**When analysis_traits.virality_scores present**:
```
MUST have:
- viral_potential: Number

MAY have:
- subscores: Object
- modality_scores: Object (dynamic keys)
- confidence: Number
- dominant_category: String
```

## Null Safety Invariants

### Never Null Fields
```
meta
meta.engine_version
meta.request_id
meta.timestamp
meta.warnings (array, may be empty)
analysis
analysis.epistemic_status
platform_intelligence
platform_intelligence.platform
platform_intelligence.decision_gates (object, may be empty)
interpretation
interpretation.summary
interpretation.headline
counterfactuals (array, may be empty)
explanations
explanations.why (array, may be empty)
```

### Conditionally Null Fields
```
analysis.score (null when not completed)
analysis.decision (null when not completed)
analysis_traits (null when not completed)
platform_intelligence.optimal_platform (null when not determined)
vision analysis fields (null when no image)
```

## Contract Stability Guarantees

### Backward Compatibility
- Legacy data handled via `render_legacy_result` (lines 152-223)
- Old field names mapped to new structure
- Atom keys converted to strings

### Forward Compatibility
- New fields added as extensions (don't break existing)
- Dynamic fields in designated areas (modality_scores)
- Version indicated in meta.engine_version

## Validation Checklist

✅ **Required for ALL responses**:
- [ ] Has all 8 top-level keys
- [ ] Meta object complete with version and timestamp
- [ ] Analysis object with epistemic_status
- [ ] Platform intelligence with platform field
- [ ] Interpretation with summary and headline
- [ ] All keys are strings (no atoms)
- [ ] All arrays initialized (not null)

✅ **Required for completed responses**:
- [ ] Analysis score and decision non-null
- [ ] Analysis traits object present
- [ ] At least one counterfactual (if applicable)
- [ ] Debug available = true

## Testing Invariants

To verify invariants hold:

```elixir
# Test all states produce valid structure
for status <- ["completed", "processing", "failed", "pending"] do
  analysis = %Analysis{status: status, ...}
  result = AnalysisJSON.canonical(%{analysis: analysis})

  # Verify top-level keys
  assert Map.has_key?(result, "meta")
  assert Map.has_key?(result, "analysis")
  assert Map.has_key?(result, "platform_intelligence")
  assert Map.has_key?(result, "interpretation")

  # Verify never-null fields
  refute is_nil(result["meta"]["engine_version"])
  refute is_nil(result["analysis"]["epistemic_status"])
  refute is_nil(result["platform_intelligence"]["platform"])
end
```

## Conclusion

The JWT endpoint maintains **26 core invariants** that guarantee response structure consistency. The implementation uses the canonical function as a central dispatcher ensuring these invariants hold across all response states. Critical invariants include top-level structure presence, string-only keys, and context-aware content that adapts to status while maintaining structural consistency.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
