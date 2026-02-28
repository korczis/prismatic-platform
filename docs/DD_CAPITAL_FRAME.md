# Capital Frame Deterministic Contract

**Version**: 1.0.0
**App**: `prismatic_dd`
**Module**: `PrismaticDd.Capital.Frame` / `PrismaticDd.Capital.FrameEngine`
**Last Updated**: 2026-02-17

---

## 1. Frame Struct

The `Capital.Frame` is the immutable, deterministic output of the Capital Risk Gateway. Once generated and persisted, a frame is never modified. Human adjustments are handled exclusively through the Override Layer (Section 4).

### Field Reference

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `case_id` | `String.t()` | Yes | Reference to the parent case (date-slug format) |
| `generated_at` | `DateTime.t()` | Yes | UTC timestamp of generation (second precision) |
| `inputs_hash` | `String.t()` | Yes | SHA-256 of normalized intake payload (determinism proof) |
| `structural_fragility_score` | `non_neg_integer()` (0..100) | Yes | Structural risk assessment score |
| `reputational_instability_score` | `non_neg_integer()` (0..100) | Yes | Reputational risk assessment score |
| `capital_exposure_summary` | `String.t()` | Yes | Structured capital risk summary narrative |
| `conflict_vector_map` | `[conflict_vector()]` | Yes | List of identified conflict vectors |
| `scenarios` | `[scenario()]` | Yes | Three mandatory projections: conservative, realistic, stress |
| `red_flags` | `[red_flag()]` | Yes | List of flagged risk indicators with severity and evidence |
| `recommendation` | `:proceed \| :proceed_with_conditions \| :halt` | Yes | Final algorithmic recommendation |
| `insufficiency` | `boolean()` | Yes | Whether intake data was insufficient for full assessment |
| `insufficiency_reasons` | `[String.t()]` | Yes | List of reasons if insufficient (empty list otherwise) |
| `osint_enhanced` | `boolean()` | No | Whether OSINT findings were incorporated (default: `false`) |
| `findings_hash` | `String.t() \| nil` | No | SHA-256 of normalized OSINT findings (`nil` if not enhanced) |
| `osint_findings_summary` | `map() \| nil` | No | Structured summary of OSINT findings used (`nil` if not enhanced) |

### Nested Types

**`red_flag()`**

```elixir
%{
  name: String.t(),
  severity: :low | :medium | :high | :critical,
  evidence_refs: [String.t()]
}
```

**`conflict_vector()`**

```elixir
%{
  source: String.t(),
  target: String.t(),
  type: String.t(),
  severity: :low | :medium | :high | :critical
}
```

**`scenario()`**

```elixir
%{
  type: :conservative | :realistic | :stress | :osint_assessment,
  title: String.t(),
  probability_hint: String.t(),
  bullets: [String.t()]
}
```

### Enforce Keys

The following fields are enforced at struct creation (runtime crash if missing): `case_id`, `generated_at`, `inputs_hash`, `structural_fragility_score`, `reputational_instability_score`, `capital_exposure_summary`, `conflict_vector_map`, `scenarios`, `red_flags`, `recommendation`, `insufficiency`, `insufficiency_reasons`.

The OSINT fields (`osint_enhanced`, `findings_hash`, `osint_findings_summary`) default to `false`/`nil` and are not enforced.

---

## 2. Risk Grade Mapping

The composite risk grade is derived from the average of structural fragility and reputational instability scores:

```
avg = div(structural_fragility_score + reputational_instability_score, 2)
```

| Score Range | Grade | Recommendation Mapping |
|-------------|-------|----------------------|
| 0 -- 20 | **A** | `:proceed` |
| 21 -- 40 | **B** | `:proceed` |
| 41 -- 60 | **C** | `:proceed_with_conditions` |
| 61 -- 80 | **D** | `:proceed_with_conditions` or `:halt` |
| 81 -- 100 | **F** | `:halt` |

The recommendation thresholds (from `FrameEngine.derive_recommendation/2`):

| Average | Recommendation |
|---------|----------------|
| <= 40 | `:proceed` |
| <= 65 | `:proceed_with_conditions` |
| > 65 | `:halt` |

