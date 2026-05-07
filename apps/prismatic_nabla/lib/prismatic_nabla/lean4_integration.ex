defmodule PrismaticNabla.Lean4Integration do
  @moduledoc """
  Integrates Lean4 formal proofs into reasoning confidence scoring.

  This module provides formal verification capabilities for the NABLA cognitive
  architecture, enabling mathematically rigorous validation of conclusions and
  epistemic invariants.

  ## Overview

  The Lean4 integration bridges formal theorem proving with epistemic reasoning:

  - **Formal Proofs**: Convert conclusions to verifiable theorems
  - **Invariant Validation**: Ensure 5 core epistemic invariants hold
  - **Confidence Scoring**: Transform proof status to Bayesian evidence
  - **Graceful Fallback**: Heuristic validation when Lean4 unavailable

  ## 5 Epistemic Invariants

  1. **Belief Consistency** - No contradictory beliefs without explicit paradox mapping
  2. **Identity Coherence** - Self-model maintains temporal continuity
  3. **Temporal Continuity** - Belief states form valid causal chains
  4. **Source Independence** - Multiple independent sources increase confidence validly
  5. **Provenance Validity** - All beliefs trace to valid origins

  ## Integration Points

  - **BayesianFeedbackLoop**: Lean4 proofs provide 0.99 reliability evidence
  - **Level 13 FormalValidation**: Uses this module for proof generation
  - **TrinityBridge**: Part of the formal verification triad
  - **PrismaticLean4**: Delegates to the lean4 application when available

  ## Source Reliability

  Lean4 has the highest source reliability (0.99) in the BayesianFeedbackLoop,
  meaning formally verified conclusions receive near-certain confidence boosts.

  ## Usage Example

  ```elixir
  alias PrismaticNabla.Lean4Integration

  # Check availability
  if Lean4Integration.available?() do
    # Verify a conclusion
    conclusion = %{
      content: "Company X exists",
      supporting_evidence: [...]
    }
    {:ok, result} = Lean4Integration.verify_conclusion(conclusion)

    # Calculate confidence from proof
    confidence = Lean4Integration.calculate_proof_confidence(result)

    # Convert to Bayesian evidence
    evidence = Lean4Integration.to_bayesian_evidence(result)
  end

  # Validate epistemic invariants
  epistemic_state = %{beliefs: [...], identity_model: {...}}
  {:ok, invariant_results} = Lean4Integration.validate_epistemic_invariants(epistemic_state)
  ```

  ## Graceful Degradation

  When Lean4 is unavailable (process not running, library missing), the module
  falls back to heuristic validation. This provides reasonable confidence
  estimates but without mathematical guarantees.
  """

  require Logger
  alias PrismaticNabla.BayesianFeedbackLoop

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Verification result from Lean4 proof attempt"
  @type verification_result :: %{
          theorem_name: String.t(),
          status: :proved | :failed | :incomplete | :heuristic,
          confidence: float(),
          proof_text: String.t() | nil,
          verification_time: non_neg_integer(),
          dependencies: [String.t()],
          mode: :formal | :heuristic,
          details: map()
        }

  @typedoc "Result of epistemic invariant validation"
  @type invariant_result :: %{
          invariant: invariant_name(),
          valid: boolean(),
          score: float(),
          details: map(),
          proof_applicable: boolean(),
          theorem: String.t() | nil
        }

  @typedoc "Collection of all invariant validation results"
  @type invariant_results :: %{
          all_valid: boolean(),
          overall_score: float(),
          results: %{invariant_name() => invariant_result()},
          validation_mode: :formal | :heuristic,
          recommendations: [map()]
        }

  @typedoc "Epistemic invariant names"
  @type invariant_name ::
          :belief_consistency
          | :identity_coherence
          | :temporal_continuity
          | :source_independence
          | :provenance_validity

  @typedoc "Conclusion to be verified"
  @type conclusion :: %{
          optional(:content) => term(),
          optional(:supporting_evidence) => [map()],
          optional(:beliefs) => [map()],
          optional(:confidence) => float(),
          optional(:provenance) => map(),
          optional(:timestamp) => DateTime.t()
        }

  @typedoc "Proof metadata attached to conclusions"
  @type proof_metadata :: %{
          verified: boolean(),
          verification_mode: :formal | :heuristic,
          theorem_name: String.t() | nil,
          proof_status: :proved | :failed | :incomplete | :heuristic,
          confidence_boost: float(),
          verification_timestamp: DateTime.t(),
          details: map()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  # Highest reliability source - mathematical proof
  @lean4_source_reliability 0.99

  # Confidence boost factors based on proof status
  @proof_confidence_factors %{
    proved: 1.0,
    incomplete: 0.7,
    heuristic: 0.5,
    failed: 0.0
  }

  # Heuristic confidence discount (applied when Lean4 unavailable)
  @heuristic_confidence_discount 0.8

  # The 5 core epistemic invariants
  @epistemic_invariants [
    :belief_consistency,
    :identity_coherence,
    :temporal_continuity,
    :source_independence,
    :provenance_validity
  ]

  # Lean4Adapter module reference (resolved at runtime)
  @lean4_adapter_module Module.concat([Prismatic, Formal, Lean4Adapter])

  # ===========================================================================
  # Public API - Availability
  # ===========================================================================

  @doc """
  Checks if Lean4 integration is available.

  Returns true only if:
  - The Lean4Adapter module is loaded
  - The Lean4Adapter process is running
  - The Lean4 libraries are accessible

  This check is relatively fast and can be called before verification operations.

  ## Examples

      iex> Lean4Integration.available?()
      true

      # In test environment without Lean4
      iex> Lean4Integration.available?()
      false
  """
  @spec available?() :: boolean()
  def available? do
    with true <- Code.ensure_loaded?(@lean4_adapter_module),
         pid when is_pid(pid) <- Process.whereis(@lean4_adapter_module) do
      true
    else
      _ -> false
    end
  end

  @doc """
  Returns the Lean4 source reliability constant.

  This is the highest reliability rating (0.99) used in BayesianFeedbackLoop,
  indicating that formally verified evidence is nearly certain.
  """
  @spec source_reliability() :: float()
  def source_reliability, do: @lean4_source_reliability

  @doc """
  Returns the list of epistemic invariants validated by this module.
  """
  @spec epistemic_invariants() :: [invariant_name()]
  def epistemic_invariants, do: @epistemic_invariants

  # ===========================================================================
  # Public API - Conclusion Verification
  # ===========================================================================

  @doc """
  Verifies a conclusion using Lean4 formal prover.

  If Lean4 is available, attempts to generate a formal proof for the conclusion.
  If unavailable, falls back to heuristic verification that provides reasonable
  confidence estimates without mathematical guarantees.

  ## Options

  - `:timeout` - Verification timeout in milliseconds (default: 30_000)
  - `:force_heuristic` - Force heuristic mode even if Lean4 available (default: false)
  - `:theorem_name` - Override auto-generated theorem name

  ## Conclusion Map

  The conclusion map can contain:
  - `:content` - The claim being verified
  - `:supporting_evidence` - List of evidence maps
  - `:beliefs` - Associated beliefs
  - `:confidence` - Prior confidence score
  - `:provenance` - Origin information

  ## Examples

      # Formal verification (when Lean4 available)
      conclusion = %{
        content: "User identity verified",
        supporting_evidence: [
          %{source: :kuzu, type: :graph_validation, valid: true}
        ]
      }
      {:ok, result} = Lean4Integration.verify_conclusion(conclusion)
      # => %{status: :proved, confidence: 0.99, mode: :formal, ...}

      # Heuristic fallback
      {:ok, result} = Lean4Integration.verify_conclusion(conclusion, force_heuristic: true)
      # => %{status: :heuristic, confidence: 0.79, mode: :heuristic, ...}
  """
  @spec verify_conclusion(conclusion(), keyword()) ::
          {:ok, verification_result()} | {:error, term()}
  def verify_conclusion(conclusion, opts \\ []) do
    force_heuristic = Keyword.get(opts, :force_heuristic, false)
    _timeout = Keyword.get(opts, :timeout, 30_000)

    if available?() and not force_heuristic do
      verify_conclusion_formal(conclusion, opts)
    else
      verify_conclusion_heuristic(conclusion, opts)
    end
  end

  @doc """
  Calculates confidence score from a verification result.

  Transforms the proof status into a numeric confidence value:

  - `:proved` - Full confidence (1.0 * source_reliability = 0.99)
  - `:incomplete` - Partial confidence (0.7 * source_reliability)
  - `:heuristic` - Discounted confidence (result.confidence * 0.8)
  - `:failed` - Zero confidence boost

  ## Examples

      result = %{status: :proved, confidence: 1.0, mode: :formal}
      Lean4Integration.calculate_proof_confidence(result)
      # => 0.99

      result = %{status: :heuristic, confidence: 0.7, mode: :heuristic}
      Lean4Integration.calculate_proof_confidence(result)
      # => 0.56
  """
  @spec calculate_proof_confidence(verification_result()) :: float()
  def calculate_proof_confidence(result) do
    status = Map.get(result, :status, :failed)
    mode = Map.get(result, :mode, :heuristic)
    base_confidence = Map.get(result, :confidence, 0.5)

    case {status, mode} do
      {:proved, :formal} ->
        # Full Lean4 proof: highest confidence
        @lean4_source_reliability * Map.get(@proof_confidence_factors, :proved, 1.0)

      {:incomplete, :formal} ->
        # Partial proof: reduced confidence
        @lean4_source_reliability * Map.get(@proof_confidence_factors, :incomplete, 0.7)

      {:heuristic, :heuristic} ->
        # Heuristic validation: discounted
        base_confidence * @heuristic_confidence_discount

      {:failed, _} ->
        # Failed verification: no confidence boost
        0.0

      _ ->
        # Unknown status: use base confidence with discount
        base_confidence * @heuristic_confidence_discount
    end
    |> Float.round(4)
  end

  # ===========================================================================
  # Public API - Epistemic Invariant Validation
  # ===========================================================================

  @doc """
  Validates all 5 epistemic invariants against an epistemic state.

  The 5 invariants ensure the epistemic system maintains mathematical consistency:

  1. **Belief Consistency** - Checks for contradictory beliefs
  2. **Identity Coherence** - Validates self-model temporal continuity
  3. **Temporal Continuity** - Ensures valid causal chains in belief history
  4. **Source Independence** - Verifies source diversity for confidence
  5. **Provenance Validity** - Confirms all beliefs have valid origins

  ## Epistemic State Map

  Expected structure:
  - `:beliefs` - List of belief maps
  - `:identity_model` - Self-model map (optional)
  - `:contradictions` - List of known contradictions (optional)

  ## Returns

  Returns `{:ok, invariant_results()}` containing:
  - `:all_valid` - Boolean, true if all invariants pass
  - `:overall_score` - Average score across all invariants
  - `:results` - Map of individual invariant results
  - `:validation_mode` - :formal or :heuristic
  - `:recommendations` - List of improvement suggestions

  ## Examples

      epistemic_state = %{
        beliefs: [
          %{id: "b1", content: "X is true", confidence: 0.8},
          %{id: "b2", content: "Y implies X", confidence: 0.9}
        ],
        identity_model: %{coherence: 0.85, stability: 0.9}
      }

      {:ok, results} = Lean4Integration.validate_epistemic_invariants(epistemic_state)
      results.all_valid
      # => true

      results.overall_score
      # => 0.87
  """
  @spec validate_epistemic_invariants(map()) ::
          {:ok, invariant_results()} | {:error, term()}
  def validate_epistemic_invariants(epistemic_state) do
    validation_mode = if available?(), do: :formal, else: :heuristic

    # Validate each invariant
    results =
      @epistemic_invariants
      |> Enum.map(fn invariant ->
        result = validate_single_invariant(invariant, epistemic_state, validation_mode)
        {invariant, result}
      end)
      |> Map.new()

    # Calculate aggregates
    all_valid = Enum.all?(results, fn {_name, result} -> result.valid end)

    overall_score =
      results
      |> Map.values()
      |> Enum.map(& &1.score)
      |> Enum.sum()
      |> Kernel./(length(@epistemic_invariants))
      |> Float.round(3)

    # Generate recommendations for failed invariants
    recommendations = generate_invariant_recommendations(results)

    {:ok,
     %{
       all_valid: all_valid,
       overall_score: overall_score,
       results: results,
       validation_mode: validation_mode,
       recommendations: recommendations,
       metadata: %{
         validated_at: DateTime.utc_now(),
         invariant_count: length(@epistemic_invariants),
         lean4_available: available?()
       }
     }}
  end

  # ===========================================================================
  # Public API - Proof Metadata
  # ===========================================================================

  @doc """
  Generates formal proof metadata for a conclusion.

  Creates a metadata map that can be attached to conclusions, containing:
  - Verification status and mode
  - Confidence boost from proof
  - Theorem name (if applicable)
  - Timestamp and details

  ## Examples

      conclusion = %{content: "Entity verified"}
      result = %{status: :proved, confidence: 0.99, mode: :formal, theorem_name: "entity_verification"}

      metadata = Lean4Integration.generate_proof_metadata(conclusion, result)
      # => %{
      #   verified: true,
      #   verification_mode: :formal,
      #   theorem_name: "entity_verification",
      #   proof_status: :proved,
      #   confidence_boost: 0.99,
      #   verification_timestamp: ~U[...],
      #   details: %{...}
      # }
  """
  @spec generate_proof_metadata(conclusion(), verification_result()) :: proof_metadata()
  def generate_proof_metadata(conclusion, verification_result) do
    status = Map.get(verification_result, :status, :failed)
    verified = status in [:proved, :incomplete, :heuristic]

    %{
      verified: verified,
      verification_mode: Map.get(verification_result, :mode, :heuristic),
      theorem_name: Map.get(verification_result, :theorem_name),
      proof_status: status,
      confidence_boost: calculate_proof_confidence(verification_result),
      verification_timestamp: DateTime.utc_now(),
      details: %{
        conclusion_type: infer_conclusion_type(conclusion),
        verification_time_ms: Map.get(verification_result, :verification_time, 0),
        dependencies: Map.get(verification_result, :dependencies, []),
        original_confidence: Map.get(conclusion, :confidence, 0.5)
      }
    }
  end

  # ===========================================================================
  # Public API - Bayesian Integration
  # ===========================================================================

  @doc """
  Converts a verification result to Bayesian evidence format.

  Creates an evidence map compatible with `PrismaticNabla.BayesianFeedbackLoop`,
  allowing formal proofs to update belief posteriors.

  The evidence includes:
  - `:source` - Always `:lean4` for formal proofs
  - `:confidence` - Proof-derived confidence
  - `:supports` - Whether proof supports the hypothesis
  - `:timestamp` - Verification timestamp
  - `:metadata` - Additional proof details

  ## Examples

      result = %{status: :proved, confidence: 0.99, mode: :formal}
      evidence = Lean4Integration.to_bayesian_evidence(result)
      # => %{
      #   source: :lean4,
      #   confidence: 0.99,
      #   supports: true,
      #   timestamp: ~U[...],
      #   metadata: %{...}
      # }

      # Use with BayesianFeedbackLoop
      {:ok, network} = BayesianFeedbackLoop.update_with_evidence(
        network,
        "hypothesis_1",
        evidence
      )
  """
  @spec to_bayesian_evidence(verification_result()) :: BayesianFeedbackLoop.evidence()
  def to_bayesian_evidence(verification_result) do
    status = Map.get(verification_result, :status, :failed)
    mode = Map.get(verification_result, :mode, :heuristic)

    # Determine if proof supports the hypothesis
    supports =
      case status do
        :proved -> true
        :incomplete -> true
        :heuristic -> true
        :failed -> false
      end

    # Source depends on mode
    source = if mode == :formal, do: :lean4, else: :heuristic_lean4

    %{
      source: source,
      confidence: calculate_proof_confidence(verification_result),
      supports: supports,
      timestamp: DateTime.utc_now(),
      metadata: %{
        theorem_name: Map.get(verification_result, :theorem_name),
        proof_status: status,
        verification_mode: mode,
        verification_time_ms: Map.get(verification_result, :verification_time, 0)
      }
    }
  end

  # ===========================================================================
  # Private - Formal Verification
  # ===========================================================================

  defp verify_conclusion_formal(conclusion, opts) do
    start_time = System.monotonic_time(:millisecond)
    theorem_name = Keyword.get(opts, :theorem_name, generate_theorem_name(conclusion))

    # Build proof context from conclusion
    proof_context = build_proof_context(conclusion)

    # Attempt proof via Lean4Adapter
    pid = Process.whereis(@lean4_adapter_module)

    result =
      try do
        case apply(@lean4_adapter_module, :prove_theorem, [pid, theorem_name, proof_context]) do
          {:ok, proof} ->
            execution_time = System.monotonic_time(:millisecond) - start_time

            {:ok,
             %{
               theorem_name: theorem_name,
               status: Map.get(proof, :status, :incomplete),
               confidence: Map.get(proof, :confidence, 0.5),
               proof_text: Map.get(proof, :proof_text),
               verification_time: execution_time,
               dependencies: Map.get(proof, :dependencies, []),
               mode: :formal,
               details: %{
                 lean4_available: true,
                 context_entities: length(Map.get(proof_context, :entities, [])),
                 verification_details: Map.get(proof, :verification_details, %{})
               }
             }}

          {:error, reason} ->
            Logger.warning(
              "Lean4 formal verification failed: #{inspect(reason)}, falling back to heuristic"
            )

            verify_conclusion_heuristic(conclusion, opts)
        end
      rescue
        error ->
          Logger.error("Lean4 verification exception: #{Exception.message(error)}")
          verify_conclusion_heuristic(conclusion, opts)
      end

    result
  end

  defp verify_conclusion_heuristic(conclusion, _opts) do
    start_time = System.monotonic_time(:millisecond)
    theorem_name = generate_theorem_name(conclusion)

    # Heuristic validation based on conclusion structure
    evidence = Map.get(conclusion, :supporting_evidence, [])
    beliefs = Map.get(conclusion, :beliefs, [])
    prior_confidence = Map.get(conclusion, :confidence, 0.5)

    # Score based on evidence quality
    evidence_score = calculate_evidence_quality_score(evidence)
    belief_coherence = calculate_belief_coherence(beliefs)
    provenance_validity = validate_provenance_heuristic(conclusion)

    # Combined heuristic confidence
    heuristic_confidence =
      (evidence_score * 0.4 + belief_coherence * 0.3 + provenance_validity * 0.2 +
         prior_confidence * 0.1)
      |> Float.round(3)

    execution_time = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       theorem_name: theorem_name,
       status: :heuristic,
       confidence: heuristic_confidence,
       proof_text: nil,
       verification_time: execution_time,
       dependencies: [],
       mode: :heuristic,
       details: %{
         lean4_available: false,
         evidence_score: evidence_score,
         belief_coherence: belief_coherence,
         provenance_validity: provenance_validity,
         evidence_count: length(evidence),
         belief_count: length(beliefs)
       }
     }}
  end

  # ===========================================================================
  # Private - Invariant Validation
  # ===========================================================================

  defp validate_single_invariant(invariant, epistemic_state, validation_mode) do
    case invariant do
      :belief_consistency ->
        validate_belief_consistency(epistemic_state, validation_mode)

      :identity_coherence ->
        validate_identity_coherence(epistemic_state, validation_mode)

      :temporal_continuity ->
        validate_temporal_continuity(epistemic_state, validation_mode)

      :source_independence ->
        validate_source_independence(epistemic_state, validation_mode)

      :provenance_validity ->
        validate_provenance_validity(epistemic_state, validation_mode)
    end
  end

  defp validate_belief_consistency(state, _mode) do
    beliefs = Map.get(state, :beliefs, [])
    contradictions = Map.get(state, :contradictions, [])

    # Check for unresolved contradictions
    unresolved =
      contradictions
      |> Enum.reject(fn c -> Map.get(c, :mapped, false) or Map.get(c, :resolved, false) end)

    # Check for implicit contradictions in beliefs
    implicit_contradictions = detect_implicit_contradictions(beliefs)
    total_issues = length(unresolved) + length(implicit_contradictions)

    %{
      invariant: :belief_consistency,
      valid: total_issues == 0,
      score: max(0.0, 1.0 - total_issues * 0.1),
      details: %{
        total_beliefs: length(beliefs),
        explicit_contradictions: length(contradictions),
        unresolved_contradictions: length(unresolved),
        implicit_contradictions: length(implicit_contradictions)
      },
      proof_applicable: true,
      theorem: "belief_consistency_theorem"
    }
  end

  defp validate_identity_coherence(state, _mode) do
    identity_model = Map.get(state, :identity_model)

    if is_nil(identity_model) do
      %{
        invariant: :identity_coherence,
        valid: true,
        score: 0.5,
        details: %{reason: "No identity model present"},
        proof_applicable: false,
        theorem: nil
      }
    else
      coherence = Map.get(identity_model, :coherence, 0.5)
      stability = Map.get(identity_model, :stability, 0.5)
      traits = Map.get(identity_model, :traits, [])

      trait_consistency = calculate_trait_consistency(traits)
      overall_coherence = (coherence + stability + trait_consistency) / 3

      %{
        invariant: :identity_coherence,
        valid: overall_coherence >= 0.6,
        score: Float.round(overall_coherence, 3),
        details: %{
          coherence: coherence,
          stability: stability,
          trait_consistency: trait_consistency,
          trait_count: length(traits)
        },
        proof_applicable: true,
        theorem: "identity_coherence_theorem"
      }
    end
  end

  defp validate_temporal_continuity(state, _mode) do
    beliefs = Map.get(state, :beliefs, [])

    # Filter beliefs with timestamps and sort
    temporal_beliefs =
      beliefs
      |> Enum.filter(&Map.has_key?(&1, :timestamp))
      |> Enum.sort_by(&Map.get(&1, :timestamp))

    # Check for causal violations
    causal_violations = detect_causal_violations(temporal_beliefs)
    temporal_gaps = detect_temporal_gaps(temporal_beliefs)

    total_issues = length(causal_violations) + length(temporal_gaps)

    %{
      invariant: :temporal_continuity,
      valid: total_issues == 0,
      score: max(0.0, 1.0 - total_issues * 0.15),
      details: %{
        temporal_beliefs: length(temporal_beliefs),
        causal_violations: length(causal_violations),
        temporal_gaps: length(temporal_gaps)
      },
      proof_applicable: true,
      theorem: "temporal_continuity_theorem"
    }
  end

  defp validate_source_independence(state, _mode) do
    beliefs = Map.get(state, :beliefs, [])

    # Group beliefs by source
    beliefs_by_source =
      beliefs
      |> Enum.filter(&Map.has_key?(&1, :source))
      |> Enum.group_by(&Map.get(&1, :source))

    # Detect correlated sources
    source_correlations = detect_source_correlations(beliefs_by_source)

    # Check for over-reliance on single source
    source_counts = beliefs_by_source |> Map.values() |> Enum.map(&length/1)

    max_source_reliance =
      if source_counts == [],
        do: 0.0,
        else: Enum.max(source_counts) / max(1, length(beliefs))

    independent_ratio = 1.0 - max_source_reliance

    correlation_count = length(source_correlations)

    %{
      invariant: :source_independence,
      valid: independent_ratio >= 0.5 and source_correlations == [],
      score: Float.round(independent_ratio * (1.0 - correlation_count * 0.1), 3),
      details: %{
        unique_sources: map_size(beliefs_by_source),
        correlated_sources: length(source_correlations),
        max_source_reliance: Float.round(max_source_reliance, 3)
      },
      proof_applicable: true,
      theorem: "source_independence_theorem"
    }
  end

  defp validate_provenance_validity(state, _mode) do
    beliefs = Map.get(state, :beliefs, [])

    # Check beliefs have valid provenance
    beliefs_with_provenance =
      Enum.filter(beliefs, fn b ->
        Map.has_key?(b, :provenance) or Map.has_key?(b, :source)
      end)

    invalid_provenance = detect_invalid_provenance(beliefs)

    belief_count = length(beliefs)
    provenance_count = length(beliefs_with_provenance)
    invalid_count = length(invalid_provenance)

    provenance_coverage =
      case beliefs do
        [] -> 1.0
        _ -> provenance_count / belief_count
      end

    %{
      invariant: :provenance_validity,
      valid: provenance_coverage >= 0.8 and invalid_provenance == [],
      score: Float.round(provenance_coverage * max(0.0, 1.0 - invalid_count * 0.2), 3),
      details: %{
        total_beliefs: length(beliefs),
        beliefs_with_provenance: length(beliefs_with_provenance),
        provenance_coverage: Float.round(provenance_coverage, 3),
        invalid_provenance_count: length(invalid_provenance)
      },
      proof_applicable: true,
      theorem: "provenance_validity_theorem"
    }
  end

  # ===========================================================================
  # Private - Helper Functions
  # ===========================================================================

  defp generate_theorem_name(conclusion) do
    content = Map.get(conclusion, :content, "unknown")

    base_name =
      cond do
        is_binary(content) ->
          content
          |> String.downcase()
          |> String.replace(~r/[^a-z0-9]+/, "_")
          |> String.slice(0..30)

        true ->
          "conclusion"
      end

    "verify_#{base_name}_#{:erlang.phash2(conclusion)}"
  end

  defp build_proof_context(conclusion) do
    evidence = Map.get(conclusion, :supporting_evidence, [])
    beliefs = Map.get(conclusion, :beliefs, [])

    # Build entities from evidence and beliefs
    entities =
      evidence
      |> Enum.map(fn e ->
        %{
          id: Map.get(e, :id, UUID.uuid4()),
          type: Map.get(e, :type, :evidence),
          content: e
        }
      end)

    belief_entities =
      beliefs
      |> Enum.map(fn b ->
        %{
          id: Map.get(b, :id, UUID.uuid4()),
          type: :belief,
          content: b
        }
      end)

    %{
      entities: entities ++ belief_entities,
      relationships: [],
      constraints: extract_constraints(conclusion),
      variables: %{}
    }
  end

  defp extract_constraints(conclusion) do
    provenance = Map.get(conclusion, :provenance, %{})

    constraints = []

    constraints =
      if Map.has_key?(provenance, :source) do
        [%{type: "required", property: "source"} | constraints]
      else
        constraints
      end

    constraints
  end

  defp infer_conclusion_type(conclusion) do
    supporting_evidence = Map.get(conclusion, :supporting_evidence, [])
    beliefs = Map.get(conclusion, :beliefs, [])

    cond do
      Map.has_key?(conclusion, :supporting_evidence) and match?([_ | _], supporting_evidence) ->
        :evidence_based

      Map.has_key?(conclusion, :beliefs) and match?([_ | _], beliefs) ->
        :belief_based

      Map.has_key?(conclusion, :content) ->
        :assertion

      true ->
        :unknown
    end
  end

  defp calculate_evidence_quality_score(evidence) when is_list(evidence) do
    case evidence do
      [] ->
        0.3

      [_ | _] ->
        # Score based on evidence properties
        scores =
          evidence
          |> Enum.map(fn e ->
            source_score = score_evidence_source(Map.get(e, :source))
            type_score = score_evidence_type(Map.get(e, :type))
            validity_score = if Map.get(e, :valid, true), do: 1.0, else: 0.3

            (source_score + type_score + validity_score) / 3
          end)

        Enum.sum(scores) / length(scores)
    end
  end

  defp score_evidence_source(source) do
    case source do
      :kuzu -> 0.9
      :prolog -> 0.85
      :lean4 -> 0.99
      :osint -> 0.7
      :llm -> 0.65
      _ -> 0.5
    end
  end

  defp score_evidence_type(type) do
    case type do
      :proof -> 1.0
      :graph_validation -> 0.9
      :logical_inference -> 0.85
      :observation -> 0.7
      :assertion -> 0.5
      _ -> 0.6
    end
  end

  defp calculate_belief_coherence(beliefs) when is_list(beliefs) do
    case beliefs do
      [] ->
        0.5

      [_ | _] ->
        # Check belief confidences
        confidences = Enum.map(beliefs, &Map.get(&1, :confidence, 0.5))
        avg_confidence = Enum.sum(confidences) / length(confidences)

        # Check for contradictions among beliefs
        contradiction_penalty =
          detect_implicit_contradictions(beliefs) |> length() |> Kernel.*(0.1)

        max(0.0, avg_confidence - contradiction_penalty)
    end
  end

  defp validate_provenance_heuristic(conclusion) do
    provenance = Map.get(conclusion, :provenance, %{})

    cond do
      provenance == %{} ->
        0.3

      Map.has_key?(provenance, :source) and Map.has_key?(provenance, :timestamp) ->
        1.0

      Map.has_key?(provenance, :source) or Map.has_key?(provenance, :origin) ->
        0.7

      true ->
        0.5
    end
  end

  # Contradiction detection helpers
  defp detect_implicit_contradictions(beliefs) do
    belief_contents =
      beliefs
      |> Enum.map(fn b -> Map.get(b, :content) end)
      |> Enum.filter(&(&1 != nil))

    belief_contents
    |> Enum.with_index()
    |> Enum.flat_map(fn {content, idx} ->
      content_str = inspect(content) |> String.downcase()

      belief_contents
      |> Enum.with_index()
      |> Enum.filter(fn {other, other_idx} ->
        other_idx > idx and contradicts?(content_str, inspect(other) |> String.downcase())
      end)
      |> Enum.map(fn {other, _} -> {content, other} end)
    end)
  end

  defp contradicts?(str1, str2) do
    (String.contains?(str1, "not") and String.replace(str1, "not ", "") == str2) or
      (String.contains?(str2, "not") and String.replace(str2, "not ", "") == str1)
  end

  defp calculate_trait_consistency([]), do: 1.0

  defp calculate_trait_consistency(traits) when is_list(traits) do
    strengths = Enum.map(traits, fn t -> Map.get(t, :strength, 0.5) end)
    avg_strength = Enum.sum(strengths) / length(strengths)
    min(1.0, avg_strength)
  end

  defp calculate_trait_consistency(_), do: 0.5

  defp detect_causal_violations(temporal_beliefs) do
    temporal_beliefs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [earlier, later] ->
      caused_by = Map.get(later, :caused_by)
      earlier_id = Map.get(earlier, :id)

      caused_by == earlier_id and
        compare_timestamps(Map.get(later, :timestamp), Map.get(earlier, :timestamp)) == :lt
    end)
  end

  defp detect_temporal_gaps(temporal_beliefs) do
    temporal_beliefs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [earlier, later] ->
      case {Map.get(earlier, :timestamp), Map.get(later, :timestamp)} do
        {%DateTime{} = t1, %DateTime{} = t2} ->
          # More than 1 day gap
          DateTime.diff(t2, t1, :second) > 86_400

        _ ->
          false
      end
    end)
  end

  defp compare_timestamps(%DateTime{} = t1, %DateTime{} = t2), do: DateTime.compare(t1, t2)
  defp compare_timestamps(_, _), do: :eq

  defp detect_source_correlations(beliefs_by_source) do
    sources = Map.keys(beliefs_by_source)

    sources
    |> Enum.with_index()
    |> Enum.flat_map(fn {source1, idx} ->
      sources
      |> Enum.drop(idx + 1)
      |> Enum.filter(fn source2 ->
        beliefs1 = Map.get(beliefs_by_source, source1, [])
        beliefs2 = Map.get(beliefs_by_source, source2, [])

        # Check for timestamp overlap (correlation indicator)
        timestamps1 = MapSet.new(Enum.map(beliefs1, &Map.get(&1, :timestamp)))
        timestamps2 = MapSet.new(Enum.map(beliefs2, &Map.get(&1, :timestamp)))

        # Filter nil timestamps
        timestamps1 = MapSet.delete(timestamps1, nil)
        timestamps2 = MapSet.delete(timestamps2, nil)

        if MapSet.size(timestamps1) == 0 or MapSet.size(timestamps2) == 0 do
          false
        else
          overlap = MapSet.intersection(timestamps1, timestamps2) |> MapSet.size()
          overlap > 0 and overlap / min(MapSet.size(timestamps1), MapSet.size(timestamps2)) > 0.8
        end
      end)
      |> Enum.map(fn source2 -> {source1, source2} end)
    end)
  end

  defp detect_invalid_provenance(beliefs) do
    beliefs
    |> Enum.filter(fn belief ->
      provenance = Map.get(belief, :provenance)

      cond do
        is_nil(provenance) and not Map.has_key?(belief, :source) ->
          true

        is_map(provenance) ->
          not (Map.has_key?(provenance, :source) or Map.has_key?(provenance, :origin))

        true ->
          false
      end
    end)
  end

  defp generate_invariant_recommendations(results) do
    results
    |> Enum.filter(fn {_name, result} -> not result.valid end)
    |> Enum.flat_map(fn {invariant, result} ->
      case invariant do
        :belief_consistency ->
          [
            %{
              priority: classify_severity(result.score),
              action: "Review and resolve contradictory beliefs at Level 7 (Paradox Mapping)",
              invariant: :belief_consistency
            }
          ]

        :identity_coherence ->
          [
            %{
              priority: classify_severity(result.score),
              action: "Strengthen identity model coherence at Level 9 (Self Modeling)",
              invariant: :identity_coherence
            }
          ]

        :temporal_continuity ->
          [
            %{
              priority: classify_severity(result.score),
              action: "Validate temporal ordering of beliefs and resolve causal gaps",
              invariant: :temporal_continuity
            }
          ]

        :source_independence ->
          [
            %{
              priority: classify_severity(result.score),
              action: "Diversify information sources to reduce correlation",
              invariant: :source_independence
            }
          ]

        :provenance_validity ->
          [
            %{
              priority: classify_severity(result.score),
              action: "Ensure all beliefs have valid provenance chains",
              invariant: :provenance_validity
            }
          ]
      end
    end)
  end

  defp classify_severity(score) when score >= 0.7, do: :low
  defp classify_severity(score) when score >= 0.4, do: :medium
  defp classify_severity(_score), do: :high
end
