# Prompt Library — Typed Variables

The typed variable system is fully landed (Phase 1/2). It is implemented by two
modules:

- `Prismatic.PromptLibrary.Version` (`version.ex`) — **shape** validation of a
  `variable_schema` definition (does the schema look structurally valid).
- `Prismatic.PromptLibrary.VariableValidator` (`variable_validator.ex`) —
  render-time **value** validation and coercion of supplied values against a
  shape-valid schema.

This doc documents the system precisely; the semantics below are taken directly
from the `VariableValidator` moduledoc, not loosely paraphrased.

## The `variable_schema` shape

`variable_schema` is a map of `variable_name => spec_map`. Each `spec_map` MUST
contain at minimum a `"type"` key drawn from the closed set of 15 types (below);
this is enforced at the changeset level by `Version.changeset/2`, not merely by a
DB constraint. A spec may additionally carry `"required"`, `"default"`,
`"sensitive"`, and a `"constraints"` map whose recognised keys depend on the type.

Keys may be given as strings (canonical) — `VariableValidator` normalizes supplied
keys to strings and honours both string and atom spec keys, with string keys
canonical.

```json
{
  "topic":    { "type": "string", "required": true },
  "audience": { "type": "string", "required": false, "default": "general" },
  "api_key":  { "type": "string", "required": true, "sensitive": true }
}
```

## The 15 variable types

| Type | Accepts / coerces from | Constraint keys (under `"constraints"`) |
|------|------------------------|-----------------------------------------|
| `string` | a binary string | `min_length`, `max_length`, `pattern` |
| `text` | a binary string (alias for `string`) | `min_length`, `max_length`, `pattern` |
| `integer` | integer, or a parseable integer string | `min`, `max` |
| `float` | float, integer, or a parseable numeric string | `min`, `max` |
| `decimal` | `Decimal`, integer, float, or a parseable decimal string | `min`, `max` |
| `boolean` | `true` / `false` only | — |
| `enum` | any value present in `allowed_values` | `allowed_values` (required list) |
| `list` | a list; each element validated against `items` type | `items` (element type), `min_length`, `max_length` |
| `map` | a map | — |
| `json` | a JSON string (decoded), or an already-decoded map/list | — |
| `date` | `Date`, or an ISO 8601 date string | — |
| `datetime` | `DateTime`, or an ISO 8601 datetime string | — |
| `uuid` | a string matching 8-4-4-4-12 hex UUID shape | — |
| `url` | a string URL with scheme and non-empty host | — |
| `email` | a string matching `local@domain.tld` shape | — |

Coercion is real: `"integer"` supplied as `"42"` resolves to `42`; `"decimal"`
supplied as an integer resolves to a `Decimal`; `"json"` supplied as a string is
decoded to its term. An unknown type string yields `"unknown variable type"`.

## Required / default / missing semantics (exact)

For each declared variable `name => spec`:

- If `supplied` has **no key** for `name`:
  - apply the schema `"default"` if one is declared, otherwise
  - emit `:missing_variable` if the variable is required
    (**`required` defaults to `true`** when the `"required"` key is absent),
    otherwise
  - resolve to `nil` (optional, no default).
- A **present** `nil` for a required variable is `:missing_variable` too.
- A present `false` or `""` is a valid, present value and flows to type
  validation — **only an ABSENT key ever triggers the default**.

Keys present in `supplied` but not declared in the schema are rejected with
`:unknown_variable` unless `opts[:permissive] == true`.

All per-variable problems are collected into ONE returned
`Prismatic.PromptLibrary.Error`, with the full list under `details.errors`
(ordered by variable name for determinism). The top-level `code` is the single
failure class when homogeneous, otherwise the general `:invalid_variable` bucket.
`VariableValidator` never raises — every failure mode returns
`{:error, %Error{}}`.

## Sensitive-field redaction

A spec with `"sensitive" => true` marks a variable as sensitive.
`VariableValidator.redact/2` returns a copy of the `resolved` map with every
sensitive variable replaced by the literal string `"[REDACTED]"` — use it before
logging, telemetry, or human-facing display. Independently, the validator never
echoes a raw supplied value in any error `message`/`details` (failure reasons
describe the failure by **type**, never the offending value), so sensitive values
cannot leak through an error even without calling `redact/2`.

Note that for **cache keys** the sensitive treatment is different (a keyed HMAC,
not literal redaction) — see [`security.md`](security.md) and
`Prismatic.PromptLibrary.RenderCacheKey`.

## Concrete examples

### 1. String with length + pattern constraints

```json
{
  "slug": {
    "type": "string",
    "required": true,
    "constraints": { "min_length": 3, "max_length": 64, "pattern": "^[a-z0-9-]+$" }
  }
}
```

### 2. Numeric bounds (integer + decimal)

```json
{
  "temperature": {
    "type": "float",
    "required": false,
    "default": 0.7,
    "constraints": { "min": 0.0, "max": 2.0 }
  },
  "max_budget_usd": {
    "type": "decimal",
    "required": true,
    "constraints": { "min": "0.00", "max": "100.00" }
  }
}
```

### 3. Enum + typed list

```json
{
  "tone": {
    "type": "enum",
    "required": true,
    "constraints": { "allowed_values": ["formal", "neutral", "casual"] }
  },
  "keywords": {
    "type": "list",
    "required": false,
    "default": [],
    "constraints": { "items": "string", "min_length": 0, "max_length": 10 }
  }
}
```

### 4. Structured + sensitive fields

```json
{
  "profile": { "type": "json", "required": true },
  "contact_email": { "type": "email", "required": false },
  "webhook_url": { "type": "url", "required": false },
  "provider_api_key": { "type": "string", "required": true, "sensitive": true }
}
```
