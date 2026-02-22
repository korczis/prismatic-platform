# IR Artifact Type Specification

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-11-16

---

## Overview

This document defines the complete taxonomy of artifact types in the IR (Intermediate Representation) system. Artifacts are the data units that flow through IR nodes and edges, representing inputs, outputs, and intermediate computation results.

---

## Artifact Type Taxonomy

### Definition

```elixir
@type artifact_type :: :text | :json | :id | :score | :boolean | :embedding
```

**Location**: `apps/prismatic_ir_pvm/lib/ir/node.ex`

---

## Type Specifications

### 1. `:text` - String Data

**Purpose**: Represents textual data, identifiers, paths, and string values.

**Validation Rules**:
- Must be a non-empty binary (string)
- No maximum length enforced (implementation-dependent)
- UTF-8 encoding recommended

**Elixir Type**: `String.t()`

**Examples**:
```elixir
# Email address
%{artifact: "case_identifier", type: :text}
# Value: "jan.hladik@example.com"

# File path
%{artifact: "markdown_path", type: :text}
# Value: "/path/to/report.md"

# Identifier type
%{artifact: "identifier_type", type: :text}
# Value: "email" or "ico"
```

**Usage Patterns**:
- Case identifiers (emails, IČO numbers)
- File paths and locations
- Enumeration values (identifier types)
- Human-readable labels

**Current Usage**: 28.6% of artifacts in E2E OSINT example

---

### 2. `:json` - Structured Data

**Purpose**: Represents complex structured data using JSON-serializable formats.

**Validation Rules**:
- Must be a map (`%{}`) or list (`[]`)
- Should be JSON-serializable (no functions, PIDs, references)
- Optional JSON Schema validation (not yet implemented)

**Elixir Type**: `map() | list()`

**Examples**:
```elixir
# Email breach data
%{artifact: "email_breaches", type: :json}
# Value: %{
#   breaches: [
#     %{name: "LinkedIn", date: "2021-06-22", records: 500_000_000},
#     %{name: "Adobe", date: "2013-10-04", records: 153_000_000}
#   ],
#   total_breaches: 2,
#   last_checked: "2025-11-16T10:00:00Z"
# }

# Risk assessment
%{artifact: "risk_assessment", type: :json}
# Value: %{
#   overall_risk: "high",
#   factors: [
#     %{factor: "multiple_breaches", weight: 0.4, score: 0.8},
#     %{factor: "recent_activity", weight: 0.3, score: 0.6}
#   ],
#   recommendations: ["Enable 2FA", "Change password"]
# }
```

**Usage Patterns**:
- API responses and external data
- Aggregated results and reports
- Complex nested structures
- Multi-field data collections

**Current Usage**: 64.3% of artifacts in E2E OSINT example (most common)

**Future Enhancement**: JSON Schema validation
```elixir
%{
  artifact: "email_breaches",
  type: :json,
  schema: "EmailBreachesSchema"  # References JSON Schema definition
}
```

---

### 3. `:id` - Identifiers

**Purpose**: Represents unique identifiers, typically for database records or entities.

**Validation Rules**:
- Must be a non-empty string
- Should follow UUID format (recommended but not enforced)
- Should be globally unique within the system

**Elixir Type**: `String.t()`

**Examples**:
```elixir
# Database record ID
%{artifact: "report_id", type: :id}
# Value: "report-2025-11-16-0001" or "550e8400-e29b-41d4-a716-446655440000"

# Entity identifier
%{artifact: "case_id", type: :id}
# Value: "ir-case-2025-11-14-0001"
```

**Usage Patterns**:
- Database primary keys
- Entity references
- Foreign key relationships
- Correlation identifiers

**Current Usage**: 7.1% of artifacts in E2E OSINT example

**Recommended Format**: UUID v4 or semantic IDs (`entity-YYYY-MM-DD-NNNN`)

---

### 4. `:score` - Numeric Scores

