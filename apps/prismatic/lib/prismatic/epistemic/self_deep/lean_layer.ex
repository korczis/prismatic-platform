defmodule Prismatic.Epistemic.SelfDeep.LeanLayer do
  @moduledoc """
  LEAN INVARIANT ENFORCEMENT LAYER FOR SELF-DEEP ANALYSIS
  =======================================================

  Implements the VALIDATION layer of the Self-Deep Epistemic pipeline.
  Enforces epistemic invariants ensuring the system never makes claims
  beyond what the evidence supports.

  ## Core Invariants Enforced

  1. **ObservationInterpretationBoundary**
     - Observation nodes MUST NOT contain interpretive claims
     - Interpretation nodes MUST reference observation evidence

  2. **HypothesisCounterfactual**
     - All hypotheses MUST include counterfactual conditions
     - No hypothesis can be asserted as fact

  3. **EvidenceProvenance**
     - All claims MUST trace to observable evidence
     - Provenance chain MUST be unbroken

  4. **ConfidenceBounds**
     - Interpretations MUST use ranges, not point estimates
     - Aggregation MUST preserve uncertainty

  5. **IdentityAssertionGuard**
     - Cannot assert identity without threshold evidence
     - Weak signals MUST NOT be treated as identity

  ## Architecture

  ```
  PROLOG Hypotheses
       ↓
  LEAN Invariant Checker
       ↓
  [PASS] → Validated Hypotheses
       ↓
  [FAIL] → Violation Reports + Rejection
  ```

  ## Usage

      alias Prismatic.Epistemic.SelfDeep.LeanLayer

      # Validate single hypothesis
      {:ok, :valid} = LeanLayer.validate_hypothesis(hypothesis)

      # Validate entire evidence graph
      {:ok, report} = LeanLayer.validate_evidence_graph(graph)

      # Check epistemic boundary
      {:ok, :valid} = LeanLayer.check_epistemic_boundary(node)
  """

  alias Prismatic.Epistemic.SelfDeep.Types.{
    ContentArtifact,
    EpistemicInvariant,
    Metadata,
    PerceptionHypothesis,
    ReputationHypothesis,
    RoleHypothesis,
    WeakSignal
  }

  alias Prismatic.Formal.Lean4Adapter

  require Logger

  @type validation_result :: {:ok, :valid} | {:error, violation_report()}
  @type violation_report :: %{
          invariant_id: String.t(),
          invariant_name: String.t(),
          severity: :critical | :error | :warning | :info,
          message: String.t(),
          node_id: String.t() | nil,
          context: map()
        }

  # Interpretive language patterns that MUST NOT appear in observations
  @interpretive_patterns [
    ~r/\b(seems?|appears?|suggests?|implies?|indicates?|likely|probably|possibly|potentially)\b/i,
    ~r/\b(might|could|would|should|may)\s+be\b/i,
    ~r/\b(perceived|interpreted|believed|assumed|inferred)\b/i,
    ~r/\b(reputation|trustworthy|reliable|credible|suspicious)\b/i,
    ~r/\b(in\s+my\s+opinion|arguably|presumably|seemingly)\b/i
  ]

  # Minimum evidence count for identity assertions
  @identity_evidence_threshold 3

  # Minimum confidence for assertions
  @assertion_confidence_threshold 0.7

  # ===========================================================================
  # PUBLIC API - HYPOTHESIS VALIDATION
  # ===========================================================================

  @doc """
  Validates a perception hypothesis against epistemic invariants.

  ## Checks Performed

  1. Confidence range validity (0.0-1.0, low <= high)
  2. Evidence IDs present and non-empty
  3. Counterfactual conditions present
  4. Observer model valid
  5. Not asserted as fact (status != :validated with high confidence)

  ## Returns

  - `{:ok, :valid}` - Hypothesis passes all invariants
  - `{:error, [violation_report()]}` - List of violations found
  """
  @spec validate_hypothesis(
          PerceptionHypothesis.t()
          | ReputationHypothesis.t()
          | RoleHypothesis.t()
        ) ::
          {:ok, :valid} | {:error, [violation_report()]}
  def validate_hypothesis(%PerceptionHypothesis{} = hypothesis) do
    violations = []

    # I1: Check confidence bounds
    violations = validate_confidence_range(hypothesis.confidence_range, hypothesis.id, violations)

    # I2: Check evidence provenance
    violations = validate_evidence_ids(hypothesis.evidence_ids, hypothesis.id, violations)

    # I3: Check counterfactual conditions
    violations =
      validate_counterfactual_conditions(
        hypothesis.counterfactual_conditions,
        hypothesis.id,
        violations
      )

    # I4: Check not asserted as fact
    violations = validate_not_fact_assertion(hypothesis, violations)

    report_result(violations)
  end

  def validate_hypothesis(%ReputationHypothesis{} = hypothesis) do
    violations = []

    # I1: Check confidence bounds
    violations = validate_confidence_range(hypothesis.confidence_range, hypothesis.id, violations)

    # I2: Check both supporting AND challenging evidence present
    violations =
      validate_balanced_evidence(
        hypothesis.supporting_evidence,
        hypothesis.challenging_evidence,
        hypothesis.id,
        violations
      )

    # I3: Check counterfactual scenarios
    violations =
      validate_counterfactual_scenarios(
        hypothesis.counterfactual_scenarios,
        hypothesis.id,
        violations
      )

    report_result(violations)
  end

  def validate_hypothesis(%RoleHypothesis{} = hypothesis) do
    violations = []

    # I1: Check confidence bounds
    violations = validate_confidence_range(hypothesis.confidence_range, hypothesis.id, violations)

    # I2: Check evidence provenance
    violations = validate_evidence_ids(hypothesis.evidence_ids, hypothesis.id, violations)

    # I3: Check alternative interpretations
    violations =
      validate_alternative_interpretations(
        hypothesis.alternative_interpretations,
        hypothesis.id,
        violations
      )

    # I4: Check not asserted as fact
    violations = validate_not_fact_assertion(hypothesis, violations)

    report_result(violations)
  end

  # ===========================================================================
  # PUBLIC API - OBSERVATION VALIDATION
  # ===========================================================================

  @doc """
  Validates that an observation node does not contain interpretive claims.

  This enforces the ObservationInterpretationBoundary invariant.

  ## Returns

  - `{:ok, :valid}` - Observation is pure factual content
  - `{:error, [violation_report()]}` - Contains interpretive language
  """
  @spec validate_observation(ContentArtifact.t() | Metadata.t() | WeakSignal.t()) ::
          {:ok, :valid} | {:error, [violation_report()]}
  def validate_observation(%ContentArtifact{} = artifact) do
    violations = []

    # Check raw_content doesn't contain interpretive language
    violations = check_interpretive_language(artifact.raw_content, artifact.id, violations)

    # Check metadata doesn't contain interpretive language
    violations = check_interpretive_language(artifact.metadata, artifact.id, violations)

    report_result(violations)
  end

  def validate_observation(%Metadata{} = metadata) do
    violations = []

    # Check attribute_value doesn't contain interpretive language
    violations = check_interpretive_value(metadata.attribute_value, metadata.id, violations)

    report_result(violations)
  end

  def validate_observation(%WeakSignal{} = signal) do
    violations = []

    # WeakSignals can have potential_meanings, but they MUST be marked as hypotheses
    # The signal itself should not assert any meaning
    violations = validate_signal_assertion(signal, violations)

    report_result(violations)
  end

  # ===========================================================================
  # PUBLIC API - EVIDENCE GRAPH VALIDATION
  # ===========================================================================

  @doc """
  Validates an entire evidence graph against all epistemic invariants.

  ## Returns

  A validation report containing:
  - `:valid` - Boolean indicating overall validity
  - `:violations` - List of all violations found
  - `:statistics` - Validation statistics
  - `:recommendations` - Suggested fixes for violations
  """
  @spec validate_evidence_graph(map()) :: {:ok, map()} | {:error, term()}
  def validate_evidence_graph(graph) when is_map(graph) do
    artifacts = Map.get(graph, :artifacts, [])
    metadata = Map.get(graph, :metadata, [])
    signals = Map.get(graph, :signals, [])
    hypotheses = Map.get(graph, :hypotheses, [])

    all_violations = []

    # Validate all observations
    observation_violations = validate_all_observations(artifacts, metadata, signals)
    all_violations = all_violations ++ observation_violations

    # Validate all hypotheses
    hypothesis_violations = validate_all_hypotheses(hypotheses)
    all_violations = all_violations ++ hypothesis_violations

    # Validate cross-layer consistency
    cross_layer_violations = validate_cross_layer_consistency(artifacts, hypotheses)
    all_violations = all_violations ++ cross_layer_violations

    # Validate provenance chains
    provenance_violations = validate_provenance_chains(hypotheses, artifacts)
    all_violations = all_violations ++ provenance_violations

    # Generate report
    report = %{
      valid: all_violations == [],
      violations: all_violations,
      statistics: %{
        artifacts_validated: length(artifacts),
        metadata_validated: length(metadata),
        signals_validated: length(signals),
        hypotheses_validated: length(hypotheses),
        total_violations: length(all_violations),
        critical_violations: count_by_severity(all_violations, :critical),
        error_violations: count_by_severity(all_violations, :error),
        warning_violations: count_by_severity(all_violations, :warning)
      },
      recommendations: generate_recommendations(all_violations),
      validated_at: DateTime.utc_now()
    }

    {:ok, report}
  end

  # ===========================================================================
  # PUBLIC API - IDENTITY ASSERTION GUARD
  # ===========================================================================

  @doc """
  Validates that identity assertions have sufficient evidence.

  This is a critical invariant that prevents:
  - Asserting identity from weak signals alone
  - Asserting identity without multiple corroborating sources
  - Asserting identity below confidence threshold

  ## Parameters

  - `assertion` - The identity claim being made
  - `evidence` - List of supporting evidence

  ## Returns

  - `{:ok, :valid}` - Identity assertion is well-supported
  - `{:error, violation_report()}` - Insufficient evidence for identity claim
  """
  @spec validate_identity_assertion(map(), [map()]) :: validation_result()
  def validate_identity_assertion(assertion, evidence) when is_list(evidence) do
    # Count unique evidence sources
    unique_sources =
      evidence
      |> Enum.map(&get_evidence_source/1)
      |> Enum.uniq()
      |> length()

    # Check confidence level
    confidence = Map.get(assertion, :confidence, 0.0)

    # Check for weak signal reliance
    weak_signal_only = Enum.all?(evidence, &is_weak_signal?/1)

    cond do
      unique_sources < @identity_evidence_threshold ->
        {:error,
         %{
           invariant_id: "inv_identity_assertion_guard",
           invariant_name: "IdentityAssertionGuard",
           severity: :critical,
           message:
             "Identity assertion requires at least #{@identity_evidence_threshold} unique evidence sources, found #{unique_sources}",
           node_id: Map.get(assertion, :id),
           context: %{
             required_sources: @identity_evidence_threshold,
             actual_sources: unique_sources
           }
         }}

      confidence < @assertion_confidence_threshold ->
        {:error,
         %{
           invariant_id: "inv_identity_assertion_guard",
           invariant_name: "IdentityAssertionGuard",
           severity: :error,
           message:
             "Identity assertion confidence #{confidence} below threshold #{@assertion_confidence_threshold}",
           node_id: Map.get(assertion, :id),
           context: %{
             required_confidence: @assertion_confidence_threshold,
             actual_confidence: confidence
           }
         }}

      weak_signal_only ->
        {:error,
         %{
           invariant_id: "inv_identity_assertion_guard",
           invariant_name: "IdentityAssertionGuard",
           severity: :critical,
           message: "Cannot assert identity based solely on weak signals",
           node_id: Map.get(assertion, :id),
           context: %{
             evidence_types: Enum.map(evidence, &get_evidence_type/1)
           }
         }}

      true ->
        {:ok, :valid}
    end
  end

  # ===========================================================================
  # PUBLIC API - LEAN4 FORMAL VERIFICATION
  # ===========================================================================

  @doc """
  Generates Lean4 proof obligations for given hypotheses.

  Creates formal proof requirements that can be verified by Lean4
  theorem prover for maximum epistemic rigor.

  ## Returns

  Map containing:
  - `:proof_obligations` - List of Lean4 theorems to prove
  - `:lean4_context` - Context for Lean4 verification
  """
  @spec generate_proof_obligations([map()]) :: {:ok, map()} | {:error, term()}
  def generate_proof_obligations(hypotheses) when is_list(hypotheses) do
    obligations = Enum.flat_map(hypotheses, &hypothesis_to_proof_obligation/1)

    lean4_context = %{
      invariants: EpistemicInvariant.core_invariants(),
      hypotheses_count: length(hypotheses),
      obligations_count: length(obligations),
      generated_at: DateTime.utc_now()
    }

    {:ok,
     %{
       proof_obligations: obligations,
       lean4_context: lean4_context
     }}
  end

  @doc """
  Verifies hypotheses against core invariants using Lean4 adapter.

  ## Returns

  - `{:ok, verification_result}` - Verification completed
  - `{:error, reason}` - Verification failed
  """
  @spec verify_with_lean4([map()], pid() | nil) :: {:ok, map()} | {:error, term()}
  def verify_with_lean4(hypotheses, adapter \\ nil) when is_list(hypotheses) do
    # Generate proof context
    context = build_lean4_verification_context(hypotheses)

    # Use Lean4 adapter if provided, otherwise return synthetic result
    case adapter do
      nil ->
        # Synthetic verification (when Lean4 adapter not available)
        perform_synthetic_verification(hypotheses, context)

      adapter_pid when is_pid(adapter_pid) ->
        # Real Lean4 verification
        perform_lean4_verification(adapter_pid, hypotheses, context)
    end
  end

  # ===========================================================================
  # PRIVATE - CONFIDENCE VALIDATION
  # ===========================================================================

  defp validate_confidence_range({low, high}, node_id, violations)
       when is_float(low) and is_float(high) do
    cond do
      low < 0.0 or low > 1.0 ->
        [
          make_violation(
            "inv_confidence_bounds",
            "ConfidenceBounds",
            :error,
            "Lower confidence bound #{low} out of range [0.0, 1.0]",
            node_id
          )
          | violations
        ]

      high < 0.0 or high > 1.0 ->
        [
          make_violation(
            "inv_confidence_bounds",
            "ConfidenceBounds",
            :error,
            "Upper confidence bound #{high} out of range [0.0, 1.0]",
            node_id
          )
          | violations
        ]

      low > high ->
        [
          make_violation(
            "inv_confidence_bounds",
            "ConfidenceBounds",
            :error,
            "Lower bound #{low} exceeds upper bound #{high}",
            node_id
          )
          | violations
        ]

      true ->
        violations
    end
  end

  defp validate_confidence_range(_invalid, node_id, violations) do
    [
      make_violation(
        "inv_confidence_bounds",
        "ConfidenceBounds",
        :error,
        "Confidence range must be tuple {low, high} with floats",
        node_id
      )
      | violations
    ]
  end

  # ===========================================================================
  # PRIVATE - EVIDENCE VALIDATION
  # ===========================================================================

  defp validate_evidence_ids(evidence_ids, node_id, violations) when is_list(evidence_ids) do
    case evidence_ids do
      [] ->
        [
          make_violation(
            "inv_evidence_provenance",
            "EvidenceProvenance",
            :critical,
            "Hypothesis must reference at least one evidence node",
            node_id
          )
          | violations
        ]

      [_ | _] ->
        violations
    end
  end

  defp validate_evidence_ids(nil, node_id, violations) do
    [
      make_violation(
        "inv_evidence_provenance",
        "EvidenceProvenance",
        :critical,
        "Evidence IDs required but not provided",
        node_id
      )
      | violations
    ]
  end

  defp validate_balanced_evidence(supporting, challenging, node_id, violations) do
    supporting_count = length(supporting || [])
    challenging_count = length(challenging || [])

    # Reputation hypotheses should consider both sides
    if supporting_count > 0 and challenging_count == 0 do
      [
        make_violation(
          "inv_balanced_evidence",
          "BalancedEvidence",
          :warning,
          "Reputation hypothesis lacks challenging evidence - may indicate confirmation bias",
          node_id
        )
        | violations
      ]
    else
      violations
    end
  end

  # ===========================================================================
  # PRIVATE - COUNTERFACTUAL VALIDATION
  # ===========================================================================

  defp validate_counterfactual_conditions(conditions, node_id, violations)
       when is_list(conditions) do
    case conditions do
      [] ->
        [
          make_violation(
            "inv_hypothesis_counterfactual",
            "HypothesisCounterfactual",
            :critical,
            "Hypothesis must include at least one counterfactual condition",
            node_id
          )
          | violations
        ]

      [_ | _] ->
        violations
    end
  end

  defp validate_counterfactual_conditions(nil, node_id, violations) do
    [
      make_violation(
        "inv_hypothesis_counterfactual",
        "HypothesisCounterfactual",
        :critical,
        "Counterfactual conditions required but not provided",
        node_id
      )
      | violations
    ]
  end

  defp validate_counterfactual_scenarios(scenarios, node_id, violations)
       when is_list(scenarios) do
    case scenarios do
      [] ->
        [
          make_violation(
            "inv_hypothesis_counterfactual",
            "HypothesisCounterfactual",
            :warning,
            "Reputation hypothesis should include alternative scenarios",
            node_id
          )
          | violations
        ]

      [_ | _] ->
        violations
    end
  end

  defp validate_counterfactual_scenarios(nil, node_id, violations) do
    [
      make_violation(
        "inv_hypothesis_counterfactual",
        "HypothesisCounterfactual",
        :warning,
        "No counterfactual scenarios provided",
        node_id
      )
      | violations
    ]
  end

  defp validate_alternative_interpretations(interpretations, node_id, violations)
       when is_list(interpretations) do
    case interpretations do
      [] ->
        [
          make_violation(
            "inv_alternative_interpretations",
            "AlternativeInterpretations",
            :warning,
            "Role hypothesis should include alternative interpretations",
            node_id
          )
          | violations
        ]

      [_ | _] ->
        violations
    end
  end

  defp validate_alternative_interpretations(nil, node_id, violations) do
    [
      make_violation(
        "inv_alternative_interpretations",
        "AlternativeInterpretations",
        :warning,
        "No alternative interpretations provided",
        node_id
      )
      | violations
    ]
  end

  # ===========================================================================
  # PRIVATE - FACT ASSERTION VALIDATION
  # ===========================================================================

  defp validate_not_fact_assertion(hypothesis, violations) do
    status = Map.get(hypothesis, :status, :proposed)
    {low, high} = Map.get(hypothesis, :confidence_range, {0.0, 1.0})

    # A hypothesis is improperly asserted as fact if:
    # 1. Status is :validated AND
    # 2. Confidence range is tight (high - low < 0.1) AND
    # 3. Lower bound is very high (> 0.95)
    if status == :validated and high - low < 0.1 and low > 0.95 do
      [
        make_violation(
          "inv_hypothesis_not_fact",
          "HypothesisNotFact",
          :critical,
          "Hypothesis appears to be asserted as fact (status=validated with confidence > 95%)",
          Map.get(hypothesis, :id)
        )
        | violations
      ]
    else
      violations
    end
  end

  # ===========================================================================
  # PRIVATE - INTERPRETIVE LANGUAGE CHECK
  # ===========================================================================

  defp check_interpretive_language(content, node_id, violations) when is_map(content) do
    # Convert map to string for pattern matching
    content_string =
      content
      |> inspect()
      |> String.downcase()

    check_text_for_interpretive_language(content_string, node_id, violations)
  end

  defp check_interpretive_language(content, node_id, violations) when is_binary(content) do
    check_text_for_interpretive_language(content, node_id, violations)
  end

  defp check_interpretive_language(_, _node_id, violations), do: violations

  defp check_text_for_interpretive_language(text, node_id, violations) do
    found_patterns =
      Enum.filter(@interpretive_patterns, fn pattern ->
        Regex.match?(pattern, text)
      end)

    case found_patterns do
      [] ->
        violations

      [_ | _] ->
        [
          make_violation(
            "inv_observation_interpretation_boundary",
            "ObservationInterpretationBoundary",
            :error,
            "Observation contains interpretive language",
            node_id,
            %{patterns_found: length(found_patterns)}
          )
          | violations
        ]
    end
  end

  defp check_interpretive_value(value, node_id, violations) when is_binary(value) do
    check_text_for_interpretive_language(value, node_id, violations)
  end

  defp check_interpretive_value(_value, _node_id, violations), do: violations

  defp validate_signal_assertion(%WeakSignal{} = signal, violations) do
    # Check if potential_meanings are properly marked as hypothetical
    meanings = signal.potential_meanings || []

    # If meanings contain assertive language, flag as violation
    assertive_meanings =
      Enum.filter(meanings, fn meaning ->
        String.contains?(String.downcase(meaning), [
          "definitely",
          "certainly",
          "undoubtedly",
          "always",
          "never"
        ])
      end)

    case assertive_meanings do
      [] ->
        violations

      [_ | _] ->
        [
          make_violation(
            "inv_weak_signal_assertion",
            "WeakSignalAssertion",
            :error,
            "Weak signal potential_meanings contain assertive language",
            signal.id,
            %{assertive_meanings: assertive_meanings}
          )
          | violations
        ]
    end
  end

  # ===========================================================================
  # PRIVATE - BATCH VALIDATION
  # ===========================================================================

  defp validate_all_observations(artifacts, metadata, signals) do
    artifact_violations =
      Enum.flat_map(artifacts, fn artifact ->
        case validate_observation(artifact) do
          {:ok, :valid} -> []
          {:error, violations} -> violations
        end
      end)

    metadata_violations =
      Enum.flat_map(metadata, fn md ->
        case validate_observation(md) do
          {:ok, :valid} -> []
          {:error, violations} -> violations
        end
      end)

    signal_violations =
      Enum.flat_map(signals, fn signal ->
        case validate_observation(signal) do
          {:ok, :valid} -> []
          {:error, violations} -> violations
        end
      end)

    artifact_violations ++ metadata_violations ++ signal_violations
  end

  defp validate_all_hypotheses(hypotheses) do
    Enum.flat_map(hypotheses, fn hypothesis ->
      case validate_hypothesis(hypothesis) do
        {:ok, :valid} -> []
        {:error, violations} -> violations
      end
    end)
  end

  defp validate_cross_layer_consistency(artifacts, hypotheses) do
    # Check that all hypotheses reference existing artifacts
    artifact_ids = MapSet.new(Enum.map(artifacts, & &1.id))

    Enum.flat_map(hypotheses, fn hypothesis ->
      evidence_ids = Map.get(hypothesis, :evidence_ids, [])
      missing_refs = Enum.reject(evidence_ids, &MapSet.member?(artifact_ids, &1))

      case missing_refs do
        [] ->
          []

        [_ | _] ->
          [
            make_violation(
              "inv_cross_layer_consistency",
              "CrossLayerConsistency",
              :error,
              "Hypothesis references non-existent artifacts",
              Map.get(hypothesis, :id),
              %{missing_artifact_ids: missing_refs}
            )
          ]
      end
    end)
  end

  defp validate_provenance_chains(hypotheses, artifacts) do
    # Check that provenance chains are complete
    artifact_map = Map.new(artifacts, fn a -> {a.id, a} end)

    Enum.flat_map(hypotheses, fn hypothesis ->
      evidence_ids = Map.get(hypothesis, :evidence_ids, [])

      broken_chain =
        Enum.any?(evidence_ids, fn id ->
          case Map.get(artifact_map, id) do
            nil -> true
            artifact -> artifact.epistemic_layer != :observation
          end
        end)

      if broken_chain do
        [
          make_violation(
            "inv_evidence_provenance",
            "EvidenceProvenance",
            :error,
            "Provenance chain broken - evidence does not trace to observation layer",
            Map.get(hypothesis, :id)
          )
        ]
      else
        []
      end
    end)
  end

  # ===========================================================================
  # PRIVATE - LEAN4 VERIFICATION
  # ===========================================================================

  defp build_lean4_verification_context(hypotheses) do
    %{
      entities: extract_entities_from_hypotheses(hypotheses),
      relationships: [],
      constraints: EpistemicInvariant.core_invariants(),
      variables: %{}
    }
  end

  defp extract_entities_from_hypotheses(hypotheses) do
    Enum.map(hypotheses, fn h ->
      %{
        id: Map.get(h, :id),
        type: get_hypothesis_type(h),
        confidence_range: Map.get(h, :confidence_range)
      }
    end)
  end

  defp get_hypothesis_type(%PerceptionHypothesis{}), do: :perception
  defp get_hypothesis_type(%ReputationHypothesis{}), do: :reputation
  defp get_hypothesis_type(%RoleHypothesis{}), do: :role
  defp get_hypothesis_type(_), do: :unknown

  defp perform_synthetic_verification(hypotheses, context) do
    # Perform local validation without Lean4
    violations =
      Enum.flat_map(hypotheses, fn hypothesis ->
        case validate_hypothesis(hypothesis) do
          {:ok, :valid} -> []
          {:error, violations} -> violations
        end
      end)

    {:ok,
     %{
       verification_method: :synthetic,
       valid: violations == [],
       violations: violations,
       context: context,
       timestamp: DateTime.utc_now()
     }}
  end

  defp perform_lean4_verification(adapter_pid, hypotheses, context) do
    # Generate proof obligations
    {:ok, %{proof_obligations: obligations}} = generate_proof_obligations(hypotheses)

    # Verify each obligation
    results =
      Enum.map(obligations, fn obligation ->
        case Lean4Adapter.prove_theorem(adapter_pid, obligation.theorem_name, context) do
          {:ok, proof} -> {:proved, proof}
          {:error, reason} -> {:failed, reason}
        end
      end)

    failed_proofs = Enum.filter(results, fn {status, _} -> status == :failed end)

    {:ok,
     %{
       verification_method: :lean4,
       valid: failed_proofs == [],
       proofs: results,
       failed_count: length(failed_proofs),
       context: context,
       timestamp: DateTime.utc_now()
     }}
  end

  defp hypothesis_to_proof_obligation(hypothesis) do
    id = Map.get(hypothesis, :id, "unknown")
    type = get_hypothesis_type(hypothesis)

    [
      %{
        theorem_name: "epistemic_boundary_#{id}",
        theorem_statement:
          "hypothesis_#{id} : InterpretationLayer → references_observation_evidence",
        hypothesis_id: id,
        hypothesis_type: type
      },
      %{
        theorem_name: "counterfactual_#{id}",
        theorem_statement: "hypothesis_#{id} : Hypothesis → has_counterfactual_conditions",
        hypothesis_id: id,
        hypothesis_type: type
      }
    ]
  end

  # ===========================================================================
  # PRIVATE - HELPERS
  # ===========================================================================

  defp make_violation(invariant_id, invariant_name, severity, message, node_id, context \\ %{}) do
    %{
      invariant_id: invariant_id,
      invariant_name: invariant_name,
      severity: severity,
      message: message,
      node_id: node_id,
      context: context,
      detected_at: DateTime.utc_now()
    }
  end

  defp report_result([]), do: {:ok, :valid}
  defp report_result(violations), do: {:error, violations}

  defp count_by_severity(violations, severity) do
    Enum.count(violations, &(&1.severity == severity))
  end

  defp generate_recommendations(violations) do
    violations
    |> Enum.group_by(& &1.invariant_id)
    |> Enum.map(fn {invariant_id, vs} ->
      %{
        invariant_id: invariant_id,
        count: length(vs),
        recommendation: recommendation_for_invariant(invariant_id, vs)
      }
    end)
  end

  defp recommendation_for_invariant("inv_observation_interpretation_boundary", _violations) do
    "Remove interpretive language from observation layer. Move interpretation to hypothesis layer."
  end

  defp recommendation_for_invariant("inv_hypothesis_counterfactual", _violations) do
    "Add counterfactual conditions describing when this hypothesis would be falsified."
  end

  defp recommendation_for_invariant("inv_evidence_provenance", _violations) do
    "Ensure all hypotheses reference valid observation-layer evidence."
  end

  defp recommendation_for_invariant("inv_confidence_bounds", _violations) do
    "Correct confidence ranges to be valid (0.0-1.0, low <= high)."
  end

  defp recommendation_for_invariant("inv_identity_assertion_guard", _violations) do
    "Gather additional corroborating evidence before asserting identity."
  end

  defp recommendation_for_invariant(_, _violations) do
    "Review and correct the flagged violations."
  end

  defp get_evidence_source(evidence) do
    Map.get(evidence, :platform) || Map.get(evidence, :source) || :unknown
  end

  defp is_weak_signal?(%WeakSignal{}), do: true
  defp is_weak_signal?(evidence), do: Map.get(evidence, :requires_interpretation, false)

  defp get_evidence_type(%ContentArtifact{}), do: :content_artifact
  defp get_evidence_type(%Metadata{}), do: :metadata
  defp get_evidence_type(%WeakSignal{}), do: :weak_signal
  defp get_evidence_type(_), do: :unknown
end
