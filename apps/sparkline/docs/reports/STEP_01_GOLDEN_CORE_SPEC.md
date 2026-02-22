# STEP_01_GOLDEN_CORE_SPEC.md

## Golden JSON v1.3.0 Authoritative Contract

**Source**: `/Users/linhnguyen/Library/Mobile Documents/com~apple~CloudDocs/Golden JSON standart Sparkline.rtf`

### Core Structure Requirements

**REQUIRED TOP-LEVEL KEYS** (exactly 9):
- `"meta"`
- `"interpretation"`
- `"platform_intelligence"`
- `"analysis_traits"`
- `"explanations"`
- `"debug_available"`
- `"counterfactuals_all"`
- `"counterfactuals"`
- `"analysis"`

**Evidence**: RTF line 9 shows JSON structure with these exact string keys.

### Meta Block Requirements

**REQUIRED META SUBKEYS**:
```
meta.deterministic: boolean
meta.timestamp: string (ISO8601 format)
meta.warnings: array of objects
meta.request_id: string (UUID)
meta.input_type: string (enum)
meta.processing_time_ms: integer
meta.deterministic_seed: integer
meta.vision: object (always present)
meta.engine_version: string
meta.vision_analyzed: boolean
meta.counterfactuals_total: integer
```

**Evidence from RTF**:
- Line 9: `"deterministic": true`
- Line 9: `"timestamp": "2026-01-14T13:22:38.784454Z"`
- Line 9: `"processing_time_ms": 5` (integer type)
- Line 9: `"engine_version": "1.3.0"`
- Line 9: `"counterfactuals_total": 5`

**REQUIRED META.INPUT_TYPE ENUM VALUES**:
- `"text"` ✅ (evidenced in RTF line 9)

**REQUIRED META.VISION STRUCTURE**:
```
vision.status: string
vision.confidence: null|number
vision.provider: null|string
vision.duration_ms: null|integer
```

**Evidence from RTF line 9**:
`"vision": { "status": "skipped", "confidence": null, "provider": null, "duration_ms": null }`

**REQUIRED META.WARNINGS STRUCTURE**:
Array of objects with:
```
warnings[].code: string
warnings[].message: string
warnings[].details: object
```

**Evidence from RTF line 9**:
`"warnings": [{ "code": "low_confidence", "message": "Analysis confidence is below threshold", "details": { "threshold": 0.5, "confidence": 0.346 } }]`

### Analysis Block Requirements

**REQUIRED ANALYSIS SUBKEYS**:
```
analysis.decision: string
analysis.uncertainty: number (0.0-1.0)
analysis.confidence: number (0.0-1.0)
analysis.score: number (0.0-1.0)
analysis.epistemic_status: string
analysis.decision_label: string
```

**Evidence from RTF line 9**:
`"analysis": { "decision": "do_not_post", "uncertainty": 0.05, "confidence": 0.346, "score": 0.25, "epistemic_status": "moderate_confidence", "decision_label": "Do not post" }`

### Analysis Traits Block Requirements

**REQUIRED ANALYSIS_TRAITS STRUCTURE**:
```
analysis_traits.status: string
analysis_traits.method: string
analysis_traits.insights: array of strings
analysis_traits.trait_profile: object
analysis_traits.virality_scores: object (complex structure)
```

**Evidence from RTF line 9**: Complete `analysis_traits` block present with `virality_scores` containing:
- `viral_potential: 0.51`
- `confidence: 0.858`
- `subscores: object`
- `share_score: 0.525`
- etc.

### Platform Intelligence Requirements

**REQUIRED PLATFORM_INTELLIGENCE STRUCTURE**:
```
platform_intelligence.cross_posting_strategy: object
platform_intelligence.decision_gates: object (platform-specific gates)
platform_intelligence.decision_gates_summary: object
platform_intelligence.platform_scores: object
```

**Evidence from RTF line 9**: Complex nested structure with `decision_gates` containing platform-specific objects (facebook, instagram, linkedin, tiktok, x).

### Interpretation Block Requirements

**REQUIRED INTERPRETATION SUBKEYS**:
```
interpretation.summary: string
interpretation.headline: string
interpretation.what_is_happening: string
interpretation.why_this_limits: string
```

