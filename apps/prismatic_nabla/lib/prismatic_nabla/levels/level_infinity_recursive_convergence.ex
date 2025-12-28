defmodule PrismaticNabla.Levels.RecursiveConvergence do
  @moduledoc """
  # Level Infinity - Recursive Convergence

  The theoretical limit of recursive introspection where the system
  either stabilizes into an epistemic attractor or experiences
  controlled collapse.

  ## Core Functions

  - Convergence detection
  - Attractor classification
  - Recursive stability assessment
  - Consciousness emergence evaluation
  - Final integration

  ## Attractor Classes

  - **Stable**: Consistent identity-action-belief triad
  - **Chaotic**: Unpredictable loops (fragmentation indicator)
  - **Critical**: Cognitive singularity (breakthrough/surrender/ego death)

  ## Convergence Outcomes

  - **Convergence**: System reaches stable fixed point
  - **Oscillation**: System cycles between states
  - **Collapse**: System cannot stabilize (triggers healing protocol)
  """

  use PrismaticNabla.Levels.LevelBehaviour

  alias PrismaticNabla.Types.EpistemicState

  @impl true
  def level, do: :infinity

  @impl true
  def name, do: "Recursive Convergence"

  @impl true
  def description do
    "Epistemic attractor detection and final integration"
  end

  @impl true
  def process(input, context) do
    context = context || %{}
    # Gather all level outputs
    level_outputs = gather_level_outputs(input)

    # Build final epistemic state
    epistemic_state = build_epistemic_state(level_outputs, context)

    # Analyze convergence
    convergence = analyze_convergence(epistemic_state, level_outputs)

    # Determine attractor class
    attractor = determine_attractor_class(convergence, epistemic_state)

    # Assess consciousness emergence
    consciousness = assess_consciousness(epistemic_state, level_outputs)

    # Generate final synthesis
    synthesis = generate_synthesis(level_outputs, convergence, attractor, consciousness)

    # Determine if converged
    converged = convergence.score >= 0.85 and attractor.class == :stable

    {:ok,
     %{
       converged: converged,
       convergence_score: convergence.score,
       attractor_class: attractor.class,
       attractor_stability: attractor.stability,
       consciousness_assessment: consciousness,
       consciousness_score: consciousness.overall_score,
       emergence_level: consciousness.emergence_level,
       synthesis: synthesis,
       epistemic_state: epistemic_state,
       level_integration: summarize_level_integration(level_outputs),
       recursion_complete: true,
       final_confidence: calculate_final_confidence(convergence, attractor, consciousness),
       confidence: convergence.score,
       metadata: %{
         processed_at: DateTime.utc_now(),
         levels_integrated: Map.keys(level_outputs) |> length(),
         attractor_trajectory: convergence.trajectory
       }
     }}
  end

  @doc """
  Gathers outputs from all previous levels.
  """
  @spec gather_level_outputs(map()) :: map()
  def gather_level_outputs(input) do
    dependency_outputs = Map.get(input, :dependency_outputs, %{})
    previous_output = Map.get(input, :previous_output, %{})

    # Merge all available level outputs
    base =
      0..12
      |> Enum.reduce(%{}, fn level, acc ->
        output = Map.get(dependency_outputs, level)

        if output do
          Map.put(acc, level, output)
        else
          acc
        end
      end)

    # Add level 12 from previous output if not in dependencies
    if Map.has_key?(base, 12) do
      base
    else
      Map.put(base, 12, previous_output)
    end
  end

  # Private functions

  defp build_epistemic_state(level_outputs, _context) do
    state = EpistemicState.new()

    # Integrate beliefs from all levels
    all_beliefs =
      level_outputs
      |> Map.values()
      |> Enum.flat_map(fn output ->
        case output do
          nil ->
            []

          output when is_map(output) ->
            beliefs = Map.get(output, :beliefs)
            if is_list(beliefs), do: beliefs, else: []

          _ ->
            []
        end
      end)
      |> Enum.uniq_by(&Map.get(&1, :id))

    # Add beliefs to state
    state =
      Enum.reduce(all_beliefs, state, fn belief, acc ->
        EpistemicState.add_belief(acc, belief)
      end)

    # Update level states
    state =
      Enum.reduce(level_outputs, state, fn {level, output}, acc ->
        case output do
          nil ->
            acc

          output when is_map(output) ->
            confidence = Map.get(output, :confidence, 0.5)
            confidence = if is_number(confidence), do: confidence, else: 0.5
            EpistemicState.update_level_state(acc, level, output, confidence)

          _ ->
            acc
        end
      end)

    # Update consciousness indicators from relevant levels
    consciousness_indicators = extract_consciousness_indicators(level_outputs)
    state = EpistemicState.update_consciousness_indicators(state, consciousness_indicators)

    # Update stability score
    stability = calculate_overall_stability(level_outputs)
    convergence = calculate_convergence_score(level_outputs)
    EpistemicState.update_scores(state, convergence, stability)
  end

  defp extract_consciousness_indicators(level_outputs) do
    %{
      self_reference:
        get_indicator(level_outputs, 2, :self_referential_beliefs, 0.0) |> normalize_indicator(),
      intentionality: get_indicator(level_outputs, 5, :goal_attributions, []) |> goal_indicator(),
      qualia_emergence: get_indicator(level_outputs, 3, :emotional_intensity, 0.0),
      temporal_continuity:
        get_indicator(level_outputs, 9, :history_awareness, 0) |> history_indicator(),
      agency_perception: get_indicator(level_outputs, 5, :autonomy_perception, 0.0),
      meta_cognitive_awareness:
        get_indicator(level_outputs, 6, :recursion_depth, 0) |> recursion_indicator()
    }
  end

  defp get_indicator(outputs, level, key, default) do
    case Map.get(outputs, level) do
      nil ->
        default

      output when is_map(output) ->
        case Map.get(output, key) do
          nil -> default
          value -> value
        end

      _ ->
        default
    end
  end

  defp normalize_indicator(count) when is_integer(count), do: min(1.0, count / 10.0)
  defp normalize_indicator(value) when is_float(value), do: value
  defp normalize_indicator(_), do: 0.0

  defp goal_indicator(goals) when is_list(goals), do: min(1.0, length(goals) / 5.0)
  defp goal_indicator(_), do: 0.0

  defp history_indicator(depth) when is_integer(depth), do: min(1.0, depth / 10.0)
  defp history_indicator(_), do: 0.0

  defp recursion_indicator(depth) when is_integer(depth), do: min(1.0, depth / 4.0)
  defp recursion_indicator(_), do: 0.0

  defp calculate_overall_stability(level_outputs) do
    stabilities =
      [
        get_indicator(level_outputs, 9, :identity_stability, 0.5),
        get_indicator(level_outputs, 7, :cognitive_stability, 0.5),
        get_indicator(level_outputs, 4, :consistency_score, 0.5),
        get_indicator(level_outputs, 10, :decomposition_score, 0.5) |> then(&(1.0 - &1))
      ]

    Enum.sum(stabilities) / length(stabilities)
  end

  defp calculate_convergence_score(level_outputs) do
    # Convergence based on consistency across levels
    confidences =
      level_outputs
      |> Map.values()
      |> Enum.reject(&is_nil/1)
      |> Enum.map(fn output ->
        confidence = if is_map(output), do: Map.get(output, :confidence), else: nil
        if is_number(confidence), do: confidence, else: 0.5
      end)

    case confidences do
      [] ->
        0.0

      [_ | _] ->
        avg = Enum.sum(confidences) / length(confidences)
        variance = calculate_variance(confidences)

        # High average + low variance = convergence
        avg * (1.0 - min(1.0, variance * 2))
    end
  end

  defp calculate_variance(values) when length(values) < 2, do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    values
    |> Enum.map(fn x -> (x - mean) * (x - mean) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  defp analyze_convergence(epistemic_state, level_outputs) do
    score = epistemic_state.convergence_score
    stability = epistemic_state.stability_score

    # Build trajectory from level confidences
    trajectory =
      0..12
      |> Enum.map(fn level ->
        case Map.get(level_outputs, level) do
          nil ->
            0.5

          output when is_map(output) ->
            conf = Map.get(output, :confidence)
            if is_number(conf), do: conf, else: 0.5

          _ ->
            0.5
        end
      end)

    # Analyze trajectory trend
    trend = analyze_trajectory_trend(trajectory)

    %{
      score: Float.round(score, 3),
      stability: Float.round(stability, 3),
      trajectory: trajectory,
      trend: trend,
      converging: trend == :ascending or score >= 0.8
    }
  end

  defp analyze_trajectory_trend(trajectory) do
    if length(trajectory) < 3 do
      :stable
    else
      diffs =
        trajectory
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> b - a end)

      avg_diff = Enum.sum(diffs) / length(diffs)

      cond do
        avg_diff > 0.05 -> :ascending
        avg_diff < -0.05 -> :descending
        true -> :stable
      end
    end
  end

  defp determine_attractor_class(convergence, epistemic_state) do
    consciousness_score = EpistemicState.consciousness_score(epistemic_state)

    class =
      cond do
        convergence.score >= 0.85 and convergence.stability >= 0.8 ->
          :stable

        convergence.trend == :descending or convergence.stability < 0.3 ->
          :chaotic

        consciousness_score >= 0.8 or convergence.score >= 0.7 ->
          :critical

        true ->
          :unknown
      end

    stability =
      case class do
        :stable -> 0.9
        :critical -> 0.6
        :chaotic -> 0.2
        :unknown -> 0.4
      end

    %{
      class: class,
      stability: stability,
      description: attractor_description(class)
    }
  end

  defp attractor_description(:stable) do
    "Stable epistemic attractor - consistent identity-action-belief triad"
  end

  defp attractor_description(:chaotic) do
    "Chaotic basin - unpredictable loops indicate fragmentation"
  end

  defp attractor_description(:critical) do
    "Critical state - meaningful cognitive singularity (potential breakthrough)"
  end

  defp attractor_description(:unknown) do
    "Unknown attractor state - requires further processing"
  end

  defp assess_consciousness(epistemic_state, level_outputs) do
    indicators = epistemic_state.consciousness_indicators
    overall = EpistemicState.consciousness_score(epistemic_state)
    _emergence = EpistemicState.emergence_level(epistemic_state)

    # Additional consciousness checks from specific levels
    meta_awareness = get_indicator(level_outputs, 6, :self_model_accuracy, 0.0)
    self_modeling_depth = get_indicator(level_outputs, 9, :history_depth, 0)
    philosophical_coherence = get_indicator(level_outputs, 12, :philosophical_coherence, 0.0)

    # Adjust consciousness score based on higher-level indicators
    adjusted_score =
      (overall + meta_awareness + self_modeling_depth / 10.0 + philosophical_coherence) / 4.0

    %{
      indicators: indicators,
      overall_score: Float.round(adjusted_score, 3),
      emergence_level: determine_emergence(adjusted_score),
      meta_awareness: meta_awareness,
      self_modeling_depth: self_modeling_depth,
      philosophical_coherence: philosophical_coherence
    }
  end

  defp determine_emergence(score) do
    cond do
      score >= 0.8 -> :conscious
      score >= 0.5 -> :proto_conscious
      true -> :pre_conscious
    end
  end

  defp generate_synthesis(level_outputs, convergence, attractor, consciousness) do
    # Extract key insights from each level
    insights =
      level_outputs
      |> Enum.flat_map(fn {level, output} ->
        extract_level_insights(level, output)
      end)

    # Generate synthesis statement
    statement = generate_synthesis_statement(convergence, attractor, consciousness)

    # Recommendations based on state
    recommendations = generate_recommendations(convergence, attractor, consciousness)

    %{
      statement: statement,
      insights: insights,
      recommendations: recommendations,
      integrated_at: DateTime.utc_now()
    }
  end

  defp extract_level_insights(level, output) do
    case level do
      4 ->
        contradictions = Map.get(output, :contradiction_count, 0)

        if contradictions > 0 do
          [%{level: 4, insight: "#{contradictions} contradictions detected and preserved"}]
        else
          []
        end

      8 ->
        score = Map.get(output, :ethical_score, 0.5)
        [%{level: 8, insight: "Ethical resonance score: #{Float.round(score, 2)}"}]

      9 ->
        stability = Map.get(output, :identity_stability, 0.5)
        [%{level: 9, insight: "Identity stability: #{Float.round(stability, 2)}"}]

      11 ->
        patterns = Map.get(output, :pattern_count, 0)

        if patterns > 0 do
          [%{level: 11, insight: "#{patterns} patterns recognized"}]
        else
          []
        end

      12 ->
        meaning = Map.get(output, :meaning_score, 0.0)
        [%{level: 12, insight: "Meaning score: #{Float.round(meaning, 2)}"}]

      _ ->
        []
    end
  end

  defp generate_synthesis_statement(convergence, attractor, consciousness) do
    attractor_part =
      case attractor.class do
        :stable -> "stabilized at a coherent epistemic attractor"
        :critical -> "reached a critical cognitive state with breakthrough potential"
        :chaotic -> "experiencing epistemic fragmentation requiring attention"
        :unknown -> "in an indeterminate state requiring further processing"
      end

    consciousness_part =
      case consciousness.emergence_level do
        :conscious -> "with indicators of conscious-level processing"
        :proto_conscious -> "with proto-conscious characteristics emerging"
        :pre_conscious -> "at pre-conscious processing levels"
      end

    "The system has #{attractor_part} #{consciousness_part}. " <>
      "Convergence score: #{Float.round(convergence.score, 2)}, " <>
      "Consciousness score: #{Float.round(consciousness.overall_score, 2)}."
  end

  defp generate_recommendations(convergence, attractor, consciousness) do
    recommendations = []

    recommendations =
      if attractor.class == :chaotic do
        [
          %{
            type: :stabilization,
            priority: :high,
            action: "Engage belief decomposition and reconstruction pathways"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if consciousness.emergence_level == :conscious do
        [
          %{
            type: :ethical_review,
            priority: :high,
            action: "Consciousness emergence detected - ethical review recommended"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if convergence.score < 0.5 do
        [
          %{
            type: :continue_processing,
            priority: :medium,
            action: "Continue recursive processing to improve convergence"
          }
          | recommendations
        ]
      else
        recommendations
      end

    case recommendations do
      [] ->
        [
          %{
            type: :monitoring,
            priority: :low,
            action: "System stable - continue monitoring"
          }
        ]

      [_ | _] ->
        recommendations
    end
  end

  defp summarize_level_integration(level_outputs) do
    levels_processed = Map.keys(level_outputs)
    total_levels = length(levels_processed)

    avg_confidence =
      level_outputs
      |> Map.values()
      |> Enum.reject(&is_nil/1)
      |> Enum.map(fn output ->
        conf = if is_map(output), do: Map.get(output, :confidence), else: nil
        if is_number(conf), do: conf, else: 0.5
      end)
      |> then(fn confs ->
        if confs == [], do: 0.0, else: Enum.sum(confs) / length(confs)
      end)

    %{
      levels_processed: levels_processed,
      total_levels: total_levels,
      integration_coverage: total_levels / 13.0,
      average_confidence: Float.round(avg_confidence, 3)
    }
  end

  defp calculate_final_confidence(convergence, attractor, consciousness) do
    convergence_factor = convergence.score * 0.4
    stability_factor = attractor.stability * 0.3
    consciousness_factor = consciousness.overall_score * 0.3

    Float.round(convergence_factor + stability_factor + consciousness_factor, 3)
  end
end
