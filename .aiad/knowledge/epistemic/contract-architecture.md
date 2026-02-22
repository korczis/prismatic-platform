# Epistemic Contract Architecture

**Version**: 1.0.0 **Created**: 2025-12-14 **Status**: Production Ready **GitLab**: Epic #119, Issue
#121

## Overview

The Epistemic Contract Architecture provides validation and integrity guarantees for the data
pipeline that transforms raw OSINT artifacts into semantic assertions.

```
Source → Request → [Artifact] → Extraction → [Assertion] → Triangulation
                   ↑                          ↑
              ArtifactContract           AssertionContract
```

## Quick Reference

### ArtifactContract

**Location**: `apps/prismatic_storage_core/lib/prismatic_storage_core/contracts/artifact_contract.ex`

```elixir
alias PrismaticStorageCore.Contracts.ArtifactContract

# Validate artifact
:ok = ArtifactContract.validate(artifact)
{:error, errors} = ArtifactContract.validate(%{})

# Validate and normalize (adds defaults)
{:ok, normalized} = ArtifactContract.validate_and_normalize(artifact)

# Verify content hash integrity
true = ArtifactContract.verify_integrity(artifact)

# Compute SHA-256 hash (64-char hex)
hash = ArtifactContract.compute_hash(binary_data)

# Compute request fingerprint for deduplication (16-char)
fingerprint = ArtifactContract.compute_request_fingerprint(:dns_resolver, entity_ref, opts)
```

**Required Fields**: | Field | Type | Constraints | |-------|------|-------------| | id | String.t()
| Pattern: `^artifact_`, max 255 chars | | source_id | atom() | Source identifier | | entity_ref |
map() | Entity being investigated | | content_hash | String.t() | 64-char lowercase hex SHA-256 | |
content_type | String.t() | MIME type, max 255 chars | | raw_data | binary() | Actual content | |
fetched_at | DateTime.t() | When artifact was fetched | | request_fingerprint | String.t() | 16-64
char dedup fingerprint |

**Optional Fields**: `url`, `metadata`, `ttl_seconds`

### AssertionContract

**Location**: `apps/prismatic_storage_core/lib/prismatic_storage_core/contracts/assertion_contract.ex`

```elixir
alias PrismaticStorageCore.Contracts.AssertionContract

# Validate assertion
:ok = AssertionContract.validate(assertion)

# Detect conflicts (same claim + subject + different values)
true = AssertionContract.conflicts?(assertion1, assertion2)
conflicts = AssertionContract.detect_conflicts(assertion_list)

# Combined confidence (corroboration formula)
combined = AssertionContract.combined_confidence([a1, a2, a3])

# Group assertions
by_claim = AssertionContract.group_by_claim(assertions)
by_subject = AssertionContract.group_by_subject(assertions)

# Check if authoritative (confidence >= 0.8)
true = AssertionContract.authoritative?(assertion)
```

**Required Fields**: | Field | Type | Constraints | |-------|------|-------------| | id | String.t()
| Pattern: `^assertion_`, max 255 chars | | claim | atom() | Claim type (see below) | | subject |
map() | Entity the claim is about | | value | term() | Any value type | | source_id | atom() |
Source identifier | | artifact_hash | String.t() | 64-char SHA-256 linking to evidence | |
confidence | float() | 0.0 to 1.0 | | created_at | DateTime.t() | Creation timestamp |

**Optional Fields**: `extraction_path`, `metadata`

## Known Claim Types

```elixir
:domain_resolves_to_ip      # DNS A record resolution
:domain_has_mx              # MX record presence
:domain_has_nameserver      # NS record
:domain_has_web_presence    # HTTP response
:company_exists_in_registry # Registry presence
:company_has_legal_form     # Legal structure
:company_has_statutory_representative
:company_name               # Official name
:company_legal_form         # Legal form code
:email_linked_to_account    # Account association
:person_has_public_code_activity  # GitHub/GitLab
:person_github_username     # GitHub username
```

## Confidence Calculation

### Single Source

```
confidence = source_base_confidence × extraction_quality × recency_factor
```

### Corroborating Sources

