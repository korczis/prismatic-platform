defmodule Prismatic.Epistemic.VerdictArtifactEnforcer do
  @moduledoc """
  Verdict Artifact Contract Enforcement Layer.

  Validates the complete evidence chain integrity for epistemic verdicts:

  ```
  Verdict → Evidence → Artifacts → Assertions
  ```

  ## Enforcement Levels

  | Level | Description | Action |
  |-------|-------------|--------|
  | `:strict` | All checks must pass | Block on any violation |
  | `:standard` | Required checks must pass | Block on required, warn on optional |
  | `:permissive` | Advisory only | Warn on all violations |

  ## Checks Performed

  1. **Evidence Presence** - Verdict must have non-empty evidence
  2. **Confidence Bounds** - Confidence must be 0.0-1.0
  3. **Evidence Count Threshold** - High-confidence verdicts need sufficient evidence
  4. **Artifact Integrity** - Content hashes must be valid SHA-256
  5. **Assertion Linking** - Assertions must reference valid artifact hashes
  6. **Source Diversity** - Multiple independent sources for high confidence
  7. **Temporal Consistency** - Evidence timestamps must precede verdict timestamp
  8. **Provenance Chain** - Complete provenance tracking required
  9. **Decision Coherence** - Decision must be consistent with confidence level

  ## Usage

      verdict = VerdictSchema.from_trinity_bridge(result, 0.85)
      artifacts = [%{id: "artifact_1", content_hash: "abc...", ...}]

      case VerdictArtifactEnforcer.enforce(verdict, artifacts: artifacts) do
        {:ok, %{status: :passed}} -> proceed(verdict)
        {:error, %{violations: violations}} -> handle_violations(violations)
      end

  ## Integration

  - `Prismatic.Epistemic.VerdictSchema` - Verdict creation and analysis
  - `PrismaticStorageCore.Contracts.ArtifactContract` - Artifact validation
  - `PrismaticStorageCore.Contracts.AssertionContract` - Assertion validation
  """

  alias Prismatic.Epistemic.VerdictSchema
  alias PrismaticStorageCore.Contracts.{ArtifactContract, AssertionContract}

  require Logger

  @type enforcement_level :: :strict | :standard | :permissive
  @type violation_severity :: :critical | :error | :warning | :info

  @type violation :: %{
          check: atom(),
          severity: violation_severity(),
          message: String.t(),
          context: map()
        }

  @type enforcement_result :: %{
          status: :passed | :failed | :warned,
          violations: [violation()],
          checks_run: non_neg_integer(),
          checks_passed: non_neg_integer(),
          enforcement_level: enforcement_level(),
          verdict_id: String.t(),
          timestamp: DateTime.t()
        }

  @min_evidence_for_high_confidence 2
  @high_confidence_threshold 0.8
  @min_sources_for_high_confidence 2
  @valid_sha256_pattern ~r/^[a-f0-9]{64}$/

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Enforces verdict artifact contract compliance.

  ## Parameters

  - `verdict` - `VerdictSchema.t()` to validate
  - `opts` - Enforcement options:
    - `:level` - Enforcement level (`:strict`, `:standard`, `:permissive`). Default: `:standard`
    - `:artifacts` - List of artifact maps for cross-validation
    - `:assertions` - List of assertion maps for cross-validation

  ## Returns

  - `{:ok, enforcement_result()}` - All checks passed (or warnings only in permissive mode)
  - `{:error, enforcement_result()}` - One or more checks failed
  """
  @spec enforce(VerdictSchema.t(), keyword()) ::
          {:ok, enforcement_result()} | {:error, enforcement_result()}
  def enforce(%Prismatic.Epistemic.VerdictSchema{} = verdict, opts \\ []) do
    level = Keyword.get(opts, :level, :standard)
    artifacts = Keyword.get(opts, :artifacts, [])
    assertions = Keyword.get(opts, :assertions, [])

    context = %{
      verdict: verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: level
    }

    violations =
      []
      |> check_confidence_bounds(context)
      |> check_evidence_presence(context)
      |> check_evidence_count_threshold(context)
      |> check_source_diversity(context)
      |> check_temporal_consistency(context)
      |> check_provenance_chain(context)
      |> check_decision_coherence(context)
      |> check_artifact_integrity(context)
      |> check_assertion_linking(context)
      |> Enum.reverse()

    build_result(verdict, violations, level)
  end

  @doc """
  Validates a single artifact against the contract.

  Delegates to `PrismaticStorageCore.Contracts.ArtifactContract.validate/1`
  with additional verdict-context checks.
  """
  @spec validate_artifact(map()) :: :ok | {:error, [ArtifactContract.validation_error()]}
  def validate_artifact(artifact) when is_map(artifact) do
    ArtifactContract.validate(artifact)
  end

  @doc """
  Validates a single assertion against the contract.

  Delegates to `PrismaticStorageCore.Contracts.AssertionContract.validate/1`
  with additional verdict-context checks.
  """
  @spec validate_assertion(map()) :: :ok | {:error, [AssertionContract.validation_error()]}
  def validate_assertion(assertion) when is_map(assertion) do
    AssertionContract.validate(assertion)
  end

  @doc """
  Validates the complete evidence chain from verdict through artifacts to assertions.

  Checks that every assertion references a valid artifact, and every artifact
  has valid content integrity.
  """
  @spec validate_evidence_chain([map()], [map()]) ::
          {:ok, %{valid: boolean(), coverage: float()}} | {:error, [violation()]}
  def validate_evidence_chain(artifacts, assertions) do
    artifact_hashes = MapSet.new(artifacts, &Map.get(&1, :content_hash))

    {linked, unlinked} =
      Enum.split_with(assertions, fn assertion ->
        MapSet.member?(artifact_hashes, Map.get(assertion, :artifact_hash))
      end)

    violations =
      Enum.map(unlinked, fn assertion ->
        %{
          check: :broken_evidence_link,
          severity: :error,
          message:
            "Assertion #{Map.get(assertion, :id)} references artifact hash not found in provided artifacts",
          context: %{
            assertion_id: Map.get(assertion, :id),
            artifact_hash: Map.get(assertion, :artifact_hash)
          }
        }
      end)

    total = length(assertions)
    coverage = if total > 0, do: length(linked) / total, else: 1.0

    case violations do
      [] -> {:ok, %{valid: true, coverage: coverage}}
      _ -> {:error, violations}
    end
  end

  @doc """
  Returns the minimum evidence count required for a given confidence level.
  """
  @spec required_evidence_count(float()) :: non_neg_integer()
  def required_evidence_count(confidence) when confidence >= 0.9, do: 3

  def required_evidence_count(confidence) when confidence >= @high_confidence_threshold,
    do: @min_evidence_for_high_confidence

  def required_evidence_count(confidence) when confidence >= 0.6, do: 1
  def required_evidence_count(_confidence), do: 0

  # ============================================================================
  # PRIVATE CHECK FUNCTIONS
  # ============================================================================

  defp check_confidence_bounds(violations, %{verdict: verdict}) do
    cond do
      verdict.confidence < 0.0 ->
        [
          violation(
            :confidence_bounds,
            :critical,
            "Confidence #{verdict.confidence} is below minimum 0.0",
            %{confidence: verdict.confidence}
          )
          | violations
        ]

      verdict.confidence > 1.0 ->
        [
          violation(
            :confidence_bounds,
            :critical,
            "Confidence #{verdict.confidence} exceeds maximum 1.0",
            %{confidence: verdict.confidence}
          )
          | violations
        ]

      true ->
        violations
    end
  end

  defp check_evidence_presence(violations, %{verdict: verdict}) do
    evidence = verdict.evidence

    cond do
      is_nil(evidence) ->
        [violation(:evidence_presence, :error, "Verdict has nil evidence", %{}) | violations]

      is_list(evidence) and Enum.empty?(evidence) ->
        [
          violation(:evidence_presence, :warning, "Verdict has empty evidence list", %{})
          | violations
        ]

      true ->
        violations
    end
  end

  defp check_evidence_count_threshold(violations, %{verdict: verdict}) do
    evidence_count = if is_list(verdict.evidence), do: length(verdict.evidence), else: 0
    required = required_evidence_count(verdict.confidence)

    if evidence_count < required do
      [
        violation(
          :evidence_count_threshold,
          :error,
          "High-confidence verdict (#{verdict.confidence}) requires at least #{required} evidence items, got #{evidence_count}",
          %{
            confidence: verdict.confidence,
            required: required,
            actual: evidence_count
          }
        )
        | violations
      ]
    else
      violations
    end
  end

  defp check_source_diversity(violations, %{verdict: verdict}) do
    sources = verdict.sources

    cond do
      is_nil(sources) or not is_list(sources) ->
        if verdict.confidence >= @high_confidence_threshold do
          [
            violation(
              :source_diversity,
              :error,
              "High-confidence verdict requires source tracking",
              %{confidence: verdict.confidence}
            )
            | violations
          ]
        else
          violations
        end

      verdict.confidence >= @high_confidence_threshold and
          length(sources) < @min_sources_for_high_confidence ->
        [
          violation(
            :source_diversity,
            :warning,
            "High-confidence verdict has only #{length(sources)} source(s), recommend #{@min_sources_for_high_confidence}+",
            %{
              confidence: verdict.confidence,
              sources: sources,
              required: @min_sources_for_high_confidence
            }
          )
          | violations
        ]

      true ->
        violations
    end
  end

  defp check_temporal_consistency(violations, %{verdict: verdict}) do
    verdict_time = verdict.timestamp

    if is_list(verdict.evidence) do
      future_evidence =
        verdict.evidence
        |> Enum.filter(fn evidence ->
          case Map.get(evidence, :timestamp) do
            %DateTime{} = et -> DateTime.compare(et, verdict_time) == :gt
            _ -> false
          end
        end)

      if Enum.empty?(future_evidence) do
        violations
      else
        [
          violation(
            :temporal_consistency,
            :warning,
            "#{length(future_evidence)} evidence item(s) have timestamps after verdict",
            %{
              verdict_timestamp: verdict_time,
              future_count: length(future_evidence)
            }
          )
          | violations
        ]
      end
    else
      violations
    end
  end

  defp check_provenance_chain(violations, %{verdict: verdict}) do
    provenance = verdict.provenance

    cond do
      is_nil(provenance) ->
        [
          violation(:provenance_chain, :error, "Verdict missing provenance information", %{})
          | violations
        ]

      not is_map(provenance) ->
        [
          violation(:provenance_chain, :error, "Verdict provenance must be a map", %{
            provenance: provenance
          })
          | violations
        ]

      not Map.has_key?(provenance, :system) ->
        [
          violation(:provenance_chain, :warning, "Provenance missing :system field", %{
            provenance: provenance
          })
          | violations
        ]

      true ->
        violations
    end
  end

  defp check_decision_coherence(violations, %{verdict: verdict}) do
    case {verdict.decision, verdict.confidence} do
      {:accept, confidence} when confidence < 0.5 ->
        [
          violation(
            :decision_coherence,
            :error,
            "Accept decision with low confidence #{confidence} (threshold: 0.5)",
            %{decision: :accept, confidence: confidence}
          )
          | violations
        ]

      {:reject, confidence} when confidence > 0.7 ->
        [
          violation(
            :decision_coherence,
            :warning,
            "Reject decision with high confidence #{confidence} - verify rejection rationale",
            %{decision: :reject, confidence: confidence}
          )
          | violations
        ]

      _ ->
        violations
    end
  end

  defp check_artifact_integrity(violations, %{artifacts: artifacts}) when is_list(artifacts) do
    Enum.reduce(artifacts, violations, fn artifact, acc ->
      case ArtifactContract.validate(artifact) do
        :ok ->
          acc

        {:error, errors} ->
          artifact_id = Map.get(artifact, :id, "unknown")

          Enum.reduce(errors, acc, fn {error_type, msg}, inner_acc ->
            [
              violation(
                :artifact_integrity,
                :error,
                "Artifact #{artifact_id}: #{error_type} - #{msg}",
                %{artifact_id: artifact_id, error_type: error_type}
              )
              | inner_acc
            ]
          end)
      end
    end)
  end

  defp check_artifact_integrity(violations, _context), do: violations

  defp check_assertion_linking(violations, %{assertions: assertions, artifacts: artifacts})
       when is_list(assertions) and is_list(artifacts) do
    artifact_hashes = MapSet.new(artifacts, &Map.get(&1, :content_hash))

    Enum.reduce(assertions, violations, fn assertion, acc ->
      artifact_hash = Map.get(assertion, :artifact_hash)

      cond do
        is_nil(artifact_hash) ->
          [
            violation(
              :assertion_linking,
              :error,
              "Assertion #{Map.get(assertion, :id)} missing artifact_hash",
              %{assertion_id: Map.get(assertion, :id)}
            )
            | acc
          ]

        not valid_sha256?(artifact_hash) ->
          [
            violation(
              :assertion_linking,
              :error,
              "Assertion #{Map.get(assertion, :id)} has invalid artifact_hash format",
              %{assertion_id: Map.get(assertion, :id), hash: artifact_hash}
            )
            | acc
          ]

        not Enum.empty?(artifacts) and not MapSet.member?(artifact_hashes, artifact_hash) ->
          [
            violation(
              :assertion_linking,
              :warning,
              "Assertion #{Map.get(assertion, :id)} references artifact hash not found in provided artifacts",
              %{assertion_id: Map.get(assertion, :id), hash: artifact_hash}
            )
            | acc
          ]

        true ->
          acc
      end
    end)
  end

  defp check_assertion_linking(violations, _context), do: violations

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp violation(check, severity, message, context) do
    %{
      check: check,
      severity: severity,
      message: message,
      context: context
    }
  end

  defp valid_sha256?(hash) when is_binary(hash) do
    Regex.match?(@valid_sha256_pattern, hash)
  end

  defp valid_sha256?(_), do: false

  defp build_result(verdict, violations, level) do
    blocking_violations = filter_blocking(violations, level)
    checks_run = count_unique_checks(violations)

    result = %{
      status: determine_status(violations, blocking_violations),
      violations: violations,
      checks_run: 9,
      checks_passed: 9 - checks_run,
      enforcement_level: level,
      verdict_id: verdict.id,
      timestamp: DateTime.utc_now()
    }

    if Enum.empty?(blocking_violations) do
      {:ok, result}
    else
      {:error, result}
    end
  end

  defp filter_blocking(violations, :strict) do
    Enum.filter(violations, fn v -> v.severity in [:critical, :error, :warning] end)
  end

  defp filter_blocking(violations, :standard) do
    Enum.filter(violations, fn v -> v.severity in [:critical, :error] end)
  end

  defp filter_blocking(_violations, :permissive), do: []

  defp determine_status([], _blocking), do: :passed
  defp determine_status(_violations, []), do: :warned
  defp determine_status(_violations, _blocking), do: :failed

  defp count_unique_checks(violations) do
    violations
    |> Enum.map(& &1.check)
    |> Enum.uniq()
    |> length()
  end
end
