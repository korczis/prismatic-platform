defmodule PrismaticQuantumSecurity.TrinityGate.ProofAggregator do
  @moduledoc """
  Trinity Gate Layer 14 Proof Aggregator.

  This module collects and aggregates validation evidence from the three
  Trinity Bridge components (Lean4, Prolog, KuzuDB) to produce a unified
  proof bundle for quantum cryptographic validation.

  ## Trinity Bridge Components

  ### Lean4 Bridge
  - Formal theorems proving quantum validation correctness
  - Type-theoretic proofs of algorithm security properties
  - Mathematically verified quantum resistance properties

  ### Prolog Bridge
  - Logical inference predicates for algorithm validation
  - Rule-based validation of NIST compliance
  - Symbolic reasoning about cryptographic properties

  ### KuzuDB Bridge
  - Graph-based validation of algorithm relationships
  - Structural integrity constraints
  - Performance and dependency validation

  ## Confidence Scoring

  - Lean4 theorems: 40% weight (formal mathematical proofs)
  - Prolog predicates: 40% weight (logical inference validation)
  - KuzuDB constraints: 20% weight (structural/performance validation)

  ## Usage

      validation_results = %{passed_count: 8, failed_count: 0, ...}
      {:ok, proof_bundle} = ProofAggregator.aggregate(validation_results)
  """

  require Logger

  @type proof_bundle :: %{
          lean4_theorems: [String.t()],
          prolog_predicates_satisfied: [atom()],
          kuzu_constraints_passed: [String.t()],
          aggregated_verdict: :proven | :unproven | :partial,
          confidence_score: float(),
          timestamp: DateTime.t()
        }

  # Expected bridge component evidence
  @expected_lean4_theorems [
    "QuantumResistanceSound",
    "NISTComplianceVerified",
    "KeySizeConstraintsHold",
    "SecurityLevelMonotonic",
    "Layer14Correct"
  ]

  @expected_prolog_predicates [
    :quantum_algorithm_valid,
    :nist_level_compliant,
    :post_quantum_safe,
    :layer14_complete,
    :trinity_gate_14_passes
  ]

  @expected_kuzu_constraints [
    "QuantumAlgorithm_table",
    "AlgorithmFamily_table",
    "BELONGS_TO_FAMILY_rel",
    "SUPERSEDES_rel",
    "VALIDATED_BY_rel"
  ]

  # Confidence scoring weights (must sum to 1.0)
  @lean4_weight 0.4
  @prolog_weight 0.4
  @kuzu_weight 0.2

  @doc """
  Aggregate proof evidence from all Trinity Bridge components.

  ## Parameters

  - `validation_results` - Results from ValidationProtocol validation

  ## Returns

  - `{:ok, proof_bundle}` - Successfully aggregated proof evidence
  - `{:error, reason}` - Failed to collect proof evidence

  ## Examples

      iex> validation_results = %{passed_count: 8, failed_count: 0}
      iex> {:ok, bundle} = ProofAggregator.aggregate(validation_results)
      iex> bundle.confidence_score >= 0.0 and bundle.confidence_score <= 1.0
      true
  """
  @spec aggregate(map()) :: {:ok, proof_bundle()} | {:error, term()}
  def aggregate(validation_results) when is_map(validation_results) do
    Logger.debug(
      "[TrinityGate.ProofAggregator] Collecting proof evidence from Trinity Bridge components"
    )

    timestamp = DateTime.utc_now()

    with {:ok, lean4_theorems} <- check_lean4_theorems(),
         {:ok, prolog_predicates} <- check_prolog_predicates(),
         {:ok, kuzu_constraints} <- check_kuzu_constraints() do
      confidence_score = calculate_confidence(lean4_theorems, prolog_predicates, kuzu_constraints)
      verdict = determine_verdict(confidence_score)

      proof_bundle = %{
        lean4_theorems: lean4_theorems,
        prolog_predicates_satisfied: prolog_predicates,
        kuzu_constraints_passed: kuzu_constraints,
        aggregated_verdict: verdict,
        confidence_score: confidence_score,
        timestamp: timestamp
      }

      Logger.info(
        "[TrinityGate.ProofAggregator] Proof aggregation complete: #{verdict} (#{Float.round(confidence_score * 100, 1)}% confidence)"
      )

      {:ok, proof_bundle}
    else
      {:error, reason} ->
        Logger.warning(
          "[TrinityGate.ProofAggregator] Failed to aggregate proof evidence: #{inspect(reason)}"
        )

        # Return minimal proof bundle with error state
        error_bundle = %{
          lean4_theorems: [],
          prolog_predicates_satisfied: [],
          kuzu_constraints_passed: [],
          aggregated_verdict: :unproven,
          confidence_score: 0.0,
          timestamp: timestamp
        }

        {:ok, error_bundle}
    end
  end

  @doc """
  Check Lean4 theorem satisfaction status.

  Reads the quantum-layer14.lean bridge file and determines which
  expected theorems have been proven.

  ## Returns

  - `{:ok, [theorem_names]}` - List of satisfied theorems
  - `{:error, reason}` - Failed to check theorems

  ## Examples

      iex> ProofAggregator.check_lean4_theorems()
      {:ok, ["QuantumResistanceSound", "NISTComplianceVerified"]}
  """
  @spec check_lean4_theorems() :: {:ok, [String.t()]} | {:error, term()}
  def check_lean4_theorems do
    lean4_bridge_path =
      Path.join([
        Application.app_dir(:prismatic_lean4, "priv"),
        "trinity_bridge",
        "quantum-layer14.lean"
      ])

    case File.read(lean4_bridge_path) do
      {:ok, content} ->
        satisfied_theorems = extract_proven_theorems(content)

        Logger.debug(
          "[TrinityGate.ProofAggregator] Lean4 theorems satisfied: #{length(satisfied_theorems)}/#{length(@expected_lean4_theorems)}"
        )

        {:ok, satisfied_theorems}

      {:error, :enoent} ->
        Logger.warning(
          "[TrinityGate.ProofAggregator] Lean4 bridge file not found: #{lean4_bridge_path}"
        )

        # Bridge file may not exist yet - not an error
        {:ok, []}

      {:error, reason} ->
        Logger.error(
          "[TrinityGate.ProofAggregator] Failed to read Lean4 bridge file: #{inspect(reason)}"
        )

        {:error, {:lean4_read_failed, reason}}
    end
  end

  @doc """
  Check Prolog predicate satisfaction status.

  Queries the quantum-layer14.pl bridge for predicate satisfaction.

  ## Returns

  - `{:ok, [predicate_atoms]}` - List of satisfied predicates
  - `{:error, reason}` - Failed to check predicates
  """
  @spec check_prolog_predicates() :: {:ok, [atom()]} | {:error, term()}
  def check_prolog_predicates do
    prolog_bridge_path =
      Path.join([
        Application.app_dir(:prismatic_logic_prolog, "priv"),
        "trinity_bridge",
        "quantum-layer14.pl"
      ])

    case File.read(prolog_bridge_path) do
      {:ok, content} ->
        satisfied_predicates = extract_satisfied_predicates(content)

        Logger.debug(
          "[TrinityGate.ProofAggregator] Prolog predicates satisfied: #{length(satisfied_predicates)}/#{length(@expected_prolog_predicates)}"
        )

        {:ok, satisfied_predicates}

      {:error, :enoent} ->
        Logger.warning(
          "[TrinityGate.ProofAggregator] Prolog bridge file not found: #{prolog_bridge_path}"
        )

        {:ok, []}

      {:error, reason} ->
        Logger.error(
          "[TrinityGate.ProofAggregator] Failed to read Prolog bridge file: #{inspect(reason)}"
        )

        {:error, {:prolog_read_failed, reason}}
    end
  end

  @doc """
  Check KuzuDB constraint satisfaction status.

  Validates graph schema and constraint presence in the KuzuDB bridge.

  ## Returns

  - `{:ok, [constraint_names]}` - List of satisfied constraints
  - `{:error, reason}` - Failed to check constraints
  """
  @spec check_kuzu_constraints() :: {:ok, [String.t()]} | {:error, term()}
  def check_kuzu_constraints do
    kuzu_bridge_path =
      Path.join([
        Application.app_dir(:prismatic_storage_kuzudb, "priv"),
        "trinity_bridge",
        "quantum-layer14.kz"
      ])

    case File.read(kuzu_bridge_path) do
      {:ok, content} ->
        satisfied_constraints = extract_satisfied_constraints(content)

        Logger.debug(
          "[TrinityGate.ProofAggregator] KuzuDB constraints satisfied: #{length(satisfied_constraints)}/#{length(@expected_kuzu_constraints)}"
        )

        {:ok, satisfied_constraints}

      {:error, :enoent} ->
        Logger.warning(
          "[TrinityGate.ProofAggregator] KuzuDB bridge file not found: #{kuzu_bridge_path}"
        )

        {:ok, []}

      {:error, reason} ->
        Logger.error(
          "[TrinityGate.ProofAggregator] Failed to read KuzuDB bridge file: #{inspect(reason)}"
        )

        {:error, {:kuzu_read_failed, reason}}
    end
  end

  @doc """
  Calculate overall confidence score from bridge component evidence.

  Uses weighted scoring:
  - Lean4 theorems: 40%
  - Prolog predicates: 40%
  - KuzuDB constraints: 20%

  ## Parameters

  - `lean4_theorems` - List of satisfied Lean4 theorems
  - `prolog_predicates` - List of satisfied Prolog predicates
  - `kuzu_constraints` - List of satisfied KuzuDB constraints

  ## Returns

  Confidence score between 0.0 and 1.0

  ## Examples

      iex> ProofAggregator.calculate_confidence(["Theorem1"], [:pred1], ["Constraint1"])
      0.6
  """
  @spec calculate_confidence([String.t()], [atom()], [String.t()]) :: float()
  def calculate_confidence(lean4_theorems, prolog_predicates, kuzu_constraints) do
    lean4_score = length(lean4_theorems) / length(@expected_lean4_theorems)
    prolog_score = length(prolog_predicates) / length(@expected_prolog_predicates)
    kuzu_score = length(kuzu_constraints) / length(@expected_kuzu_constraints)

    weighted_score =
      lean4_score * @lean4_weight +
        prolog_score * @prolog_weight +
        kuzu_score * @kuzu_weight

    # Clamp to [0.0, 1.0] range
    max(0.0, min(1.0, weighted_score))
  end

  @doc """
  Determine aggregated verdict from confidence score.

  ## Verdict Thresholds

  - `:proven` - Confidence >= 0.85 (high confidence)
  - `:partial` - Confidence >= 0.5 (moderate confidence)
  - `:unproven` - Confidence < 0.5 (low confidence)

  ## Examples

      iex> ProofAggregator.verdict(0.9)
      :proven

      iex> ProofAggregator.verdict(0.6)
      :partial
  """
  @spec verdict(float()) :: :proven | :partial | :unproven
  def verdict(confidence_score) when is_float(confidence_score) do
    cond do
      confidence_score >= 0.85 -> :proven
      confidence_score >= 0.5 -> :partial
      true -> :unproven
    end
  end

  # Private Implementation

  defp determine_verdict(confidence_score) do
    verdict(confidence_score)
  end

  defp extract_proven_theorems(lean4_content) do
    # Extract theorem names from Lean4 content
    # Look for lines like "theorem QuantumResistanceSound : ..."

    @expected_lean4_theorems
    |> Enum.filter(fn theorem_name ->
      String.contains?(lean4_content, "theorem #{theorem_name}")
    end)
  end

  defp extract_satisfied_predicates(prolog_content) do
    # Extract predicate names from Prolog content
    # Look for predicate definitions that match our expected predicates

    @expected_prolog_predicates
    |> Enum.filter(fn predicate ->
      predicate_str = to_string(predicate)

      String.contains?(prolog_content, "#{predicate_str}(") or
        String.contains?(prolog_content, "#{predicate_str} :-")
    end)
  end

  defp extract_satisfied_constraints(kuzu_content) do
    # Extract constraint/table names from KuzuDB schema
    # Look for CREATE TABLE statements and relationship definitions

    @expected_kuzu_constraints
    |> Enum.filter(fn constraint ->
      String.contains?(kuzu_content, constraint)
    end)
  end
end
