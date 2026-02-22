# Epistemic Contract Validation Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Version**: 1.0.0 **Created**: 2025-12-14 **Category**: Data Quality **Priority**: High

## Overview

This workflow ensures data integrity in the Epistemic Pipeline by validating all artifacts and
assertions against their contract specifications before storage and processing.

## Workflow Specification

`workflow-spec yaml workflow-spec: id: "epistemic-contract-validation" name: "Epistemic Contract Validation" version: "1.0.0" triggers: - artifact_created - assertion_created - pipeline_run_start - batch_import steps: - id: validate_artifact name: "Validate Artifact Contract" action: contract_validation config: contract: "PrismaticStorageCore.Contracts.ArtifactContract" on_failure: reject log_errors: true - id: verify_integrity name: "Verify Content Hash Integrity" action: integrity_check depends_on: [validate_artifact] config: verify_hash: true compute_if_missing: false - id: check_deduplication name: "Check Request Fingerprint" action: deduplication_check depends_on: [verify_integrity] config: fingerprint_field: request_fingerprint action_on_duplicate: skip_or_update - id: validate_assertion name: "Validate Assertion Contract" action: contract_validation config: contract: "PrismaticStorageCore.Contracts.AssertionContract" on_failure: reject log_errors: true - id: detect_conflicts name: "Detect Assertion Conflicts" action: conflict_detection depends_on: [validate_assertion] config: scope: same_subject alert_threshold: 1 - id: calculate_confidence name: "Calculate Combined Confidence" action: confidence_aggregation depends_on: [detect_conflicts] config: formula: corroboration min_threshold: 0.5 quality_gates: - name: "All Artifacts Valid" condition: "artifact_validation_errors == 0" - name: "Hash Integrity Verified" condition: "integrity_failures == 0" - name: "All Assertions Valid" condition: "assertion_validation_errors == 0"`

## Step Details

### 1. Validate Artifact Contract

**Action**: Validate incoming artifact against `ArtifactContract`

```elixir
case ArtifactContract.validate(artifact) do
  :ok ->
    {:continue, artifact}
  {:error, errors} ->
    Logger.error("[EpistemicWorkflow] Artifact validation failed: #{inspect(errors)}")
    {:reject, errors}
end
```

**Validation Points**: - Required fields present (id, source_id, entity_ref, content_hash, etc.) -
Type correctness (atoms, strings, maps, DateTime) - Constraint satisfaction (patterns, lengths)

### 2. Verify Content Hash Integrity

**Action**: Ensure content_hash matches raw_data

```elixir
if ArtifactContract.verify_integrity(artifact) do
  {:continue, artifact}
else
  expected = ArtifactContract.compute_hash(artifact.raw_data)
  {:reject, {:integrity_mismatch, expected: expected, got: artifact.content_hash}}
end
```

### 3. Check Request Fingerprint (Deduplication)

**Action**: Prevent duplicate artifact fetches

```elixir
fingerprint = artifact.request_fingerprint

case ArtifactStore.find_by_fingerprint(fingerprint) do
  nil ->
    {:continue, :new_artifact}
  existing when existing.content_hash == artifact.content_hash ->
    {:skip, :duplicate_unchanged}
  existing ->
    {:continue, :content_updated}
end
```

### 4. Validate Assertion Contract

**Action**: Validate extracted assertions

```elixir
case AssertionContract.validate(assertion) do
  :ok ->
    {:continue, assertion}
  {:error, errors} ->
    Logger.warning("[EpistemicWorkflow] Assertion validation failed: #{inspect(errors)}")
    {:reject, errors}
end
```

**Validation Points**: - Required fields (id, claim, subject, value, source_id, artifact_hash,
confidence, created_at) - Confidence range (0.0 - 1.0) - Artifact hash format (64-char hex)

### 5. Detect Conflicts

**Action**: Identify conflicting assertions

```elixir
conflicts = AssertionContract.detect_conflicts(assertions)

case conflicts do
  [] ->
    {:continue, :no_conflicts}
  conflicts ->
    Logger.info("[EpistemicWorkflow] Found #{length(conflicts)} conflicts")
    {:continue, {:conflicts_detected, conflicts}}
end
```