**Purpose**: Represents normalized numeric scores, confidence values, or probabilities.

**Validation Rules**:
- Must be numeric (float or integer)
- **Recommended**: Value between 0.0 and 1.0 (normalized)
- Higher values indicate higher confidence/risk/quality
- **Enhancement**: Strict bounds checking (not yet implemented)

**Elixir Type**: `float() | integer()`

**Examples**:
```elixir
# Risk score
%{artifact: "risk_score", type: :score}
# Value: 0.85  # High risk (85%)

# Identity confidence
%{artifact: "identity_confidence", type: :score}
# Value: 0.42  # Low confidence (42%)

# Match probability
%{artifact: "match_probability", type: :score}
# Value: 0.95  # Very high match (95%)
```

**Usage Patterns**:
- Risk assessment scores
- Confidence levels
- Match probabilities
- Quality metrics

**Current Usage**: 14.3% of artifacts in E2E OSINT example

**Interpretation**:
- `0.0 - 0.3`: Low
- `0.3 - 0.7`: Medium
- `0.7 - 1.0`: High

**Future Enhancement**: Strict validation
```elixir
def validate_artifact_value(:score, value) when is_float(value) and value >= 0.0 and value <= 1.0 do
  :ok
end
def validate_artifact_value(:score, _) do
  {:error, "Score must be float between 0.0 and 1.0"}
end
```

---

### 5. `:boolean` - True/False Values

**Purpose**: Represents binary true/false states, flags, and conditions.

**Validation Rules**:
- Must be `true` or `false`
- No other truthy/falsy values accepted

**Elixir Type**: `boolean()`

**Examples**:
```elixir
# Feature flag
%{artifact: "is_verified", type: :boolean}
# Value: true or false

# Condition check
%{artifact: "requires_manual_review", type: :boolean}
# Value: true or false

# Status flag
%{artifact: "data_complete", type: :boolean}
# Value: true or false
```

**Usage Patterns**:
- Feature flags and toggles
- Conditional execution triggers
- Status indicators
- Binary decisions

**Current Usage**: 0% of artifacts in E2E OSINT example (not yet used)

**Recommendation**: Use for guard conditions and decision nodes

---

### 6. `:embedding` - Vector Embeddings

**Purpose**: Represents high-dimensional vector embeddings for ML/AI applications.

**Validation Rules**:
- Must be a list of floats
- All elements must be floats (no mixed types)
- **Recommended**: Fixed dimensionality per use case (e.g., 384, 768, 1536)
- **Enhancement**: Dimensionality validation (not yet implemented)

**Elixir Type**: `[float()]`

**Examples**:
```elixir
# Text embedding (384 dimensions)
%{artifact: "text_embedding", type: :embedding}
# Value: [0.123, -0.456, 0.789, ..., 0.321]  # 384 floats

# Image feature vector (512 dimensions)
%{artifact: "image_features", type: :embedding}
# Value: [0.1, 0.2, 0.3, ..., 0.5]  # 512 floats
```

**Usage Patterns**:
- Semantic search and similarity
- Document embeddings (OpenAI, Cohere, etc.)
- Image feature vectors
- Audio fingerprints

**Current Usage**: 0% of artifacts in E2E OSINT example (not yet used)

**Future Enhancement**: Dimensionality validation
```elixir
%{
  artifact: "text_embedding",
  type: :embedding,
  schema: "384-dim"  # Validate 384 dimensions
}
```

**Common Dimensions**:
- OpenAI `text-embedding-3-small`: 1536 dimensions
- OpenAI `text-embedding-3-large`: 3072 dimensions
- Sentence Transformers: 384 or 768 dimensions
- CLIP (image): 512 dimensions

---

## Usage Statistics (E2E OSINT Example)

**Total Artifacts**: 14 artifacts across 9 nodes

