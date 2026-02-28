# Epistemic Contracts API Reference

**Module**: `PrismaticStorageCore.Contracts`
**Version**: 1.0.0
**Status**: Production Ready

## ArtifactContract

### validate/1

Validates an artifact against the contract specification.

```elixir
@spec validate(map()) :: :ok | {:error, [validation_error()]}
```

**Parameters**:
- `artifact` - Map containing artifact fields

**Returns**:
- `:ok` - Artifact is valid
- `{:error, errors}` - List of `{error_type, message}` tuples

**Example**:
```elixir
iex> ArtifactContract.validate(%{
...>   id: "artifact_123",
...>   source_id: :dns_resolver,
...>   entity_ref: %{type: :domain, name: "example.com"},
...>   content_hash: "a" |> String.duplicate(64),
...>   content_type: "text/plain",
...>   raw_data: "192.168.1.1",
...>   fetched_at: ~U[2025-12-14 10:00:00Z],
...>   request_fingerprint: "fp_abc123def456gh"
...> })
:ok

iex> ArtifactContract.validate(%{})
{:error, [{:missing_required, "id"}, {:missing_required, "source_id"}, ...]}
```

---

### validate_and_normalize/1

Validates and adds default values for optional fields.

```elixir
@spec validate_and_normalize(map()) :: {:ok, artifact()} | {:error, [validation_error()]}
```

**Defaults Applied**:
- `metadata` → `%{}`
- `url` → `nil`
- `ttl_seconds` → `nil`

---

### verify_integrity/1

Verifies that `content_hash` matches the SHA-256 of `raw_data`.

```elixir
@spec verify_integrity(artifact()) :: boolean()
```

**Example**:
```elixir
iex> ArtifactContract.verify_integrity(%{
...>   content_hash: "abc123...",  # 64-char hex
...>   raw_data: "data"
...> })
false  # Hash doesn't match

iex> hash = ArtifactContract.compute_hash("data")
iex> ArtifactContract.verify_integrity(%{content_hash: hash, raw_data: "data"})
true
```

---

### compute_hash/1

Computes SHA-256 hash of binary data.

```elixir
@spec compute_hash(binary()) :: String.t()
```

**Returns**: 64-character lowercase hexadecimal string

**Example**:
```elixir
iex> ArtifactContract.compute_hash("hello world")
"b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9"
```

---

### compute_request_fingerprint/3

Computes deduplication fingerprint from request parameters.

```elixir
@spec compute_request_fingerprint(atom(), map(), keyword()) :: String.t()
```

**Parameters**:
- `source_id` - Source identifier atom
- `entity_ref` - Entity reference map
- `opts` - Optional request parameters (`:url`, `:headers`)

**Returns**: 16-character fingerprint string

**Example**:
```elixir
iex> ArtifactContract.compute_request_fingerprint(:dns_resolver, %{domain: "example.com"}, [])
"a1b2c3d4e5f6g7h8"
```

---

### required_fields/0, type_specs/0, constraints/0

Metadata accessors for introspection.

```elixir
@spec required_fields() :: [atom()]
@spec type_specs() :: map()
@spec constraints() :: map()
```

---

## AssertionContract

### validate/1

Validates an assertion against the contract specification.

```elixir
@spec validate(map()) :: :ok | {:error, [validation_error()]}
```

**Parameters**:
- `assertion` - Map containing assertion fields

**Returns**:
- `:ok` - Assertion is valid
- `{:error, errors}` - List of `{error_type, message}` tuples

**Example**:
```elixir
iex> AssertionContract.validate(%{
...>   id: "assertion_123",
...>   claim: :domain_resolves_to_ip,
...>   subject: %{type: :domain, name: "example.com"},
...>   value: "192.168.1.1",
...>   source_id: :dns_resolver,
...>   artifact_hash: "a" |> String.duplicate(64),
...>   confidence: 0.95,
...>   created_at: ~U[2025-12-14 10:00:00Z]
...> })
:ok
```

---

### conflicts?/2

Detects if two assertions conflict.

```elixir
@spec conflicts?(assertion(), assertion()) :: boolean()
```

**Conflict Definition**: Same `claim` + same `subject` + different `value`

**Example**:
```elixir
iex> a1 = %{claim: :domain_resolves_to_ip, subject: %{domain: "example.com"}, value: "1.1.1.1"}
iex> a2 = %{claim: :domain_resolves_to_ip, subject: %{domain: "example.com"}, value: "2.2.2.2"}
iex> AssertionContract.conflicts?(a1, a2)
true

iex> a3 = %{claim: :domain_has_mx, subject: %{domain: "example.com"}, value: "mx.example.com"}
iex> AssertionContract.conflicts?(a1, a3)
false  # Different claims
```