**Conflict Definition**: Same claim + same subject + different values

### 6. Calculate Combined Confidence

**Action**: Aggregate confidence from corroborating sources

```elixir
grouped = AssertionContract.group_by_claim(assertions)

for {claim, claim_assertions} <- grouped do
  combined = AssertionContract.combined_confidence(claim_assertions)
  %{claim: claim, combined_confidence: combined, source_count: length(claim_assertions)}
end
```

**Formula**: `1 - Π(1 - confidence_i)`

## Integration Points

### Pipeline Integration

```elixir
defmodule Prismatic.Epistemic.Pipeline do
  alias PrismaticStorageCore.Contracts.{ArtifactContract, AssertionContract}

  def run(entity, opts \\ []) do
    with {:ok, artifacts} <- collect_artifacts(entity, opts),
         :ok <- validate_all_artifacts(artifacts),
         {:ok, assertions} <- extract_assertions(artifacts),
         :ok <- validate_all_assertions(assertions),
         conflicts <- detect_conflicts(assertions) do
      {:ok, %{artifacts: artifacts, assertions: assertions, conflicts: conflicts}}
    end
  end

  defp validate_all_artifacts(artifacts) do
    errors =
      artifacts
      |> Enum.map(&ArtifactContract.validate/1)
      |> Enum.filter(&match?({:error, _}, &1))

    case errors do
      [] -> :ok
      _ -> {:error, {:artifact_validation_failed, errors}}
    end
  end

  defp validate_all_assertions(assertions) do
    errors =
      assertions
      |> Enum.map(&AssertionContract.validate/1)
      |> Enum.filter(&match?({:error, _}, &1))

    case errors do
      [] -> :ok
      _ -> {:error, {:assertion_validation_failed, errors}}
    end
  end
end
```

### Storage Integration

```elixir
defmodule Prismatic.Epistemic.ArtifactStore do
  alias PrismaticStorageCore.Contracts.ArtifactContract

  def store(artifact) do
    with :ok <- ArtifactContract.validate(artifact),
         true <- ArtifactContract.verify_integrity(artifact) do
      do_store(artifact)
    else
      {:error, errors} -> {:error, {:validation_failed, errors}}
      false -> {:error, :integrity_check_failed}
    end
  end
end
```

## Error Handling

### Validation Errors

```elixir
# Common error types
{:missing_required, "field_name"}
{:type_mismatch, "field: expected :atom, got \"string\""}
{:constraint_violation, "confidence: must be at most 1.0"}
{:integrity_error, "content_hash does not match raw_data"}
```

### Recovery Strategies

| Error Type | Strategy | |------------|----------| | missing_required | Reject, log, alert | |
type_mismatch | Reject, attempt coercion if safe | | constraint_violation | Reject, log details | |
integrity_error | Reject, flag for investigation | | conflict_detected | Continue, flag for
resolution |

## Metrics

### Key Performance Indicators

- `artifact_validation_success_rate` - % of artifacts passing validation -
`assertion_validation_success_rate` - % of assertions passing validation -
`integrity_verification_failures` - Count of hash mismatches - `duplicate_artifact_rate` - % of
artifacts rejected as duplicates - `conflict_detection_rate` - Conflicts per 100 assertions

### Telemetry Events

```elixir
[:epistemic, :artifact, :validation, :start]
[:epistemic, :artifact, :validation, :stop]
[:epistemic, :artifact, :integrity, :verified]
[:epistemic, :artifact, :integrity, :failed]
[:epistemic, :assertion, :validation, :start]
[:epistemic, :assertion, :validation, :stop]
[:epistemic, :assertion, :conflict, :detected]
```

## Related Documentation

- [Contract Architecture Knowledge](./../knowledge/epistemic/contract-architecture.md) - [OSINT
Investigation Workflow](./osint-investigation.workflow.md) - [Quality Gate Enforcement](./quality-gate-enforcement.workflow.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
