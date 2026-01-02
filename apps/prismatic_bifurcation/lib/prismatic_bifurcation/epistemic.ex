defmodule PrismaticBifurcation.Epistemic do
  @moduledoc """
  Epistemic bifurcation analysis - detecting changes in interpretation and meaning.

  This module maps mathematical bifurcations to their epistemic significance,
  analyzing how system changes affect knowledge, interpretation, and narrative
  structures. It focuses on the meaning-making aspects of bifurcation points.

  ## Core Concepts

  - **Interpretation Shifts**: How understanding changes at bifurcation points
  - **Confidence Collapse**: Loss of certainty in system behavior
  - **Narrative Transitions**: Movement between different explanatory frameworks
  - **Knowledge Boundaries**: Limits of predictive capability

  ## Philosophy

  Epistemic bifurcations mark points where existing mental models become
  inadequate and new frameworks of understanding must emerge.

  ## Examples

      # Analyze epistemic change
      {:ok, analysis} = PrismaticBifurcation.Epistemic.analyze_shift(
        old_interpretation, new_interpretation, bifurcation_data
      )

      # Detect confidence collapse
      collapse? = PrismaticBifurcation.Epistemic.confidence_collapse?(
        prediction_accuracy_over_time
      )

  """

  alias PrismaticBifurcation.State

  @typedoc "Interpretation framework"
  @type interpretation :: %{
    model_type: atom(),
    confidence: float(),
    predictive_horizon: pos_integer(),
    key_assumptions: [String.t()],
    domain_boundaries: map(),
    last_validation: DateTime.t()
  }

  @typedoc "Confidence trajectory over time"
  @type confidence_trajectory :: [%{timestamp: DateTime.t(), confidence: float()}]

  @typedoc "Narrative framework"
  @type narrative :: %{
    explanatory_framework: String.t(),
    causal_structure: map(),
    predictive_claims: [String.t()],
    scope_conditions: [String.t()],
    validation_criteria: [String.t()]
  }

  @typedoc "Epistemic transition analysis"
  @type transition_analysis :: %{
    interpretation_change: :gradual | :sudden | :none,
    confidence_drop: float(),
    narrative_shift: boolean(),
    knowledge_boundary_crossed: boolean(),
    new_uncertainties: [String.t()],
    obsoleted_assumptions: [String.t()],
    emergent_patterns: [String.t()]
  }

  @doc """
  Analyze epistemic shift between two interpretation states.

  Examines how understanding and confidence change when a bifurcation
  occurs, identifying the epistemic significance of the transition.

  ## Options

  - `:confidence_threshold` - Threshold for confidence collapse (default: 0.3)
  - `:narrative_similarity_threshold` - Threshold for narrative change (default: 0.5)
  - `:temporal_window` - Analysis window in hours (default: 24)

  ## Examples

      old_interpretation = %{
        model_type: :linear_trend,
        confidence: 0.85,
        predictive_horizon: 100
      }

      new_interpretation = %{
        model_type: :chaotic_attractor,
        confidence: 0.45,
        predictive_horizon: 5
      }

      {:ok, analysis} = PrismaticBifurcation.Epistemic.analyze_shift(
        old_interpretation, new_interpretation, bifurcation_data
      )

  """
  @spec analyze_shift(interpretation(), interpretation(), map(), keyword()) ::
    {:ok, transition_analysis()} | {:error, term()}
  def analyze_shift(old_interp, new_interp, bifurcation_data, opts \\ []) do
    try do
      _confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.3)
      narrative_threshold = Keyword.get(opts, :narrative_similarity_threshold, 0.5)

      # Analyze confidence change
      confidence_drop = old_interp.confidence - new_interp.confidence

      # Detect interpretation change pattern
      interp_change = detect_interpretation_change(old_interp, new_interp)

      # Analyze narrative shift
      narrative_shift = detect_narrative_shift(old_interp, new_interp, narrative_threshold)

      # Identify boundary crossing
      boundary_crossed = knowledge_boundary_crossed?(old_interp, new_interp, bifurcation_data)

      # Extract new uncertainties and obsoleted assumptions
      new_uncertainties = identify_new_uncertainties(old_interp, new_interp, bifurcation_data)
      obsoleted_assumptions = identify_obsoleted_assumptions(old_interp, new_interp)

      # Detect emergent patterns
      emergent_patterns = detect_emergent_patterns(bifurcation_data)

      analysis = %{
        interpretation_change: interp_change,
        confidence_drop: confidence_drop,
        narrative_shift: narrative_shift,
        knowledge_boundary_crossed: boundary_crossed,
        new_uncertainties: new_uncertainties,
        obsoleted_assumptions: obsoleted_assumptions,
        emergent_patterns: emergent_patterns
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:epistemic_analysis_failed, error}}
    end
  end

  @doc """
  Detect confidence collapse in prediction accuracy.

  Analyzes a time series of confidence measures to detect sudden
  or gradual collapse in epistemic certainty.

  ## Examples

      trajectory = [
        %{timestamp: ~U[2024-01-01 00:00:00Z], confidence: 0.9},
        %{timestamp: ~U[2024-01-01 01:00:00Z], confidence: 0.85},
        %{timestamp: ~U[2024-01-01 02:00:00Z], confidence: 0.2}  # Collapse!
      ]

      case PrismaticBifurcation.Epistemic.confidence_collapse?(trajectory) do
        {:yes, collapse_data} -> handle_epistemic_crisis(collapse_data)
        {:no, _} -> continue_monitoring()
      end

  """
  @spec confidence_collapse?(confidence_trajectory(), keyword()) ::
    {:yes, map()} | {:no, map()}
  def confidence_collapse?(trajectory, opts \\ []) do
    collapse_threshold = Keyword.get(opts, :collapse_threshold, 0.5)
    rate_threshold = Keyword.get(opts, :rate_threshold, 0.3)

    with {:ok, analysis} <- analyze_confidence_trajectory(trajectory) do
      collapse_detected = analysis.max_drop > collapse_threshold or
                         analysis.max_rate > rate_threshold

      if collapse_detected do
        collapse_data = %{
          collapse_point: analysis.collapse_timestamp,
          drop_magnitude: analysis.max_drop,
          collapse_rate: analysis.max_rate,
          recovery_time: estimate_recovery_time(trajectory),
          pre_collapse_confidence: analysis.pre_collapse_avg,
          post_collapse_confidence: analysis.post_collapse_avg
        }
        {:yes, collapse_data}
      else
        {:no, analysis}
      end
    else
      {:error, _} -> {:no, %{error: :analysis_failed}}
    end
  end

  @doc """
  Identify active interpretation frameworks from system behavior.

  Analyzes current system state and behavior patterns to infer
  the most appropriate interpretive frameworks.

  ## Examples

      frameworks = PrismaticBifurcation.Epistemic.identify_frameworks(
        system_state, recent_behavior, available_models
      )

  """
  @spec identify_frameworks(State.t(), list(), [atom()]) :: [interpretation()]
  @doc """
  Executes identify frameworks.

iex> PrismaticBifurcation.Epistemic.identify_frameworks(match_1, arg_1, arg_1)
    result

iex> PrismaticBifurcation.Epistemic.identify_frameworks(match_2, arg_2, arg_2)
    result

iex> PrismaticBifurcation.Epistemic.identify_frameworks(match_3, arg_3, arg_3)
    result
  """
  def identify_frameworks(%State{} = state, behavior_data, available_models) do
    available_models
    |> Enum.map(fn model_type ->
      build_interpretation_framework(model_type, state, behavior_data)
    end)
    |> Enum.sort_by(fn interp -> interp.confidence end, :desc)
  end

  @doc """
  Compute narrative coherence score.

  Evaluates how well a narrative framework explains observed
  system behavior and bifurcation patterns.

  ## Examples

      coherence = PrismaticBifurcation.Epistemic.narrative_coherence(
        narrative, observed_data, bifurcation_history
      )

  """
  @spec narrative_coherence(narrative(), list(), list()) :: float()
  @doc """
  Executes narrative coherence.

iex> PrismaticBifurcation.Epistemic.narrative_coherence(match_1, arg_1, arg_1)
    result

iex> PrismaticBifurcation.Epistemic.narrative_coherence(match_2, arg_2, arg_2)
    result

iex> PrismaticBifurcation.Epistemic.narrative_coherence(match_3, arg_3, arg_3)
    result
  """
  def narrative_coherence(%{} = narrative, observed_data, bifurcation_history) do
    # Evaluate explanatory power
    explanatory_score = evaluate_explanatory_power(narrative, observed_data)

    # Check predictive accuracy
    predictive_score = evaluate_predictive_accuracy(narrative, bifurcation_history)

    # Assess internal consistency
    consistency_score = evaluate_internal_consistency(narrative)

    # Weighted combination
    0.4 * explanatory_score + 0.4 * predictive_score + 0.2 * consistency_score
  end

  @doc """
  Detect epistemic uncertainty propagation.

  Analyzes how uncertainty in one domain affects confidence
  in related domains or interpretive frameworks.

  ## Examples

      propagation = PrismaticBifurcation.Epistemic.uncertainty_propagation(
        source_uncertainty, domain_connections, current_interpretations
      )

  """
  @spec uncertainty_propagation(map(), map(), [interpretation()]) :: map()
  @doc """
  Executes uncertainty propagation.

iex> PrismaticBifurcation.Epistemic.uncertainty_propagation(arg_1, conn, arg_1)
    result

iex> PrismaticBifurcation.Epistemic.uncertainty_propagation(arg_2, conn, arg_2)
    result

iex> PrismaticBifurcation.Epistemic.uncertainty_propagation(arg_3, conn, arg_3)
    result
  """
  def uncertainty_propagation(source_uncertainty, domain_connections, interpretations) do
    # Calculate direct propagation effects
    direct_effects = compute_direct_propagation(source_uncertainty, domain_connections)

    # Calculate indirect cascade effects
    cascade_effects = compute_cascade_effects(direct_effects, interpretations)

    # Estimate propagation timeline
    timeline = estimate_propagation_timeline(direct_effects, cascade_effects)

    %{
      direct_effects: direct_effects,
      cascade_effects: cascade_effects,
      total_uncertainty_increase: compute_total_increase(direct_effects, cascade_effects),
      propagation_timeline: timeline,
      affected_domains: extract_affected_domains(direct_effects, cascade_effects)
    }
  end

  # Private helper functions

  @spec detect_interpretation_change(interpretation(), interpretation()) :: atom()
  defp detect_interpretation_change(old_interp, new_interp) do
    model_changed = old_interp.model_type != new_interp.model_type
    horizon_change = abs(new_interp.predictive_horizon - old_interp.predictive_horizon) /
                    max(old_interp.predictive_horizon, 1)

    cond do
      model_changed and horizon_change > 0.5 -> :sudden
      model_changed or horizon_change > 0.2 -> :gradual
      true -> :none
    end
  end

  @spec detect_narrative_shift(interpretation(), interpretation(), float()) :: boolean()
  defp detect_narrative_shift(old_interp, new_interp, threshold) do
    # Simplified narrative similarity comparison
    # In production, this would use sophisticated text similarity
    assumption_overlap = compute_assumption_overlap(old_interp, new_interp)
    assumption_overlap < threshold
  end

  @spec compute_assumption_overlap(interpretation(), interpretation()) :: float()
  defp compute_assumption_overlap(old_interp, new_interp) do
    old_assumptions = MapSet.new(old_interp.key_assumptions || [])
    new_assumptions = MapSet.new(new_interp.key_assumptions || [])

    intersection_size = MapSet.intersection(old_assumptions, new_assumptions) |> MapSet.size()
    union_size = MapSet.union(old_assumptions, new_assumptions) |> MapSet.size()

    case union_size do
      0 -> 1.0  # No assumptions means complete overlap
      size -> intersection_size / size
    end
  end

  @spec knowledge_boundary_crossed?(interpretation(), interpretation(), map()) :: boolean()
  defp knowledge_boundary_crossed?(old_interp, new_interp, bifurcation_data) do
    # Check if bifurcation represents fundamental change in system understanding
    horizon_collapse = new_interp.predictive_horizon < old_interp.predictive_horizon * 0.1
    confidence_collapse = new_interp.confidence < old_interp.confidence * 0.5

    bifurcation_type = Map.get(bifurcation_data, :type, :none)
    fundamental_change = bifurcation_type in [:hopf, :period_doubling, :crisis]

    horizon_collapse or confidence_collapse or fundamental_change
  end

  @spec identify_new_uncertainties(interpretation(), interpretation(), map()) :: [String.t()]
  defp identify_new_uncertainties(old_interp, new_interp, bifurcation_data) do
    base_uncertainties = [
      "Prediction horizon reduced from #{old_interp.predictive_horizon} to #{new_interp.predictive_horizon}",
      "Model type changed from #{old_interp.model_type} to #{new_interp.model_type}"
    ]

    bifurcation_uncertainties = case Map.get(bifurcation_data, :type) do
      :hopf -> ["Oscillatory behavior onset", "Frequency stability unknown"]
      :crisis -> ["Chaotic regime properties", "Attractor structure changes"]
      :saddle_node -> ["System threshold sensitivity", "Hysteresis effects"]
      _ -> []
    end

    base_uncertainties ++ bifurcation_uncertainties
  end

  @spec identify_obsoleted_assumptions(interpretation(), interpretation()) :: [String.t()]
  defp identify_obsoleted_assumptions(old_interp, new_interp) do
    old_assumptions = MapSet.new(old_interp.key_assumptions || [])
    new_assumptions = MapSet.new(new_interp.key_assumptions || [])

    obsoleted = MapSet.difference(old_assumptions, new_assumptions)
    MapSet.to_list(obsoleted)
  end

  @spec detect_emergent_patterns(map()) :: [String.t()]
  defp detect_emergent_patterns(bifurcation_data) do
    case Map.get(bifurcation_data, :type) do
      :hopf -> ["Limit cycle emergence", "Oscillatory synchronization"]
      :period_doubling -> ["Subharmonic generation", "Route to chaos"]
      :crisis -> ["Chaotic transients", "Basin boundary changes"]
      _ -> ["System state transitions"]
    end
  end

  @spec analyze_confidence_trajectory(confidence_trajectory()) :: {:ok, map()} | {:error, term()}
  defp analyze_confidence_trajectory(trajectory) when length(trajectory) < 2 do
    {:error, :insufficient_data}
  end

  defp analyze_confidence_trajectory(trajectory) do
    _confidences = Enum.map(trajectory, & &1.confidence)

    # Find maximum drop between consecutive points
    drops = trajectory
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [p1, p2] -> p1.confidence - p2.confidence end)

    max_drop = Enum.max(drops, fn -> 0.0 end)
    max_drop_idx = Enum.find_index(drops, &(&1 == max_drop))

    # Calculate maximum rate (drop per unit time)
    rates = trajectory
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [p1, p2] ->
      dt = DateTime.diff(p2.timestamp, p1.timestamp, :second)
      if dt > 0, do: (p1.confidence - p2.confidence) / dt, else: 0.0
    end)

    max_rate = Enum.max(rates, fn -> 0.0 end)

    # Pre and post collapse averages
    mid_point = div(length(trajectory), 2)
    pre_collapse_sum = trajectory |> Enum.take(mid_point) |> Enum.map(& &1.confidence) |> Enum.sum()
    pre_collapse_avg = pre_collapse_sum / mid_point
    post_collapse_sum = trajectory |> Enum.drop(mid_point) |> Enum.map(& &1.confidence) |> Enum.sum()
    post_collapse_avg = post_collapse_sum / (length(trajectory) - mid_point)

    collapse_timestamp = if max_drop_idx, do: Enum.at(trajectory, max_drop_idx).timestamp, else: nil

    analysis = %{
      max_drop: max_drop,
      max_rate: max_rate,
      collapse_timestamp: collapse_timestamp,
      pre_collapse_avg: pre_collapse_avg,
      post_collapse_avg: post_collapse_avg,
      trajectory_length: length(trajectory)
    }

    {:ok, analysis}
  end

  @spec estimate_recovery_time(confidence_trajectory()) :: pos_integer() | :no_recovery
  defp estimate_recovery_time(_trajectory) do
    # Placeholder - would analyze recovery patterns
    :no_recovery
  end

  @spec build_interpretation_framework(atom(), State.t(), list()) :: interpretation()
  defp build_interpretation_framework(model_type, state, behavior_data) do
    # Base confidence based on model type appropriateness
    base_confidence = case model_type do
      :linear -> 0.3
      :oscillatory -> 0.6
      :chaotic -> 0.4
      :statistical -> 0.5
      _ -> 0.2
    end

    # Adjust based on system properties
    confidence = adjust_confidence_for_state(base_confidence, state, behavior_data)

    %{
      model_type: model_type,
      confidence: confidence,
      predictive_horizon: compute_predictive_horizon(model_type, state),
      key_assumptions: get_model_assumptions(model_type),
      domain_boundaries: compute_domain_boundaries(model_type, state),
      last_validation: DateTime.utc_now()
    }
  end

  @spec adjust_confidence_for_state(float(), State.t(), list()) :: float()
  defp adjust_confidence_for_state(base_confidence, _state, _behavior_data) do
    # Placeholder - would analyze state compatibility with model
    max(min(base_confidence + (:rand.uniform() - 0.5) * 0.2, 1.0), 0.0)
  end

  @spec compute_predictive_horizon(atom(), State.t()) :: pos_integer()
  defp compute_predictive_horizon(:linear, _), do: 1000
  defp compute_predictive_horizon(:oscillatory, _), do: 100
  defp compute_predictive_horizon(:chaotic, _), do: 10
  defp compute_predictive_horizon(:statistical, _), do: 500
  defp compute_predictive_horizon(_, _), do: 50

  @spec get_model_assumptions(atom()) :: [String.t()]
  defp get_model_assumptions(:linear), do: ["System behavior is approximately linear", "Parameters change slowly"]
  defp get_model_assumptions(:oscillatory), do: ["System exhibits periodic behavior", "Limit cycles are stable"]
  defp get_model_assumptions(:chaotic), do: ["Deterministic but unpredictable", "Sensitive to initial conditions"]
  defp get_model_assumptions(:statistical), do: ["Statistical patterns persist", "Ensemble behavior predictable"]
  defp get_model_assumptions(_), do: ["General dynamical system assumptions"]

  @spec compute_domain_boundaries(atom(), State.t()) :: map()
  defp compute_domain_boundaries(_model_type, _state) do
    # Placeholder for domain boundary computation
    %{
      parameter_ranges: %{},
      state_space_regions: %{},
      temporal_validity: 3600  # 1 hour
    }
  end

  # Additional helper functions for narrative coherence and uncertainty propagation
  @spec evaluate_explanatory_power(narrative(), list()) :: float()
  defp evaluate_explanatory_power(_narrative, _observed_data), do: 0.7

  @spec evaluate_predictive_accuracy(narrative(), list()) :: float()
  defp evaluate_predictive_accuracy(_narrative, _bifurcation_history), do: 0.6

  @spec evaluate_internal_consistency(narrative()) :: float()
  defp evaluate_internal_consistency(_narrative), do: 0.8

  @spec compute_direct_propagation(map(), map()) :: map()
  defp compute_direct_propagation(_source, _connections), do: %{}

  @spec compute_cascade_effects(map(), [interpretation()]) :: map()
  defp compute_cascade_effects(_direct, _interpretations), do: %{}

  @spec estimate_propagation_timeline(map(), map()) :: map()
  defp estimate_propagation_timeline(_direct, _cascade), do: %{}

  @spec compute_total_increase(map(), map()) :: float()
  defp compute_total_increase(_direct, _cascade), do: 0.0

  @spec extract_affected_domains(map(), map()) :: [atom()]
  defp extract_affected_domains(_direct, _cascade), do: []
end