---

## 3. OSINT Scoring Formula

When OSINT findings are provided via `FrameEngine.generate/3`, scores are adjusted deterministically. Findings below the minimum confidence threshold (0.3) are filtered out before scoring.

### Per-Finding Score Calculation

```
score = round(weight * confidence * severity_multiplier)
```

### Severity Multipliers

| Risk Level | Multiplier |
|-----------|------------|
| `:critical` | 1.0 |
| `:high` | 0.8 |
| `:medium` | 0.5 |
| `:low` | 0.3 |
| (unknown) | 0.3 |

### Structural Adjustment Categories (Total Cap: 40)

| Category | Per-Finding Weight | Category Cap |
|----------|-------------------|--------------|
| `:legal` | 8 | 24 |
| `:financial` | 7 | 20 |
| `:relationships` | 6 | 16 |
| `:activity` | 5 | 12 |

### Reputational Adjustment Categories (Total Cap: 35)

| Category | Per-Finding Weight | Category Cap |
|----------|-------------------|--------------|
| `:reputation` | 10 | 30 |
| `:legal` | 6 | 16 |
| Critical severity bonus | 4 per finding | 12 |

### Score Clamping

Final scores are clamped to 0..100 after all adjustments:

```elixir
structural = clamp(base_structural + osint_structural, 0, 100)
reputational = clamp(base_reputational + osint_reputational, 0, 100)
```

### OSINT Findings Summary Structure

When OSINT enhancement is active, the frame includes a summary map:

```elixir
%{
  total_findings: non_neg_integer(),
  by_category: %{atom() => non_neg_integer()},
  by_risk_level: %{atom() => non_neg_integer()},
  structural_adjustment: non_neg_integer(),
  reputational_adjustment: non_neg_integer(),
  avg_confidence: float()
}
```

---

## 4. Override Layer

The `Capital.Override` struct represents an append-only human modification to an algorithmically generated frame. Overrides never mutate the base frame -- they are layered on top at read time.

### Override Struct Fields

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String.t()` | Unique 20-char hex identifier (crypto-generated) |
| `case_id` | `String.t()` | Reference to the parent case |
| `inputs_hash` | `String.t()` | Links override to specific frame version |
| `author` | `String.t()` | Identity of the override creator (min 1 char) |
| `field` | `override_field()` | The frame field being overridden |
| `original_value` | `term()` | The algorithmic value being replaced |
| `override_value` | `term()` | The human-supplied replacement value |
| `justification` | `String.t()` | Rationale for the override (min 10 chars) |
| `created_at` | `DateTime.t()` | UTC timestamp of creation (second precision) |

### Overridable Fields

Only these five frame fields may be overridden:

```elixir
[:recommendation, :structural_fragility_score, :reputational_instability_score, :red_flags, :scenarios]
```

### Validation Rules

| Rule | Enforcement |
|------|-------------|
| `field` must be in overridable list | `{:error, "Field :xyz is not overridable"}` |
| `justification` must be >= 10 characters | `{:error, "Justification must be at least 10 characters"}` |
| `author` must be non-empty string | `{:error, "Author is required"}` |
| `case_id` must be present | `KeyError` at struct creation |
| `inputs_hash` must be present | `KeyError` at struct creation |

### Append-Only Semantics

- Overrides are **never modified** after creation.
- Each override is stored as an individual JSON file in `priv/data/cases/{case_id}/overrides/{override_id}.json`.
- To "undo" an override, create a new override that restores the original value.
- The full override log is the source of truth for audit trail.

---

## 5. Effective Frame Resolution

The `Capital.EffectiveFrame` is a runtime-only view model. It is **never persisted** -- always derived at read time from the base frame plus the override log. This preserves the complete audit trail.

### Resolution Algorithm

```
1. Load base frame from FrameStore (immutable JSON on disk)
2. Load all overrides from OverrideStore for the same case_id
3. Group overrides by field
4. For each overridable field, select the latest override (by created_at)
5. Merge: override value wins over base frame value
6. Track overridden_fields list for UI display
7. Return EffectiveFrame struct (never persisted)
```

### EffectiveFrame Struct

The `EffectiveFrame` mirrors all base frame fields and adds:

| Field | Type | Description |
|-------|------|-------------|
| `overrides` | `[Override.t()]` | Full list of applied overrides |
| `overridden_fields` | `[override_field()]` | List of fields with active overrides |

### API

```elixir
# Resolve effective view
effective = Capital.EffectiveFrame.resolve(base_frame, overrides)

