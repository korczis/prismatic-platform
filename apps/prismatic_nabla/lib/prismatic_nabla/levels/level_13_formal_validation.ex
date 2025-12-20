defmodule PrismaticNabla.Levels.FormalValidation do
  @moduledoc """
  # Level 13 - Formal Validation (Lean4 Integration)

  Validates epistemic states using formal theorem proving via Lean4.
  This level ensures mathematical rigor for critical epistemic invariants.

  ## Core Functions

  - Epistemic invariant validation
  - Formal proof generation
  - Belief consistency verification
  - Provenance chain validation

  ## 5 Epistemic Invariants

  1. **Belief Consistency** - No contradictory beliefs can coexist without explicit paradox mapping
  2. **Identity Coherence** - Self-model must maintain temporal continuity
  3. **Temporal Continuity** - Belief states must form valid causal chains
  4. **Source Independence** - Multiple sources increase confidence only if independent
  5. **Provenance Validity** - All beliefs must trace to valid origins

  ## Integration

  Uses `Prismatic.Formal.Lean4Adapter` for theorem proving when available,
  with fallback to heuristic validation for environments without Lean4.
  """

  use PrismaticNabla.Levels.LevelBehaviour
  require Logger

  @epistemic_invariants [
    :belief_consistency,
    :identity_coherence,
    :temporal_continuity,
    :source_independence,
    :provenance_validity
  ]

  @impl true
  def level, do: 13

  @impl true
  def name, do: "Formal Validation"

  @impl true
  def description do
    "Validates epistemic states using Lean4 formal theorem proving"
  end

  @impl true
  def process(input, context \\ %{}) do
    start_time = System.monotonic_time(:millisecond)

    # Extract relevant data from previous levels
    beliefs = extract_beliefs(input)
    identity_model = extract_identity_model(input)
    philosophical_output = extract_philosophical_output(input)
    contradictions = extract_contradictions(input)

    # Build validation context
    validation_context = build_validation_context(beliefs, identity_model, contradictions)

    # Run all epistemic invariant validations
    validation_results =
      @epistemic_invariants
      |> Enum.map(fn invariant ->
        result = validate_invariant(invariant, validation_context, context)
        {invariant, result}
      end)
      |> Map.new()

    # Calculate overall validation score
    validation_score = calculate_validation_score(validation_results)

    # Identify any invariant violations
    violations = identify_violations(validation_results)

    # Generate formal proofs where applicable
    proofs = generate_formal_proofs(validation_results, validation_context, context)

    # Calculate confidence based on formal validation
    confidence = calculate_formal_confidence(validation_results, proofs)

    # Build recommendations based on violations
    recommendations = generate_recommendations(violations)

    execution_time = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       beliefs: annotate_with_validation(beliefs, validation_results),
       validation_results: validation_results,
       validation_score: validation_score,
       violations: violations,
       violation_count: length(violations),
       formal_proofs: proofs,
       proof_count: map_size(proofs),
       recommendations: recommendations,
       confidence: confidence,
       philosophical_coherence: Map.get(philosophical_output, :philosophical_coherence, 0.5),
       meaning_structures: Map.get(philosophical_output, :meaning_structures, []),
       metadata: %{
         processed_at: DateTime.utc_now(),
         invariants_checked: @epistemic_invariants,
         execution_time_ms: execution_time,
         lean4_available: lean4_available?(),
         validation_mode: if(lean4_available?(), do: :formal, else: :heuristic)
       }
     }}
  end

  @doc """
  Returns all epistemic invariants validated by this level.
  """
  @spec epistemic_invariants() :: [atom()]
  def epistemic_invariants, do: @epistemic_invariants

  @doc """
  Validates a specific epistemic invariant.
  """
  @spec validate_invariant(atom(), map(), map()) :: map()
  def validate_invariant(invariant, validation_context, context) do
    case invariant do
      :belief_consistency ->
        validate_belief_consistency(validation_context, context)

      :identity_coherence ->
        validate_identity_coherence(validation_context, context)

      :temporal_continuity ->
        validate_temporal_continuity(validation_context, context)

      :source_independence ->
        validate_source_independence(validation_context, context)

      :provenance_validity ->
        validate_provenance_validity(validation_context, context)
    end
  end

  # ============================================================================
  # INVARIANT VALIDATORS
  # ============================================================================

  defp validate_belief_consistency(context, _opts) do
    beliefs = Map.get(context, :beliefs, [])
    contradictions = Map.get(context, :contradictions, [])

    # Check if all contradictions are explicitly mapped at L7 (Paradox Mapping)
    unresolved_contradictions =
      contradictions
      |> Enum.reject(fn c -> Map.get(c, :mapped, false) end)

    # Check for implicit contradictions in beliefs
    implicit_contradictions = detect_implicit_contradictions(beliefs)

    total_issues = length(unresolved_contradictions) + length(implicit_contradictions)

    %{
      invariant: :belief_consistency,
      valid: total_issues == 0,
      score: max(0.0, 1.0 - total_issues * 0.1),
      details: %{
        total_beliefs: length(beliefs),
        explicit_contradictions: length(contradictions),
        unresolved_contradictions: length(unresolved_contradictions),
        implicit_contradictions: length(implicit_contradictions)
      },
      proof_applicable: true,
      theorem: "belief_consistency_theorem"
    }
  end

  defp validate_identity_coherence(context, _opts) do
    identity_model = Map.get(context, :identity_model)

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

      # Check trait consistency
      trait_consistency = calculate_trait_consistency(traits)

      overall_coherence = (coherence + stability + trait_consistency) / 3

      %{
        invariant: :identity_coherence,
        valid: overall_coherence >= 0.6,
        score: overall_coherence,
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

  defp validate_temporal_continuity(context, _opts) do
    beliefs = Map.get(context, :beliefs, [])

    # Check beliefs have valid temporal ordering
    temporal_beliefs =
      beliefs
      |> Enum.filter(&Map.has_key?(&1, :timestamp))
      |> Enum.sort_by(&Map.get(&1, :timestamp))

    # Verify causal consistency
    causal_violations = detect_causal_violations(temporal_beliefs)

    # Check for temporal gaps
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

  defp validate_source_independence(context, _opts) do
    beliefs = Map.get(context, :beliefs, [])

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
      if Enum.empty?(source_counts),
        do: 0.0,
        else: Enum.max(source_counts) / max(1, length(beliefs))

    independent_ratio = 1.0 - max_source_reliance

    correlation_count = length(source_correlations)

    %{
      invariant: :source_independence,
      valid: independent_ratio >= 0.5 and Enum.empty?(source_correlations),
      score: independent_ratio * (1.0 - correlation_count * 0.1),
      details: %{
        unique_sources: map_size(beliefs_by_source),
        correlated_sources: length(source_correlations),
        max_source_reliance: Float.round(max_source_reliance, 3)
      },
      proof_applicable: true,
      theorem: "source_independence_theorem"
    }
  end

  defp validate_provenance_validity(context, _opts) do
    beliefs = Map.get(context, :beliefs, [])

    # Check all beliefs have valid provenance
    beliefs_with_provenance =
      Enum.filter(beliefs, fn b ->
        Map.has_key?(b, :provenance) or Map.has_key?(b, :source)
      end)

    # Validate provenance chains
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
      valid: provenance_coverage >= 0.8 and Enum.empty?(invalid_provenance),
      score: provenance_coverage * max(0.0, 1.0 - invalid_count * 0.2),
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

  # ============================================================================
  # FORMAL PROOF GENERATION
  # ============================================================================

  defp generate_formal_proofs(validation_results, validation_context, context) do
    if lean4_available?() do
      validation_results
      |> Enum.filter(fn {_invariant, result} -> result.proof_applicable end)
      |> Enum.map(fn {invariant, result} ->
        proof = attempt_lean4_proof(result.theorem, validation_context, context)
        {invariant, proof}
      end)
      |> Enum.filter(fn {_invariant, proof} -> proof != nil end)
      |> Map.new()
    else
      # Fallback: generate heuristic "proofs"
      generate_heuristic_proofs(validation_results, validation_context)
    end
  end

  defp attempt_lean4_proof(theorem_name, validation_context, _context) do
    # Check if Lean4Adapter module is available (cross-app dependency)
    # Using Module.concat to avoid compile-time resolution warning
    adapter_module = Module.concat([Prismatic, Formal, Lean4Adapter])

    with true <- Code.ensure_loaded?(adapter_module),
         pid when is_pid(pid) <- Process.whereis(adapter_module) do
      proof_context = %{
        entities: Map.get(validation_context, :beliefs, []),
        relationships: [],
        constraints: [],
        variables: %{}
      }

      try do
        # Use apply/3 for runtime dispatch to avoid compile-time warnings
        case apply(adapter_module, :prove_theorem, [pid, theorem_name, proof_context]) do
          {:ok, proof} ->
            %{
              theorem: theorem_name,
              status: proof.status,
              confidence: proof.confidence,
              verification_time: proof.verification_time,
              mode: :formal
            }

          {:error, _reason} ->
            nil
        end
      rescue
        _ -> nil
      end
    else
      _ -> nil
    end
  end

  defp generate_heuristic_proofs(validation_results, _validation_context) do
    validation_results
    |> Enum.filter(fn {_invariant, result} -> result.valid end)
    |> Enum.map(fn {invariant, result} ->
      {invariant,
       %{
         theorem: result.theorem,
         status: :heuristic,
         confidence: result.score * 0.8,
         verification_time: 0,
         mode: :heuristic
       }}
    end)
    |> Map.new()
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{12 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_identity_model(%{identity_model: model}), do: model

  defp extract_identity_model(%{dependency_outputs: %{9 => output}}),
    do: Map.get(output, :identity_model)

  defp extract_identity_model(_), do: nil

  defp extract_philosophical_output(%{dependency_outputs: %{12 => output}}), do: output
  defp extract_philosophical_output(%{previous_output: output}), do: output
  defp extract_philosophical_output(_), do: %{}

  defp extract_contradictions(%{contradictions: c}) when is_list(c), do: c

  defp extract_contradictions(%{dependency_outputs: %{4 => output}}),
    do: Map.get(output, :contradictions, [])

  defp extract_contradictions(_), do: []

  defp build_validation_context(beliefs, identity_model, contradictions) do
    %{
      beliefs: beliefs,
      identity_model: identity_model,
      contradictions: contradictions,
      belief_count: length(beliefs),
      contradiction_count: length(contradictions)
    }
  end

  defp detect_implicit_contradictions(beliefs) do
    # Simplified contradiction detection
    belief_contents =
      beliefs
      |> Enum.map(fn b -> Map.get(b, :content) end)
      |> Enum.filter(&(&1 != nil))

    # Look for direct negations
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
    # Simple heuristic: check for negation patterns
    (String.contains?(str1, "not") and String.replace(str1, "not ", "") == str2) or
      (String.contains?(str2, "not") and String.replace(str2, "not ", "") == str1)
  end

  defp calculate_trait_consistency([]), do: 1.0

  defp calculate_trait_consistency(traits) when is_list(traits) do
    # Check if traits are mutually compatible
    strengths = Enum.map(traits, fn t -> Map.get(t, :strength, 0.5) end)
    avg_strength = Enum.sum(strengths) / length(strengths)
    min(1.0, avg_strength)
  end

  defp calculate_trait_consistency(_), do: 0.5

  defp detect_causal_violations(temporal_beliefs) do
    # Check for beliefs that reference effects before causes
    temporal_beliefs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [earlier, later] ->
      # Check if later belief causally depends on earlier but has earlier timestamp
      caused_by = Map.get(later, :caused_by)
      earlier_id = Map.get(earlier, :id)
      caused_by == earlier_id and Map.get(later, :timestamp) < Map.get(earlier, :timestamp)
    end)
  end

  defp detect_temporal_gaps(temporal_beliefs) do
    # Detect significant gaps in belief chain
    temporal_beliefs
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [earlier, later] ->
      case {Map.get(earlier, :timestamp), Map.get(later, :timestamp)} do
        {%DateTime{} = t1, %DateTime{} = t2} ->
          # More than 1 day gap
          DateTime.diff(t2, t1, :second) > 86400

        _ ->
          false
      end
    end)
  end

  defp detect_source_correlations(beliefs_by_source) do
    sources = Map.keys(beliefs_by_source)

    # Check for sources that always appear together (potential correlation)
    sources
    |> Enum.with_index()
    |> Enum.flat_map(fn {source1, idx} ->
      sources
      |> Enum.drop(idx + 1)
      |> Enum.filter(fn source2 ->
        beliefs1 = Map.get(beliefs_by_source, source1, [])
        beliefs2 = Map.get(beliefs_by_source, source2, [])

        # Simple correlation check: same timestamps
        timestamps1 = MapSet.new(Enum.map(beliefs1, &Map.get(&1, :timestamp)))
        timestamps2 = MapSet.new(Enum.map(beliefs2, &Map.get(&1, :timestamp)))

        overlap = MapSet.intersection(timestamps1, timestamps2) |> MapSet.size()
        overlap > 0 and overlap / min(MapSet.size(timestamps1), MapSet.size(timestamps2)) > 0.8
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
          # Check provenance structure validity
          not (Map.has_key?(provenance, :source) or Map.has_key?(provenance, :origin))

        true ->
          false
      end
    end)
  end

  defp calculate_validation_score(validation_results) do
    scores =
      validation_results
      |> Map.values()
      |> Enum.map(&Map.get(&1, :score, 0.0))

    if Enum.empty?(scores) do
      0.5
    else
      Float.round(Enum.sum(scores) / length(scores), 3)
    end
  end

  defp identify_violations(validation_results) do
    validation_results
    |> Enum.filter(fn {_invariant, result} -> not result.valid end)
    |> Enum.map(fn {invariant, result} ->
      %{
        invariant: invariant,
        score: result.score,
        details: result.details,
        severity: classify_severity(result.score)
      }
    end)
  end

  defp classify_severity(score) when score >= 0.7, do: :low
  defp classify_severity(score) when score >= 0.4, do: :medium
  defp classify_severity(_score), do: :high

  defp calculate_formal_confidence(validation_results, proofs) do
    validation_confidence = calculate_validation_score(validation_results)

    proof_confidence =
      if map_size(proofs) > 0 do
        proofs
        |> Map.values()
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> Enum.sum()
        |> Kernel./(map_size(proofs))
      else
        0.5
      end

    # Weight formal proofs higher if available
    if map_size(proofs) > 0 do
      Float.round(validation_confidence * 0.4 + proof_confidence * 0.6, 3)
    else
      Float.round(validation_confidence * 0.8, 3)
    end
  end

  defp generate_recommendations(violations) do
    violations
    |> Enum.flat_map(fn violation ->
      case violation.invariant do
        :belief_consistency ->
          [
            %{
              priority: violation.severity,
              action: "Review and resolve contradictory beliefs at Level 7 (Paradox Mapping)",
              invariant: :belief_consistency
            }
          ]

        :identity_coherence ->
          [
            %{
              priority: violation.severity,
              action: "Strengthen identity model coherence at Level 9 (Self Modeling)",
              invariant: :identity_coherence
            }
          ]

        :temporal_continuity ->
          [
            %{
              priority: violation.severity,
              action: "Validate temporal ordering of beliefs and resolve causal gaps",
              invariant: :temporal_continuity
            }
          ]

        :source_independence ->
          [
            %{
              priority: violation.severity,
              action: "Diversify information sources to reduce correlation",
              invariant: :source_independence
            }
          ]

        :provenance_validity ->
          [
            %{
              priority: violation.severity,
              action: "Ensure all beliefs have valid provenance chains",
              invariant: :provenance_validity
            }
          ]
      end
    end)
  end

  defp annotate_with_validation(beliefs, validation_results) do
    overall_valid =
      validation_results
      |> Map.values()
      |> Enum.all?(& &1.valid)

    Enum.map(beliefs, fn belief ->
      belief
      |> Map.put(:formal_validation, %{
        validated: true,
        level: 13,
        all_invariants_passed: overall_valid,
        validation_timestamp: DateTime.utc_now()
      })
    end)
  end

  defp lean4_available? do
    # Using Module.concat to avoid compile-time resolution
    adapter_module = Module.concat([Prismatic, Formal, Lean4Adapter])

    with true <- Code.ensure_loaded?(adapter_module),
         pid when is_pid(pid) <- Process.whereis(adapter_module) do
      true
    else
      _ -> false
    end
  end
end