```elixir
# Formula: 1 - Π(1 - confidence_i)
combined_confidence([%{confidence: 0.5}, %{confidence: 0.5}])
# => 0.75 (two 50% sources = 75% combined)

combined_confidence([%{confidence: 0.9}, %{confidence: 0.9}, %{confidence: 0.9}])
# => 0.999 (three 90% sources = 99.9% combined)
```

## Conflict Detection

**Definition**: Two assertions conflict when they have:

- Same `claim` type
- Same `subject` entity
- Different `value`

```elixir
a1 = %{claim: :domain_resolves_to_ip, subject: %{domain: "example.com"}, value: "1.2.3.4"}
a2 = %{claim: :domain_resolves_to_ip, subject: %{domain: "example.com"}, value: "5.6.7.8"}

AssertionContract.conflicts?(a1, a2) # => true

# Detect all conflicts in a list
AssertionContract.detect_conflicts([a1, a2, a3])
# => [{a1, a2, :conflict}, ...]
```

## Integrity Verification

ArtifactContract enforces content-addressable storage:

```elixir
# Creates artifact with computed hash
artifact = Prismatic.Epistemic.Artifact.new(:dns_resolver, entity, raw_data, opts)

# Contract validates hash matches content
:ok = ArtifactContract.validate(artifact)

# Manual verification
true = ArtifactContract.verify_integrity(artifact)

# Hash computation
hash = ArtifactContract.compute_hash(raw_data)  # 64-char hex
```

## Deduplication

Request fingerprinting prevents duplicate fetches:

```elixir
# Same request parameters → same fingerprint
fp1 = ArtifactContract.compute_request_fingerprint(:dns, %{domain: "example.com"}, [])
fp2 = ArtifactContract.compute_request_fingerprint(:dns, %{domain: "example.com"}, [])
fp1 == fp2  # => true

# Different parameters → different fingerprint
fp3 = ArtifactContract.compute_request_fingerprint(:dns, %{domain: "other.com"}, [])
fp1 != fp3  # => true
```

## Validation Errors

Both contracts return structured errors:

```elixir
{:error, [
  {:missing_required, "id"},
  {:type_mismatch, "source_id: expected :atom, got \"string\""},
  {:constraint_violation, "confidence: must be at most 1.0"},
  {:integrity_error, "content_hash does not match raw_data"}
]}
```

## Integration Pattern

```elixir
defmodule MyPipeline do
  alias PrismaticStorageCore.Contracts.{ArtifactContract, AssertionContract}

  def process_artifact(raw_data, source_id, entity_ref, opts) do
    artifact = build_artifact(raw_data, source_id, entity_ref, opts)

    case ArtifactContract.validate(artifact) do
      :ok ->
        {:ok, artifact}
      {:error, errors} ->
        Logger.error("Invalid artifact: #{inspect(errors)}")
        {:error, :invalid_artifact}
    end
  end

  def extract_assertions(artifact) do
    assertions = do_extraction(artifact)

    Enum.filter(assertions, fn assertion ->
      case AssertionContract.validate(assertion) do
        :ok -> true
        {:error, _} -> false
      end
    end)
  end

  def detect_conflicts(assertions) do
    AssertionContract.detect_conflicts(assertions)
  end
end
```

## Test Coverage

- **ArtifactContract**: 21 tests
- **AssertionContract**: 32 tests
- **Total**: 53 tests, 0 failures

Run tests:

```bash
mix test apps/prismatic_storage_core/test/prismatic_storage_core/contracts/
```

## Related Files

- `apps/prismatic/lib/prismatic/epistemic/artifact.ex` - Domain module
- `apps/prismatic/lib/prismatic/epistemic/assertion.ex` - Domain module
- `apps/prismatic/lib/prismatic/epistemic/pipeline.ex` - Orchestration
- `apps/prismatic/lib/prismatic/epistemic/conflict_detector.ex` - Conflict handling

## See Also

- [ToolContract](../../apps/prismatic_mcp/lib/prismatic_mcp/cooperation/tool_contract.ex) - MCP tool
  validation pattern
- [ContractTest](../../apps/prismatic_storage_core/lib/prismatic_storage_core/contract_test.ex) -
  Storage adapter contracts

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