| Type | Count | Percentage | Nodes Using |
|------|-------|------------|-------------|
| `:json` | 9 | 64.3% | n2, n3, n4, n5, n6, n7 |
| `:text` | 4 | 28.6% | n1, n9 |
| `:score` | 2 | 14.3% | n5, n6 |
| `:id` | 1 | 7.1% | n8 |
| `:boolean` | 0 | 0% | - |
| `:embedding` | 0 | 0% | - |

**Analysis**:
- `:json` is the dominant type for complex structured data
- `:text` is used for simple string identifiers and paths
- `:score` is used sparingly for risk/confidence metrics
- `:id` is used for database record references
- `:boolean` and `:embedding` are defined but not yet used in examples

---

## Type Selection Guidelines

### When to Use Each Type

**Use `:text` when**:
- Representing simple strings, identifiers, or labels
- Data is human-readable and doesn't require structure
- No nested data or complex relationships
- Examples: emails, names, paths, enum values

**Use `:json` when**:
- Data has complex structure (nested maps, lists)
- Representing API responses or external data
- Multiple related fields need to stay together
- Examples: breach data, search results, reports

**Use `:id` when**:
- Representing unique identifiers for entities
- Referencing database records
- Establishing relationships between artifacts
- Examples: report IDs, case IDs, entity references

**Use `:score` when**:
- Representing normalized numeric values (0.0-1.0)
- Expressing confidence, probability, or risk
- Quantifying quality or match strength
- Examples: risk scores, confidence levels, probabilities

**Use `:boolean` when**:
- Representing binary true/false states
- Feature flags or toggles
- Guard conditions or decision triggers
- Examples: verification flags, status indicators

**Use `:embedding` when**:
- Representing ML/AI vector embeddings
- Enabling semantic search or similarity
- Storing high-dimensional features
- Examples: text embeddings, image features

---

## Validation Strategy

### Current State (v1.0.0)

**Implemented**:
- ✅ Type declarations in output specs
- ✅ Type consistency validation across edges
- ✅ Type checking at IR validation time

**Not Implemented** (Future Enhancement):
- ❌ Runtime value validation (strict type checking)
- ❌ JSON Schema validation for `:json` types
- ❌ Dimensionality validation for `:embedding` types
- ❌ Bounds checking for `:score` types

### Future Enhancement (v2.0.0)

**Proposed**: Strict Artifact Type Validator

```elixir
defmodule IR.Validator.ArtifactTypeValidator do
  @moduledoc """
  Strict runtime validation for artifact types.
  Ensures all artifact values conform to declared types.
  """

  @spec validate_artifact_value(artifact_type(), term()) :: :ok | {:error, String.t()}

  # :text validation
  def validate_artifact_value(:text, value) when is_binary(value) and value != "" do
    :ok
  end
  def validate_artifact_value(:text, _) do
    {:error, "Text artifact must be non-empty string"}
  end

  # :json validation
  def validate_artifact_value(:json, value) when is_map(value) or is_list(value) do
    # Future: Add JSON Schema validation here
    :ok
  end
  def validate_artifact_value(:json, _) do
    {:error, "JSON artifact must be map or list"}
  end

  # :id validation
  def validate_artifact_value(:id, value) when is_binary(value) and value != "" do
    # Future: Validate UUID format
    :ok
  end
  def validate_artifact_value(:id, _) do
    {:error, "ID artifact must be non-empty string"}
  end

  # :score validation (strict bounds)
  def validate_artifact_value(:score, value)
      when (is_float(value) or is_integer(value)) and value >= 0.0 and value <= 1.0 do
    :ok
  end
  def validate_artifact_value(:score, _) do
    {:error, "Score must be numeric between 0.0 and 1.0"}
  end

  # :boolean validation
  def validate_artifact_value(:boolean, value) when is_boolean(value) do
    :ok
  end
  def validate_artifact_value(:boolean, _) do
    {:error, "Boolean artifact must be true or false"}
  end

  # :embedding validation
  def validate_artifact_value(:embedding, value) when is_list(value) do
    if Enum.all?(value, &is_float/1) do
      :ok
    else
      {:error, "Embedding must be list of floats"}
    end
  end
  def validate_artifact_value(:embedding, _) do
    {:error, "Embedding must be list"}
  end

  @spec validate_artifact(Node.output_spec(), term()) :: :ok | {:error, String.t()}
  def validate_artifact(%{type: type} = _spec, value) do
    validate_artifact_value(type, value)
  end
end
```