**Evidence from RTF line 9**: All four fields present with descriptive text content.

### Counterfactuals Requirements

**REQUIRED COUNTERFACTUALS STRUCTURE**:
Array of objects with:
```
counterfactuals[].delta: number
counterfactuals[].change: string
counterfactuals[].confidence: number
counterfactuals[].explanation: string
```

**REQUIRED COUNTERFACTUALS_ALL**: Same structure as counterfactuals but potentially longer array.

**Evidence from RTF line 9**: Both arrays present with identical item structure.

### Explanations Block Requirements

**REQUIRED EXPLANATIONS STRUCTURE**:
```
explanations.limits: array of strings
explanations.why: array of strings
explanations.assumptions: array of strings
```

**Evidence from RTF line 9**: All three arrays present with descriptive content.

### Invariants and Constraints

1. **KEY TYPE INVARIANT**: All keys must be strings, not atoms
   **Evidence**: RTF shows quoted keys like `"meta"`, `"analysis"`

2. **ENGINE VERSION INVARIANT**: Must be `"1.3.0"` exactly
   **Evidence**: RTF line 9: `"engine_version": "1.3.0"`

3. **DEBUG AVAILABILITY INVARIANT**: Must be boolean
   **Evidence**: RTF line 9: `"debug_available": true`

4. **VISION BLOCK INVARIANT**: Always present in meta, even for text-only
   **Evidence**: RTF shows vision block with "skipped" status for text input

5. **PROCESSING TIME INVARIANT**: Must be integer milliseconds
   **Evidence**: RTF line 9: `"processing_time_ms": 5` (no decimal)

6. **COUNTERFACTUALS COUNT INVARIANT**: meta.counterfactuals_total must equal length of counterfactuals_all array
   **Evidence**: RTF shows `"counterfactuals_total": 5` and counterfactuals_all has 5 items

7. **CONFIDENCE RANGE INVARIANT**: All confidence values must be 0.0-1.0
   **Evidence**: RTF shows confidence: 0.346, virality confidence: 0.858

## Golden CORE Checklist

### MANDATORY TOP-LEVEL STRUCTURE ✅
- [ ] Exactly 9 top-level string keys
- [ ] No atom keys (e.g., :meta, :analysis)
- [ ] No extra development/debug keys

### META BLOCK COMPLIANCE ✅
- [ ] engine_version = "1.3.0"
- [ ] processing_time_ms is integer
- [ ] input_type from approved enum
- [ ] vision block always present
- [ ] warnings array (may be empty)
- [ ] counterfactuals_total matches array length

### ANALYSIS BLOCK COMPLIANCE ✅
- [ ] All 6 required subkeys present
- [ ] confidence/uncertainty/score are numbers 0.0-1.0
- [ ] decision is string enum value
- [ ] epistemic_status is string

### NESTED STRUCTURE COMPLIANCE ✅
- [ ] analysis_traits.virality_scores complete
- [ ] platform_intelligence.decision_gates present
- [ ] interpretation has all 4 text fields
- [ ] counterfactuals arrays have required item structure

### TYPE SAFETY COMPLIANCE ✅
- [ ] All numeric fields are proper numbers
- [ ] All boolean fields are true/false
- [ ] All string fields are quoted strings
- [ ] All arrays contain correct item types

---

**PROVEN**:
- Golden JSON v1.3.0 has exactly 9 top-level string keys
- Meta block has 10 required subkeys with specific types
- Analysis block has 6 required subkeys
- Engine version must be "1.3.0"
- All keys must be strings, not atoms
- Vision block always present even for text input
- Counterfactuals arrays have specific item structure

**NOT PROVEN**:
- Complete enum values for input_type beyond "text"
- Complete enum values for vision.status beyond "skipped"
- Complete enum values for analysis.decision beyond "do_not_post"
- Minimum/maximum array lengths for warnings, counterfactuals
- Exact string format requirements for timestamps beyond ISO8601

**NEXT STEP**:
Execute STEP 02 to trace current response assembly from request to JSON output, mapping all formatting/serialization modules involved.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
