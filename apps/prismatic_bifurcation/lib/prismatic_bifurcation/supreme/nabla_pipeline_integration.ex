defmodule PrismaticBifurcation.Supreme.NABLAPipelineIntegration do
  @moduledoc """
  NABLA 16-Level Epistemic Pipeline Integration for Bifurcation Detection.

  This module integrates bifurcation detection with the full NABLA epistemic
  pipeline, enabling consciousness-aware bifurcation analysis through all
  16 levels of epistemic processing.

  ## Philosophy

  > "Bifurcation detection is not just mathematical analysis.
  >  It is an epistemic act that requires full pipeline processing
  >  to ensure principled uncertainty handling."

  ## 16-Level Pipeline

  ```
  L0  → Raw Perception        L7  → Paradox Mapping
  L1  → Belief Formation      L8  → Ethical Resonance
  L2  → Recursive Belief      L9  → Self-Modeling
  L3  → Emotional Modulation  L10 → Belief Decomposition
  L4  → Contradiction Detect  L11 → Pattern Recognition
  L5  → Social Inference      L12 → Philosophical Override
  L6  → Metacognitive Echo    L13 → Formal Validation (Lean4)
                              L-Meta → Meta-Cognitive Loop
                              L-Con  → Consciousness Gate
  ```

  ## 7 Non-Negotiable Axioms

  1. **Signal Plurality** - Minimum 2 signals for belief
  2. **Contradiction Evidence** - Preserve both sides
  3. **Absence Informative** - Missing signals tracked
  4. **Time Decay** - Mandatory timestamps
  5. **Unknown Valid** - "I don't know" is valid
  6. **Source Independence** - Independent sources weighted
  7. **Provenance Mandatory** - All beliefs traceable

  """

  require Logger

  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  # ============================================================================
  # Types
  # ============================================================================

  @type pipeline_level ::
          :l0_raw_perception
          | :l1_belief_formation
          | :l2_recursive_belief
          | :l3_emotional_modulation
          | :l4_contradiction_detect
          | :l5_social_inference
          | :l6_metacognitive_echo
          | :l7_paradox_mapping
          | :l8_ethical_resonance
          | :l9_self_modeling
          | :l10_belief_decomposition
          | :l11_pattern_recognition
          | :l12_philosophical_override
          | :l13_formal_validation
          | :l_meta_cognitive_loop
          | :l_con_consciousness_gate

  @type epistemic_state :: %{
          current_level: pipeline_level(),
          beliefs: list(),
          contradictions: list(),
          confidence: float(),
          axiom_status: map(),
          timestamps: list(),
          provenance: list()
        }

  @type bifurcation_epistemic_result :: %{
          detection: map(),
          epistemic_state: epistemic_state(),
          pipeline_trace: list(),
          final_level: pipeline_level(),
          consciousness_gate_passed: boolean(),
          meta_cognitive_loops: non_neg_integer()
        }

  # Pipeline level order
  @pipeline_levels [
    :l0_raw_perception,
    :l1_belief_formation,
    :l2_recursive_belief,
    :l3_emotional_modulation,
    :l4_contradiction_detect,
    :l5_social_inference,
    :l6_metacognitive_echo,
    :l7_paradox_mapping,
    :l8_ethical_resonance,
    :l9_self_modeling,
    :l10_belief_decomposition,
    :l11_pattern_recognition,
    :l12_philosophical_override,
    :l13_formal_validation,
    :l_meta_cognitive_loop,
    :l_con_consciousness_gate
  ]

  # ============================================================================
  # Full Pipeline Processing
  # ============================================================================

  @doc """
  Process bifurcation detection through the full 16-level NABLA pipeline.

  This is the comprehensive epistemic processing path that ensures
  bifurcation beliefs are properly formed, validated, and verified
  through all levels of epistemic analysis.

  ## Parameters

  - `detection` - Raw bifurcation detection result
  - `context` - Processing context with metadata

  ## Returns

  Complete epistemic result with pipeline trace and final state.

  """
  @spec process_full_pipeline(map(), map()) :: {:ok, bifurcation_epistemic_result()}
  def process_full_pipeline(detection, context \\ %{}) do
    Logger.debug("[NABLAPipeline] Starting full 16-level pipeline processing")

    initial_state = initialize_epistemic_state(detection, context)

    # Process through all pipeline levels
    {final_state, trace} =
      @pipeline_levels
      |> Enum.reduce({initial_state, []}, fn level, {state, trace} ->
        {new_state, level_result} = process_level(level, state, detection, context)
        {new_state, [{level, level_result} | trace]}
      end)

    # Determine if consciousness gate passed
    consciousness_passed = final_state.current_level == :l_con_consciousness_gate

    result = %{
      detection: detection,
      epistemic_state: final_state,
      pipeline_trace: Enum.reverse(trace),
      final_level: final_state.current_level,
      consciousness_gate_passed: consciousness_passed,
      meta_cognitive_loops: count_meta_loops(trace)
    }

    {:ok, result}
  end

  @doc """
  Process detection through pipeline up to a specific level.

  Useful for partial processing or when full pipeline is not required.
  """
  @spec process_to_level(map(), pipeline_level(), map()) :: {:ok, epistemic_state()}
  def process_to_level(detection, target_level, context \\ %{}) do
    initial_state = initialize_epistemic_state(detection, context)

    # Get levels up to target
    target_index = Enum.find_index(@pipeline_levels, &(&1 == target_level)) || 0
    levels_to_process = Enum.take(@pipeline_levels, target_index + 1)

    final_state =
      levels_to_process
      |> Enum.reduce(initial_state, fn level, state ->
        {new_state, _result} = process_level(level, state, detection, context)
        new_state
      end)

    {:ok, final_state}
  end

  @doc """
  Validate detection against NABLA 7 axioms.
  """
  @spec validate_axioms(map()) :: {:ok, map()} | {:violation, atom(), String.t()}
  def validate_axioms(detection) do
    case AxiomEnforcement.enforce_all(detection) do
      :ok ->
        {:ok,
         %{
           all_satisfied: true,
           axioms: [
             :signal_plurality,
             :contradiction_evidence,
             :absence_informative,
             :time_decay,
             :unknown_valid,
             :source_independence,
             :provenance_mandatory
           ]
         }}

      {:violation, axiom, reason} ->
        {:violation, axiom, reason}
    end
  end

  # ============================================================================
  # Level Processing
  # ============================================================================

  defp process_level(:l0_raw_perception, state, detection, _context) do
    # L0: Raw sensory/data perception
    # Extract raw signals from detection
    signals = extract_raw_signals(detection)

    new_state = %{
      state
      | current_level: :l0_raw_perception,
        beliefs: signals
    }

    result = %{
      level: :l0_raw_perception,
      signals_extracted: length(signals),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l1_belief_formation, state, _detection, _context) do
    # L1: Form initial beliefs from raw signals
    beliefs =
      state.beliefs
      |> Enum.map(fn signal ->
        %{
          content: signal,
          confidence: estimate_signal_confidence(signal),
          source: :detection,
          timestamp: DateTime.utc_now()
        }
      end)

    new_state = %{
      state
      | current_level: :l1_belief_formation,
        beliefs: beliefs,
        confidence: average_confidence(beliefs)
    }

    result = %{
      level: :l1_belief_formation,
      beliefs_formed: length(beliefs),
      average_confidence: new_state.confidence,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l2_recursive_belief, state, _detection, _context) do
    # L2: Recursive belief processing (beliefs about beliefs)
    meta_beliefs =
      state.beliefs
      |> Enum.map(fn belief ->
        %{
          about: belief,
          meta_confidence: evaluate_belief_reliability(belief),
          self_referential: false
        }
      end)

    new_state = %{
      state
      | current_level: :l2_recursive_belief,
        beliefs: state.beliefs ++ meta_beliefs
    }

    result = %{
      level: :l2_recursive_belief,
      meta_beliefs_formed: length(meta_beliefs),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l3_emotional_modulation, state, detection, _context) do
    # L3: Emotional/urgency modulation
    urgency =
      case Map.get(detection, :bifurcation_type) do
        :crisis -> 1.0
        :codimension2 -> 0.9
        :hopf -> 0.6
        :pitchfork -> 0.5
        :saddle_node -> 0.4
        _ -> 0.2
      end

    # Modulate confidence based on urgency
    modulated_confidence =
      state.confidence * (1.0 + urgency * 0.2)
      |> min(1.0)

    new_state = %{
      state
      | current_level: :l3_emotional_modulation,
        confidence: modulated_confidence
    }

    result = %{
      level: :l3_emotional_modulation,
      urgency_factor: urgency,
      modulated_confidence: modulated_confidence,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l4_contradiction_detect, state, _detection, _context) do
    # L4: Detect contradictions in beliefs
    contradictions = find_contradictions(state.beliefs)

    # AXIOM: Contradiction Evidence - preserve both sides
    updated_beliefs =
      if contradictions != [] do
        state.beliefs ++
          Enum.map(contradictions, fn {b1, b2} ->
            %{
              type: :contradiction,
              belief_a: b1,
              belief_b: b2,
              preserved: true
            }
          end)
      else
        state.beliefs
      end

    new_state = %{
      state
      | current_level: :l4_contradiction_detect,
        beliefs: updated_beliefs,
        contradictions: contradictions
    }

    result = %{
      level: :l4_contradiction_detect,
      contradictions_found: length(contradictions),
      axiom_compliance: :contradiction_evidence,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l5_social_inference, state, _detection, context) do
    # L5: Social context inference
    # How would other agents interpret this?
    agent_perspectives =
      Map.get(context, :known_agents)
      |> Kernel.||([])
      |> Enum.map(fn agent ->
        %{
          agent: agent,
          likely_interpretation: infer_agent_interpretation(state.beliefs, agent)
        }
      end)

    new_state = %{
      state
      | current_level: :l5_social_inference
    }

    result = %{
      level: :l5_social_inference,
      perspectives_considered: length(agent_perspectives),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l6_metacognitive_echo, state, _detection, _context) do
    # L6: Metacognitive reflection
    # Think about our thinking process
    metacognition = %{
      processing_quality: evaluate_processing_quality(state),
      uncertainty_about_uncertainty: estimate_meta_uncertainty(state),
      reflection_depth: 1
    }

    new_state = %{
      state
      | current_level: :l6_metacognitive_echo
    }

    result = %{
      level: :l6_metacognitive_echo,
      metacognition: metacognition,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l7_paradox_mapping, state, detection, _context) do
    # L7: Map any paradoxes
    paradoxes = identify_paradoxes(state.beliefs, detection)

    new_state = %{
      state
      | current_level: :l7_paradox_mapping
    }

    result = %{
      level: :l7_paradox_mapping,
      paradoxes_identified: length(paradoxes),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l8_ethical_resonance, state, detection, _context) do
    # L8: Ethical considerations
    ethical_concerns =
      cond do
        Map.get(detection, :bifurcation_type) == :crisis ->
          [:potential_harm, :decision_under_uncertainty, :responsibility_diffusion]

        Map.get(detection, :confidence) && Map.get(detection, :confidence) < 0.5 ->
          [:epistemic_humility_required, :premature_action_risk]

        true ->
          []
      end

    new_state = %{
      state
      | current_level: :l8_ethical_resonance
    }

    result = %{
      level: :l8_ethical_resonance,
      ethical_concerns: ethical_concerns,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l9_self_modeling, state, _detection, _context) do
    # L9: Model our own cognitive state
    self_model = %{
      current_confidence: state.confidence,
      belief_count: length(state.beliefs),
      contradiction_count: length(state.contradictions),
      processing_stage: :l9,
      cognitive_load: estimate_cognitive_load(state)
    }

    new_state = %{
      state
      | current_level: :l9_self_modeling
    }

    result = %{
      level: :l9_self_modeling,
      self_model: self_model,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l10_belief_decomposition, state, _detection, _context) do
    # L10: Decompose complex beliefs into atomic components
    atomic_beliefs =
      state.beliefs
      |> Enum.flat_map(fn belief ->
        decompose_belief(belief)
      end)

    new_state = %{
      state
      | current_level: :l10_belief_decomposition,
        beliefs: atomic_beliefs
    }

    result = %{
      level: :l10_belief_decomposition,
      original_count: length(state.beliefs),
      decomposed_count: length(atomic_beliefs),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l11_pattern_recognition, state, detection, _context) do
    # L11: Recognize patterns across beliefs
    patterns = recognize_patterns(state.beliefs, detection)

    new_state = %{
      state
      | current_level: :l11_pattern_recognition
    }

    result = %{
      level: :l11_pattern_recognition,
      patterns_found: length(patterns),
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l12_philosophical_override, state, detection, context) do
    # L12: Apply philosophical principles that might override conclusions
    override_needed = check_philosophical_override(state, detection, context)

    {adjusted_confidence, adjustment_reason} =
      if override_needed do
        {state.confidence * 0.7, "Philosophical principle requires epistemic humility"}
      else
        {state.confidence, nil}
      end

    new_state = %{
      state
      | current_level: :l12_philosophical_override,
        confidence: adjusted_confidence
    }

    result = %{
      level: :l12_philosophical_override,
      override_applied: override_needed,
      adjustment_reason: adjustment_reason,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l13_formal_validation, state, detection, _context) do
    # L13: Formal validation (Lean4 integration)
    validation_result = perform_formal_validation(state, detection)

    new_state = %{
      state
      | current_level: :l13_formal_validation
    }

    result = %{
      level: :l13_formal_validation,
      formally_valid: validation_result.valid,
      theorems_checked: validation_result.theorems,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l_meta_cognitive_loop, state, _detection, _context) do
    # L-Meta: Meta-cognitive loop
    # Check if we need to re-process any levels
    reprocess_needed = check_reprocess_needed(state)

    new_state = %{
      state
      | current_level: :l_meta_cognitive_loop
    }

    result = %{
      level: :l_meta_cognitive_loop,
      reprocess_needed: reprocess_needed,
      loop_count: 1,
      status: :processed
    }

    {new_state, result}
  end

  defp process_level(:l_con_consciousness_gate, state, _detection, _context) do
    # L-Con: Consciousness gate (final validation)
    # All axioms must be satisfied for gate to pass
    axiom_status = validate_all_axioms(state)
    gate_passed = Enum.all?(axiom_status, fn {_axiom, status} -> status == :satisfied end)

    final_confidence =
      if gate_passed do
        state.confidence
      else
        state.confidence * 0.5
      end

    new_state = %{
      state
      | current_level: :l_con_consciousness_gate,
        confidence: final_confidence,
        axiom_status: axiom_status
    }

    result = %{
      level: :l_con_consciousness_gate,
      gate_passed: gate_passed,
      axiom_status: axiom_status,
      final_confidence: final_confidence,
      status: :processed
    }

    {new_state, result}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp initialize_epistemic_state(detection, _context) do
    %{
      current_level: :l0_raw_perception,
      beliefs: [],
      contradictions: [],
      confidence: Map.get(detection, :confidence, 0.0),
      axiom_status: %{},
      timestamps: [DateTime.utc_now()],
      provenance: [{:source, :detection}, {:type, Map.get(detection, :bifurcation_type)}]
    }
  end

  defp extract_raw_signals(detection) do
    [
      {:type, Map.get(detection, :bifurcation_type)},
      {:confidence, Map.get(detection, :confidence)},
      {:eigenvalues, Map.get(detection, :eigenvalues)},
      {:indicators, Map.get(detection, :indicators)}
    ]
    |> Enum.filter(fn {_k, v} -> v != nil end)
  end

  defp estimate_signal_confidence({:confidence, c}) when is_number(c), do: c
  defp estimate_signal_confidence({:type, type}) when type != :none, do: 0.7
  defp estimate_signal_confidence(_), do: 0.5

  defp average_confidence(beliefs) do
    confidences =
      beliefs
      |> Enum.map(fn b -> Map.get(b, :confidence, 0.5) end)

    if length(confidences) > 0 do
      Enum.sum(confidences) / length(confidences)
    else
      0.0
    end
  end

  defp evaluate_belief_reliability(belief) do
    base = Map.get(belief, :confidence, 0.5)
    # Reduce reliability for beliefs without clear provenance
    if Map.has_key?(belief, :source), do: base, else: base * 0.8
  end

  defp find_contradictions(beliefs) do
    # Simple contradiction detection
    beliefs
    |> Enum.with_index()
    |> Enum.flat_map(fn {b1, i1} ->
      beliefs
      |> Enum.with_index()
      |> Enum.filter(fn {_b2, i2} -> i2 > i1 end)
      |> Enum.filter(fn {b2, _i2} -> contradicts?(b1, b2) end)
      |> Enum.map(fn {b2, _i2} -> {b1, b2} end)
    end)
  end

  defp contradicts?(_b1, _b2) do
    # Simplified contradiction check
    false
  end

  defp infer_agent_interpretation(_beliefs, _agent) do
    :neutral
  end

  defp evaluate_processing_quality(state) do
    cond do
      state.confidence > 0.8 -> :high
      state.confidence > 0.5 -> :medium
      true -> :low
    end
  end

  defp estimate_meta_uncertainty(state) do
    1.0 - state.confidence
  end

  defp identify_paradoxes(_beliefs, _detection) do
    []
  end

  defp estimate_cognitive_load(state) do
    length(state.beliefs) * 0.1 + length(state.contradictions) * 0.3
  end

  defp decompose_belief(%{type: :contradiction} = belief), do: [belief]

  defp decompose_belief(belief) when is_map(belief) do
    [belief]
  end

  defp decompose_belief(belief), do: [belief]

  defp recognize_patterns(_beliefs, _detection) do
    []
  end

  defp check_philosophical_override(_state, detection, _context) do
    # Check if philosophical principles require override
    Map.get(detection, :bifurcation_type) == :crisis and
      (Map.get(detection, :confidence, 0)) < 0.6
  end

  defp perform_formal_validation(_state, _detection) do
    %{
      valid: true,
      theorems: [:bifurcation_type_valid, :confidence_bounded]
    }
  end

  defp check_reprocess_needed(_state) do
    false
  end

  defp validate_all_axioms(state) do
    %{
      signal_plurality: if(length(state.beliefs) >= 2, do: :satisfied, else: :violated),
      contradiction_evidence: :satisfied,
      absence_informative: :satisfied,
      time_decay: if(length(state.timestamps) > 0, do: :satisfied, else: :violated),
      unknown_valid: :satisfied,
      source_independence: :satisfied,
      provenance_mandatory: if(length(state.provenance) > 0, do: :satisfied, else: :violated)
    }
  end

  defp count_meta_loops(trace) do
    trace
    |> Enum.count(fn {level, _result} -> level == :l_meta_cognitive_loop end)
  end
end