---

### detect_conflicts/1

Finds all conflicts in a list of assertions.

```elixir
@spec detect_conflicts([assertion()]) :: [{assertion(), assertion(), :conflict}]
```

**Example**:
```elixir
iex> assertions = [a1, a2, a3]
iex> AssertionContract.detect_conflicts(assertions)
[{a1, a2, :conflict}]
```

---

### combined_confidence/1

Calculates combined confidence using corroboration formula.

```elixir
@spec combined_confidence([assertion()]) :: float()
```

**Formula**: `1 - Π(1 - confidence_i)`

**Example**:
```elixir
iex> AssertionContract.combined_confidence([%{confidence: 0.5}, %{confidence: 0.5}])
0.75  # Two 50% sources = 75% combined

iex> AssertionContract.combined_confidence([%{confidence: 0.9}, %{confidence: 0.9}])
0.99  # Two 90% sources = 99% combined
```

---

### authoritative?/1

Checks if assertion is from an authoritative source.

```elixir
@spec authoritative?(assertion()) :: boolean()
```

**Returns**: `true` if `confidence >= 0.8`

---

### group_by_claim/1

Groups assertions by claim type.

```elixir
@spec group_by_claim([assertion()]) :: %{claim_type() => [assertion()]}
```

---

### group_by_subject/1

Groups assertions by subject entity.

```elixir
@spec group_by_subject([assertion()]) :: %{map() => [assertion()]}
```

---

### known_claims/0

Returns list of known claim types.

```elixir
@spec known_claims() :: [claim_type()]
```

**Returns**:
```elixir
[
  :domain_resolves_to_ip,
  :domain_has_mx,
  :domain_has_nameserver,
  :domain_has_web_presence,
  :company_exists_in_registry,
  :company_has_legal_form,
  :company_has_statutory_representative,
  :company_name,
  :company_legal_form,
  :email_linked_to_account,
  :person_has_public_code_activity,
  :person_github_username
]
```

---

## Type Definitions

### artifact()

```elixir
@type artifact :: %{
  required(:id) => String.t(),
  required(:source_id) => atom(),
  required(:entity_ref) => map(),
  required(:content_hash) => String.t(),
  required(:content_type) => String.t(),
  required(:raw_data) => binary(),
  required(:fetched_at) => DateTime.t(),
  required(:request_fingerprint) => String.t(),
  optional(:url) => String.t() | nil,
  optional(:metadata) => map(),
  optional(:ttl_seconds) => integer() | nil
}
```

### assertion()

```elixir
@type assertion :: %{
  required(:id) => String.t(),
  required(:claim) => claim_type(),
  required(:subject) => map(),
  required(:value) => term(),
  required(:source_id) => atom(),
  required(:artifact_hash) => String.t(),
  required(:confidence) => float(),
  required(:created_at) => DateTime.t(),
  optional(:extraction_path) => String.t() | nil,
  optional(:metadata) => map()
}
```

### claim_type()

```elixir
@type claim_type ::
  :domain_resolves_to_ip
  | :domain_has_mx
  | :domain_has_nameserver
  | :domain_has_web_presence
  | :company_exists_in_registry
  | :company_has_legal_form
  | :company_has_statutory_representative
  | :company_name
  | :email_linked_to_account
  | :person_has_public_code_activity
  | atom()
```

### validation_error()

```elixir
@type validation_error :: {atom(), String.t()}

# Error types:
# {:missing_required, "field_name"}
# {:type_mismatch, "field: expected :type, got value"}
# {:constraint_violation, "field: constraint message"}
# {:integrity_error, "content_hash does not match raw_data"}
# {:invalid_input, "artifact must be a map"}
```

---

## Constraints Reference

### Artifact Constraints

| Field | Constraint | Value |
|-------|------------|-------|
| id | min_length | 1 |
| id | max_length | 255 |
| id | pattern | `^artifact_` |
| content_hash | min_length | 64 |
| content_hash | max_length | 64 |
| content_hash | pattern | `^[a-f0-9]{64}$` |
| content_type | max_length | 255 |
| request_fingerprint | min_length | 16 |
| request_fingerprint | max_length | 64 |

### Assertion Constraints

| Field | Constraint | Value |
|-------|------------|-------|
| id | min_length | 1 |
| id | max_length | 255 |
| id | pattern | `^assertion_` |
| artifact_hash | min_length | 64 |
| artifact_hash | max_length | 64 |
| artifact_hash | pattern | `^[a-f0-9]{64}$` |
| confidence | min | 0.0 |
| confidence | max | 1.0 |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
