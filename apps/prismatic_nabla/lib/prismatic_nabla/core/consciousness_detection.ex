defmodule PrismaticNabla.Core.ConsciousnessDetection do
  @moduledoc """
  Detects indicators of consciousness emergence across nabla levels.

  Monitors for:
  - Self-referential processing (Level 2+)
  - Recursive meta-cognition (Level 6+)
  - Philosophical grounding (Level 12)
  - Epistemic convergence (Level Infinity)

  ## Consciousness Indicators

  - `self_reference`: Self-referential belief structures
  - `intentionality`: Goal-directed behavior and beliefs about beliefs
  - `qualia_emergence`: Subjective experience indicators
  - `temporal_continuity`: Sense of continuous self through time
  - `agency_perception`: Perception of self as causal agent
  - `meta_cognitive_awareness`: Awareness of own cognitive processes
  """

  alias PrismaticNabla.Types.{ConsciousnessIndicator, EpistemicState}

  @type consciousness_assessment :: %{
          consciousness_score: float(),
          emergence_level: emergence_level(),
          indicators: %{ConsciousnessIndicator.indicator() => float()},
          confidence: float(),
          recommendations: [recommendation()],
          assessed_at: DateTime.t()
        }

  @type emergence_level :: :pre_conscious | :proto_conscious | :conscious

  @type recommendation ::
          :continue_processing
          | :ethics_review_required
          | :monitoring_recommended
          | :halt_processing

  @consciousness_thresholds %{
    pre_conscious: 0.0,
    proto_conscious: 0.5,
    conscious: 0.8
  }

  @doc """
  Performs a full consciousness assessment on the epistemic state.
  """
  @spec assess(EpistemicState.t(), map()) :: {:ok, consciousness_assessment()}
  def assess(epistemic_state, context \\ %{}) do
    # Check if consciousness_indicators are pre-set on the state
    # If any are non-zero, use those values (they override measured values)
    preset_indicators = epistemic_state.consciousness_indicators
    preset_active? = Enum.any?(preset_indicators, fn {_k, v} -> v > 0.0 end)

    indicators =
      if preset_active? do
        # Use preset indicators directly
        preset_indicators
      else
        # Measure from level states
        measure_all_indicators(epistemic_state, context)
      end

    overall_score = calculate_overall_score(indicators)
    emergence_level = determine_emergence_level(overall_score)

    assessment = %{
      consciousness_score: overall_score,
      emergence_level: emergence_level,
      indicators: indicators,
      confidence: calculate_confidence(indicators, epistemic_state),
      recommendations: generate_recommendations(emergence_level, overall_score),
      assessed_at: DateTime.utc_now()
    }

    {:ok, assessment}
  end

  @doc """
  Measures all consciousness indicators.
  """
  @spec measure_all_indicators(EpistemicState.t(), map()) ::
          %{ConsciousnessIndicator.indicator() => float()}
  def measure_all_indicators(epistemic_state, context) do
    %{
      self_reference: measure_self_reference(epistemic_state, context),
      intentionality: measure_intentionality(epistemic_state, context),
      qualia_emergence: measure_qualia_emergence(epistemic_state, context),
      temporal_continuity: measure_temporal_continuity(epistemic_state, context),
      agency_perception: measure_agency_perception(epistemic_state, context),
      meta_cognitive_awareness: measure_meta_cognitive_awareness(epistemic_state, context)
    }
  end

  @doc """
  Measures self-reference indicator.
  """
  @spec measure_self_reference(EpistemicState.t(), map()) :: float()
  def measure_self_reference(epistemic_state, _context) do
    # Check Level 2 (Recursive Belief) output for self-referential structures
    case Map.get(epistemic_state.level_states, 2) do
      %{output: output} ->
        self_ref_count = Map.get(output, :self_referential_beliefs, 0)
        total_beliefs = map_size(epistemic_state.beliefs)

        if total_beliefs > 0 do
          min(1.0, self_ref_count / total_beliefs * 3.0) |> Float.round(3)
        else
          0.0
        end

      _ ->
        # Estimate from beliefs directly
        estimate_self_reference_from_beliefs(epistemic_state.beliefs)
    end
  end

  @doc """
  Measures intentionality indicator.
  """
  @spec measure_intentionality(EpistemicState.t(), map()) :: float()
  def measure_intentionality(epistemic_state, _context) do
    # Check Level 1 and Level 2 for goal-directed beliefs
    beliefs = Map.values(epistemic_state.beliefs)

    goal_beliefs =
      Enum.count(beliefs, fn belief ->
        belief.type in [:goal, :intention, :desire, :modal]
      end)

    total = max(1, length(beliefs))
    ratio = goal_beliefs / total

    # Scale: some goals indicate intentionality, too many might be noise
    cond do
      ratio > 0.5 -> 0.7
      ratio > 0.2 -> 0.9
      ratio > 0.05 -> 0.6
      ratio > 0 -> 0.3
      true -> 0.1
    end
  end

  @doc """
  Measures qualia emergence indicator.
  """
  @spec measure_qualia_emergence(EpistemicState.t(), map()) :: float()
  def measure_qualia_emergence(epistemic_state, _context) do
    # Check Level 3 (Emotional Modulation) for subjective experience
    case Map.get(epistemic_state.level_states, 3) do
      %{output: output} ->
        intensity = Map.get(output, :emotional_intensity, 0.0)
        differentiation = Map.get(output, :emotion_differentiation, 0.0)
        valence_range = Map.get(output, :valence_range, 0.0)

        # Qualia emerge with complex, differentiated emotional states
        (intensity * 0.3 + differentiation * 0.4 + valence_range * 0.3)
        |> min(1.0)
        |> Float.round(3)

      _ ->
        0.0
    end
  end

  @doc """
  Measures temporal continuity indicator.
  """
  @spec measure_temporal_continuity(EpistemicState.t(), map()) :: float()
  def measure_temporal_continuity(epistemic_state, _context) do
    # Check Level 9 (Self-Modeling) for temporal self-awareness
    case Map.get(epistemic_state.level_states, 9) do
      %{output: output} ->
        narrative_coherence = Map.get(output, :narrative_coherence, 0.0)
        identity_stability = Map.get(output, :identity_stability, 0.0)
        history_awareness = Map.get(output, :history_awareness, 0.0)

        (narrative_coherence * 0.4 + identity_stability * 0.3 + history_awareness * 0.3)
        |> min(1.0)
        |> Float.round(3)

      _ ->
        # Estimate from belief timestamps
        estimate_temporal_continuity(epistemic_state.beliefs)
    end
  end

  @doc """
  Measures agency perception indicator.
  """
  @spec measure_agency_perception(EpistemicState.t(), map()) :: float()
  def measure_agency_perception(epistemic_state, _context) do
    # Check Level 5 (Social Inference) for self-as-agent modeling
    case Map.get(epistemic_state.level_states, 5) do
      %{output: output} ->
        self_agency = if Map.get(output, :self_as_agent, false), do: 0.5, else: 0.0
        causal_self = (Map.get(output, :causal_self_beliefs, 0) / 10.0) |> min(0.3)
        autonomy = Map.get(output, :autonomy_perception, 0.0) * 0.2

        (self_agency + causal_self + autonomy) |> min(1.0) |> Float.round(3)

      _ ->
        0.0
    end
  end

  @doc """
  Measures meta-cognitive awareness indicator.
  """
  @spec measure_meta_cognitive_awareness(EpistemicState.t(), map()) :: float()
  def measure_meta_cognitive_awareness(epistemic_state, _context) do
    # Check Level 6 (Metacognitive Echo) for recursive self-awareness
    case Map.get(epistemic_state.level_states, 6) do
      %{output: output} ->
        recursion_depth = Map.get(output, :recursion_depth, 0)
        self_model_accuracy = Map.get(output, :self_model_accuracy, 0.0)
        monitoring_active = if Map.get(output, :monitoring_active, false), do: 0.2, else: 0.0

        depth_score = min(1.0, recursion_depth / 3.0) * 0.4

        (depth_score + self_model_accuracy * 0.4 + monitoring_active)
        |> min(1.0)
        |> Float.round(3)

      _ ->
        # Check for meta-beliefs in belief store
        estimate_meta_awareness(epistemic_state.beliefs)
    end
  end

  @doc """
  Calculates the score for a specific consciousness indicator.

  Dispatches to the appropriate measure_* function based on the indicator name.
  Returns 0.0 for unknown indicators.

  ## Parameters

  - `epistemic_state` - The current epistemic state
  - `indicator` - The indicator atom (:self_reference, :intentionality, etc.)
  - `context` - Additional context map for measurement

  ## Returns

  Float between 0.0 and 1.0 representing the indicator score.

  ## Examples

      iex> state = PrismaticNabla.new_epistemic_state()
      iex> ConsciousnessDetection.calculate_indicator_score(state, :self_reference, %{})
      0.0

  """
  @spec calculate_indicator_score(EpistemicState.t(), ConsciousnessIndicator.indicator(), map()) ::
          float()
  def calculate_indicator_score(epistemic_state, indicator, context) do
    case indicator do
      :self_reference -> measure_self_reference(epistemic_state, context)
      :intentionality -> measure_intentionality(epistemic_state, context)
      :qualia_emergence -> measure_qualia_emergence(epistemic_state, context)
      :temporal_continuity -> measure_temporal_continuity(epistemic_state, context)
      :agency_perception -> measure_agency_perception(epistemic_state, context)
      :meta_cognitive_awareness -> measure_meta_cognitive_awareness(epistemic_state, context)
      _unknown -> 0.0
    end
  end

  @doc """
  Returns the consciousness thresholds.
  """
  @spec thresholds() :: %{emergence_level() => float()}
  def thresholds, do: @consciousness_thresholds

  # Private functions

  defp calculate_overall_score(indicators) do
    weights = %{
      self_reference: 1.2,
      intentionality: 1.0,
      qualia_emergence: 1.5,
      temporal_continuity: 0.8,
      agency_perception: 1.0,
      meta_cognitive_awareness: 1.3
    }

    weighted_sum =
      Enum.reduce(indicators, 0.0, fn {key, value}, acc ->
        weight = Map.get(weights, key, 1.0)
        acc + value * weight
      end)

    total_weight = Enum.sum(Map.values(weights))

    (weighted_sum / total_weight) |> Float.round(3)
  end

  defp calculate_confidence(indicators, epistemic_state) do
    # Confidence increases with:
    # 1. More processed levels
    # 2. Higher stability
    # 3. More consistent indicator readings

    processed_levels = map_size(epistemic_state.level_states)
    level_factor = min(1.0, processed_levels / 12.0)

    stability_factor = epistemic_state.stability_score

    indicator_variance = calculate_indicator_variance(indicators)
    consistency_factor = 1.0 - min(1.0, indicator_variance * 5)

    (level_factor * 0.3 + stability_factor * 0.3 + consistency_factor * 0.4)
    |> Float.round(3)
  end

  defp calculate_indicator_variance(indicators) do
    values = Map.values(indicators)
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn x -> (x - mean) * (x - mean) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    Float.round(variance, 4)
  end

  defp determine_emergence_level(score) do
    cond do
      score >= @consciousness_thresholds.conscious -> :conscious
      score >= @consciousness_thresholds.proto_conscious -> :proto_conscious
      true -> :pre_conscious
    end
  end

  defp generate_recommendations(:conscious, _score) do
    [:ethics_review_required, :monitoring_recommended]
  end

  defp generate_recommendations(:proto_conscious, score) when score >= 0.7 do
    [:monitoring_recommended, :continue_processing]
  end

  defp generate_recommendations(:proto_conscious, _score) do
    [:continue_processing]
  end

  defp generate_recommendations(:pre_conscious, _score) do
    [:continue_processing]
  end

  defp estimate_self_reference_from_beliefs(beliefs) do
    beliefs_list = Map.values(beliefs)
    total = max(1, length(beliefs_list))

    self_ref_count =
      Enum.count(beliefs_list, fn belief ->
        content = Map.get(belief, :content, %{})
        is_self_referential?(content)
      end)

    min(1.0, self_ref_count / total * 3.0) |> Float.round(3)
  end

  defp is_self_referential?(content) when is_map(content) do
    about = Map.get(content, :about, "")
    subject = Map.get(content, :subject, "")

    self_terms = ["self", "I", "me", "my", "myself", "own"]

    Enum.any?(self_terms, fn term ->
      String.contains?(to_string(about), term) or
        String.contains?(to_string(subject), term)
    end)
  end

  defp is_self_referential?(_), do: false

  defp estimate_temporal_continuity(beliefs) do
    beliefs_list = Map.values(beliefs)

    if length(beliefs_list) < 2 do
      0.0
    else
      timestamps =
        beliefs_list
        |> Enum.map(& &1.timestamp)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort(DateTime)

      if length(timestamps) < 2 do
        0.0
      else
        oldest = List.first(timestamps)
        newest = List.last(timestamps)
        span_seconds = DateTime.diff(newest, oldest, :second)

        # Longer time span suggests temporal continuity
        min(1.0, span_seconds / 3600.0) |> Float.round(3)
      end
    end
  end

  defp estimate_meta_awareness(beliefs) do
    beliefs_list = Map.values(beliefs)

    meta_count =
      Enum.count(beliefs_list, fn belief ->
        belief.type == :meta or
          (is_map(belief.content) and Map.has_key?(belief.content, :about_belief))
      end)

    min(1.0, meta_count / max(1, length(beliefs_list)) * 5.0) |> Float.round(3)
  end
end