**Integration Point**:
```elixir
# Add to IR.Validator.validate_comprehensive/1
defp validate_artifact_values(errors, %Case{nodes: nodes}, runtime_values) do
  # Validate all runtime artifact values match declared types
  # This would run during PVM execution, not IR validation
  errors
end
```

---

## Schema Support (Future)

### JSON Schema Validation

**Planned Enhancement**: Support for JSON Schema validation on `:json` artifacts

**Example**:
```elixir
%{
  artifact: "email_breaches",
  type: :json,
  schema: """
  {
    "type": "object",
    "properties": {
      "breaches": {
        "type": "array",
        "items": {
          "type": "object",
          "properties": {
            "name": {"type": "string"},
            "date": {"type": "string", "format": "date"},
            "records": {"type": "integer"}
          },
          "required": ["name", "date", "records"]
        }
      },
      "total_breaches": {"type": "integer"},
      "last_checked": {"type": "string", "format": "date-time"}
    },
    "required": ["breaches", "total_breaches"]
  }
  """
}
```

**Implementation**: Use `ex_json_schema` library

---

## Best Practices

### Type Selection

1. **Prefer `:json` for complex data**: Don't create multiple `:text` artifacts when a single `:json` would be clearer
2. **Use `:id` for references**: Always use `:id` for database/entity references, not `:text`
3. **Normalize scores**: Always normalize `:score` values to 0.0-1.0 range
4. **Be explicit**: Choose the most specific type available

### Naming Conventions

**Good**:
```elixir
%{artifact: "risk_score", type: :score}           # Clear type indicator
%{artifact: "email_breaches", type: :json}        # Plural indicates collection
%{artifact: "report_id", type: :id}               # _id suffix for identifiers
```

**Bad**:
```elixir
%{artifact: "score", type: :score}                # Too vague
%{artifact: "breach", type: :json}                # Singular for collection
%{artifact: "report", type: :id}                  # Missing _id suffix
```

### Documentation

Always include artifact examples in node documentation:

```elixir
# Good example with sample values
outputs: [
  %{artifact: "risk_score", type: :score}
  # Example: 0.85 (high risk)
]
```

---

## Migration Guide

### Upgrading Existing IR Cases

If adding new artifact types or changing validation:

1. **Audit existing cases**: Check all artifact type usage
2. **Add types explicitly**: Ensure all outputs have `type:` declarations
3. **Test validation**: Run `IR.Validator.validate_comprehensive/1`
4. **Update schemas**: Add JSON schemas where applicable

### Adding New Types

To add a new artifact type:

1. Update `@type artifact_type` in `ir/node.ex`
2. Add validation logic in `IR.Validator.ArtifactTypeValidator`
3. Document the new type in this specification
4. Add examples and test coverage
5. Update relevant CLAUDE.md files

---

## Related Documentation

- **[IR.Node Module](../lib/ir/node.ex)** - Type definitions
- **[IR.Validator Module](../lib/ir/validator.ex)** - Validation logic
- **[E2E OSINT Example](../lib/ir/examples/e2e_osint.ex)** - Usage examples
- **[ALPHA SQUAD Audit Report](/.claude/reports/2025-11-16-alpha-squad-ir-system-audit.md)** - Complete system audit

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| **1.0.0** | 2025-11-16 | Initial specification with 6 artifact types |

---

**Maintained by**: ALPHA SQUAD (Architecture & Infrastructure)
**Status**: Production Ready
**Next Review**: 2025-12-16

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