# Check if a field was overridden
Capital.EffectiveFrame.overridden?(effective, :recommendation)
# => true

# Get the override record for a specific field
Capital.EffectiveFrame.override_for(effective, :recommendation)
# => %Override{author: "jane.smith@fund.com", ...}
```

### Storage Layout

```
priv/data/cases/{case_id}/
  |-- frame.json                    # Base frame (immutable once written)
  +-- overrides/
        |-- {override_id_1}.json    # Append-only, never modified
        |-- {override_id_2}.json
        +-- ...
```

---

## 6. Determinism Guarantee

The Capital Frame system guarantees: **same intake + same findings = identical frame output**.

### Intake Normalization

Before hashing, all intake fields are normalized via `FrameEngine.normalize/1`:

| Field | Normalization |
|-------|---------------|
| `jurisdiction` | `to_string() \|> String.trim() \|> String.downcase()` |
| `target_entity` | `to_string() \|> String.trim()` |
| `stakeholders` | `Enum.map(&String.trim/1) \|> Enum.reject(&(&1 == "")) \|> Enum.sort()` |
| `risk_hypothesis` | `to_string() \|> String.trim()` |
| Enum fields | Defaulted to atoms (`:other`, `:under_1m`, `:standard`) |

### Stable Hashing

The `inputs_hash` is computed from the normalized intake map via:

```
1. Normalize all fields
2. Sort entries alphabetically by key name (stable_encode)
3. Serialize as pipe-delimited "key=value" string
4. List values are sorted and comma-joined
5. Compute SHA-256 digest
6. Encode as lowercase hex (Base.hex_encode32, no padding)
```

### Finding Normalization

OSINT findings undergo deterministic normalization before scoring or hashing:

```
1. Filter out findings with confidence < 0.3
2. Sort by (category, title) tuple for stable ordering
3. Hash as pipe-delimited "category:title:confidence:risk_level" string
4. Compute SHA-256 digest (findings_hash)
```

### Verification Property

```elixir
frame1 = FrameEngine.generate(case_id, intake, findings)
frame2 = FrameEngine.generate(case_id, intake, findings)

assert frame1.inputs_hash == frame2.inputs_hash
assert frame1.findings_hash == frame2.findings_hash
assert frame1.structural_fragility_score == frame2.structural_fragility_score
assert frame1.reputational_instability_score == frame2.reputational_instability_score
assert frame1.recommendation == frame2.recommendation
assert frame1.red_flags == frame2.red_flags
```

Note: `generated_at` will differ between calls (it captures the moment of generation). All other fields are strictly deterministic.

### Telemetry

Every frame generation emits:

```elixir
:telemetry.execute(
  [:prismatic, :dd, :capital, :frame_generated],
  %{structural_fragility_score: integer, reputational_instability_score: integer, red_flag_count: integer},
  %{case_id: string, inputs_hash: string, recommendation: atom, insufficiency: boolean,
    osint_enhanced: boolean, findings_hash: string | nil}
)
```

---

## 7. Cross-References

| Resource | Link | Description |
|----------|------|-------------|
| DD Architecture | [DD.md](DD.md) | Full system architecture document |
| BB + Graph Integration | [DD_BB_GRAPH.md](DD_BB_GRAPH.md) | Tri-System Membrane pattern |
| DD App Guide | [prismatic_dd CLAUDE.md](../apps/prismatic_dd/CLAUDE.md) | App-level developer guide |
| Blackboard App | [prismatic_blackboard CLAUDE.md](../apps/prismatic_blackboard/CLAUDE.md) | Intelligence Bridge target |
| Main CLAUDE.md | [CLAUDE.md](../CLAUDE.md) | Platform overview and standards |

---

*Deterministic by contract. Auditable by design. No LLM, no randomness, no drift.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
