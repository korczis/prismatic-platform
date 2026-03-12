defmodule PrismaticQuantumSecurity.TrinityGate.Layer14Report do
  @moduledoc """
  Trinity Gate Layer 14 Validation Report Structure and Builder.

  This module defines the structured output format for Layer 14 quantum
  cryptographic validation results and provides utilities for building,
  serializing, and analyzing validation reports.

  ## Report Structure

  A Layer14Report contains:
  - Validation metadata (layer, timestamp, duration)
  - Algorithm validation results from ValidationProtocol
  - Proof bundle from ProofAggregator
  - Overall verdict and summary information

  ## Usage

      validation_results = %{algorithms_validated: 8, passed_count: 8, ...}
      proof_bundle = %{lean4_theorems: [...], prolog_predicates_satisfied: [...], ...}
      metadata = %{validator_version: "1.0.0", environment: :prod}

      report = Layer14Report.build(validation_results, proof_bundle, metadata)
      json_string = Layer14Report.to_json(report)
      passed = Layer14Report.passed?(report)
  """

  @type proof_bundle :: %{
          lean4_theorems: [String.t()],
          prolog_predicates_satisfied: [atom()],
          kuzu_constraints_passed: [String.t()],
          aggregated_verdict: :proven | :unproven | :partial,
          confidence_score: float(),
          timestamp: DateTime.t()
        }

  @type t :: %__MODULE__{
          layer: non_neg_integer(),
          timestamp: DateTime.t(),
          duration_ms: non_neg_integer(),
          algorithms_validated: non_neg_integer(),
          phases_passed: %{
            structural: non_neg_integer(),
            cryptographic: non_neg_integer(),
            quantum_resistance: non_neg_integer()
          },
          validation_results: map(),
          proof_bundle: proof_bundle(),
          overall_verdict: :passed | :failed | :partial,
          metadata: map()
        }

  @enforce_keys [:layer, :timestamp, :validation_results, :proof_bundle, :overall_verdict]
  defstruct [
    :layer,
    :timestamp,
    :duration_ms,
    :algorithms_validated,
    :phases_passed,
    :validation_results,
    :proof_bundle,
    :overall_verdict,
    :metadata
  ]

  @doc """
  Build a complete Layer 14 validation report.

  ## Parameters

  - `validation_results` - Results from ValidationProtocol.run_full_validation/1
  - `proof_bundle` - Aggregated proof evidence from ProofAggregator
  - `metadata` - Additional context information (validator version, environment, etc.)

  ## Returns

  Complete Layer14Report struct

  ## Examples

      iex> validation_results = %{passed_count: 8, failed_count: 0, ...}
      iex> proof_bundle = %{aggregated_verdict: :proven, confidence_score: 0.95, ...}
      iex> metadata = %{validator_version: "1.0.0"}
      iex> Layer14Report.build(validation_results, proof_bundle, metadata)
      %Layer14Report{overall_verdict: :passed, ...}
  """
  @spec build(map(), proof_bundle(), map()) :: t()
  def build(validation_results, proof_bundle, metadata \\ %{}) do
    timestamp = DateTime.utc_now()

    # Calculate phase-wise pass counts
    phases_passed = calculate_phases_passed(validation_results)

    # Determine overall verdict
    overall_verdict = determine_overall_verdict(validation_results, proof_bundle)

    %__MODULE__{
      layer: 14,
      timestamp: timestamp,
      duration_ms: Map.get(validation_results, :total_duration_ms, 0),
      algorithms_validated: Map.get(validation_results, :algorithms_validated, 0),
      phases_passed: phases_passed,
      validation_results: validation_results,
      proof_bundle: proof_bundle,
      overall_verdict: overall_verdict,
      metadata: Map.merge(default_metadata(), metadata)
    }
  end

  @doc """
  Check if the Layer 14 validation passed overall.

  ## Parameters

  - `report` - Layer14Report struct

  ## Returns

  `true` if validation passed, `false` otherwise

  ## Examples

      iex> report = %Layer14Report{overall_verdict: :passed}
      iex> Layer14Report.passed?(report)
      true

      iex> report = %Layer14Report{overall_verdict: :failed}
      iex> Layer14Report.passed?(report)
      false
  """
  @spec passed?(t()) :: boolean()
  def passed?(%__MODULE__{overall_verdict: :passed}), do: true
  def passed?(%__MODULE__{overall_verdict: :partial}), do: true
  def passed?(%__MODULE__{overall_verdict: :failed}), do: false

  @doc """
  Generate a human-readable summary of the validation report.

  ## Parameters

  - `report` - Layer14Report struct

  ## Returns

  One-line summary string

  ## Examples

      iex> Layer14Report.summary(report)
      "Trinity Gate Layer 14: PASSED (8/8 algorithms, 95% confidence, 42ms)"
  """
  @spec summary(t()) :: String.t()
  def summary(%__MODULE__{} = report) do
    verdict_str =
      case report.overall_verdict do
        :passed -> "PASSED"
        :failed -> "FAILED"
        :partial -> "PARTIAL"
      end

    confidence_str =
      case report.proof_bundle.confidence_score do
        score when is_float(score) -> "#{round(score * 100)}% confidence"
        _ -> "unknown confidence"
      end

    passed_count = Map.get(report.validation_results, :passed_count, 0)
    total_count = report.algorithms_validated || 0

    "Trinity Gate Layer 14: #{verdict_str} (#{passed_count}/#{total_count} algorithms, #{confidence_str}, #{report.duration_ms}ms)"
  end

  @doc """
  Serialize the report to JSON string.

  ## Parameters

  - `report` - Layer14Report struct

  ## Returns

  JSON string representation of the report

  ## Examples

      iex> json = Layer14Report.to_json(report)
      iex> String.contains?(json, "overall_verdict")
      true
  """
  @spec to_json(t()) :: String.t()
  def to_json(%__MODULE__{} = report) do
    # Convert struct to map for JSON serialization
    report_map = %{
      layer: report.layer,
      timestamp: DateTime.to_iso8601(report.timestamp),
      duration_ms: report.duration_ms,
      algorithms_validated: report.algorithms_validated,
      phases_passed: report.phases_passed,
      validation_summary: %{
        passed_count: report.validation_results[:passed_count] || 0,
        failed_count: report.validation_results[:failed_count] || 0,
        total_duration_ms: report.validation_results[:total_duration_ms] || 0
      },
      proof_bundle: %{
        lean4_theorems_count: length(report.proof_bundle.lean4_theorems || []),
        prolog_predicates_count: length(report.proof_bundle.prolog_predicates_satisfied || []),
        kuzu_constraints_count: length(report.proof_bundle.kuzu_constraints_passed || []),
        aggregated_verdict: report.proof_bundle.aggregated_verdict,
        confidence_score: report.proof_bundle.confidence_score,
        timestamp: DateTime.to_iso8601(report.proof_bundle.timestamp)
      },
      overall_verdict: report.overall_verdict,
      metadata: report.metadata
    }

    Jason.encode!(report_map)
  rescue
    Jason.EncodeError -> "{\"error\": \"Failed to encode report to JSON\"}"
  end

  @doc """
  Get detailed phase statistics from the report.

  ## Parameters

  - `report` - Layer14Report struct

  ## Returns

  Map with detailed phase analysis

  ## Examples

      iex> stats = Layer14Report.phase_statistics(report)
      iex> stats.structural_pass_rate
      1.0
  """
  @spec phase_statistics(t()) :: map()
  def phase_statistics(%__MODULE__{} = report) do
    total = report.algorithms_validated

    %{
      structural_pass_rate: safe_divide(report.phases_passed.structural, total),
      cryptographic_pass_rate: safe_divide(report.phases_passed.cryptographic, total),
      quantum_resistance_pass_rate: safe_divide(report.phases_passed.quantum_resistance, total),
      overall_pass_rate: safe_divide(report.validation_results[:passed_count] || 0, total),
      total_algorithms: total
    }
  end

  @doc """
  Check if report indicates a critical failure requiring immediate attention.

  ## Parameters

  - `report` - Layer14Report struct

  ## Returns

  `true` if critical failure detected, `false` otherwise
  """
  @spec critical_failure?(t()) :: boolean()
  def critical_failure?(%__MODULE__{} = report) do
    # Critical failure conditions
    cond do
      # No algorithms validated (system failure)
      report.algorithms_validated == 0 -> true
      # All algorithms failed validation
      report.validation_results[:passed_count] == 0 and report.algorithms_validated > 0 -> true
      # Proof bundle confidence extremely low
      report.proof_bundle.confidence_score < 0.3 -> true
      # Overall verdict is failed
      report.overall_verdict == :failed -> true
      # Otherwise not critical
      true -> false
    end
  end

  # Private Implementation

  defp calculate_phases_passed(validation_results) do
    results = Map.get(validation_results, :results, [])

    %{
      structural: count_phase_passes(results, :structural),
      cryptographic: count_phase_passes(results, :cryptographic),
      quantum_resistance: count_phase_passes(results, :quantum_resistance)
    }
  end

  defp count_phase_passes(results, phase_name) do
    results
    |> Enum.count(fn result ->
      case get_in(result, [:phases, phase_name]) do
        :passed -> true
        _ -> false
      end
    end)
  end

  defp determine_overall_verdict(validation_results, proof_bundle) do
    validation_passed = (validation_results[:failed_count] || 0) == 0
    proof_verdict = proof_bundle.aggregated_verdict

    case {validation_passed, proof_verdict} do
      {true, :proven} -> :passed
      {true, :partial} -> :partial
      {true, :unproven} -> :partial
      {false, _} -> :failed
    end
  end

  defp default_metadata do
    %{
      validator_version: "1.0.0",
      trinity_gate_layer: 14,
      quantum_security_app_version:
        Application.spec(:prismatic_quantum_security, :vsn) |> to_string(),
      elixir_version: System.version(),
      generated_by: "PrismaticQuantumSecurity.TrinityGate.Layer14"
    }
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator
end
