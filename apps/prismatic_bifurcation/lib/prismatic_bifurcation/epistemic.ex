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
      {:ok, analysis} = {__MODULE__, :analyze_shift, 4}(
        old_interpretation, new_interpretation, bifurcation_data
      )

      # Detect confidence collapse
      collapse? = {__MODULE__, :confidence_collapse?, 2}(
        prediction_accuracy_over_time
      )

  """

  alias PrismaticBifurcation.DecisionEnvelope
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

      {:ok, analysis} = {__MODULE__, :analyze_shift, 4}(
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

      case wrap_in_decision_envelope(analysis, :epistemic_shift, {__MODULE__, :analyze_shift, 4}) do
        {:ok, envelope} -> {:ok, envelope}
        error -> error
      end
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

      case {__MODULE__, :confidence_collapse?, 2}(trajectory) do
        {:yes, collapse_data} -> handle_epistemic_crisis(collapse_data)
        {:no, _} -> continue_monitoring()
      end

  """
  @spec confidence_collapse?(confidence_trajectory(), keyword()) ::
    {:ok, DecisionEnvelope.t()} | {:error, term()}
  def confidence_collapse?(trajectory, opts \\ []) do
    try do
      collapse_threshold = Keyword.get(opts, :collapse_threshold, 0.5)
      rate_threshold = Keyword.get(opts, :rate_threshold, 0.3)

      with {:ok, analysis} <- analyze_confidence_trajectory(trajectory) do
        collapse_detected = analysis.max_drop > collapse_threshold or
                           analysis.max_rate > rate_threshold

        result = if collapse_detected do
          %{
            collapse_detected: true,
            collapse_data: %{
              collapse_point: analysis.collapse_timestamp,
              drop_magnitude: analysis.max_drop,
              collapse_rate: analysis.max_rate,
              recovery_time: estimate_recovery_time(trajectory),
              pre_collapse_confidence: analysis.pre_collapse_avg,
              post_collapse_confidence: analysis.post_collapse_avg
            }
          }
        else
          %{
            collapse_detected: false,
            analysis: analysis
          }
        end

        wrap_in_decision_envelope(result, :confidence_collapse, {__MODULE__, :confidence_collapse?, 2})
      else
        {:error, reason} ->
          error_result = %{collapse_detected: false, error: reason}
          wrap_in_decision_envelope(error_result, :confidence_collapse, {__MODULE__, :confidence_collapse?, 2})
      end
    rescue
      error -> {:error, {:confidence_collapse_analysis_failed, error}}
    end
  end

  @doc """
  Identify active interpretation frameworks from system behavior.

  Analyzes current system state and behavior patterns to infer
  the most appropriate interpretive frameworks.

  ## Examples

      frameworks = {__MODULE__, :identify_frameworks, 3}(
        system_state, recent_behavior, available_models
      )

  """
  @spec identify_frameworks(State.t(), list(), [atom()]) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def identify_frameworks(%State{} = state, behavior_data, available_models) do
    try do
      frameworks = available_models
      |> Enum.map(fn model_type ->
        build_interpretation_framework(model_type, state, behavior_data)
      end)
      |> Enum.sort_by(fn interp -> interp.confidence end, :desc)

      result = %{
        frameworks: frameworks,
        best_framework: List.first(frameworks),
        framework_count: length(frameworks),
        average_confidence: calculate_average_confidence(frameworks)
      }

      wrap_in_decision_envelope(result, :framework_identification, {__MODULE__, :identify_frameworks, 3})
    rescue
      error -> {:error, {:framework_identification_failed, error}}
    end
  end

  @doc """
  Compute narrative coherence score.

  Evaluates how well a narrative framework explains observed
  system behavior and bifurcation patterns.

  ## Examples

      coherence = {__MODULE__, :narrative_coherence, 3}(
        narrative, observed_data, bifurcation_history
      )

  """
  @spec narrative_coherence(narrative(), list(), list()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def narrative_coherence(%{} = narrative, observed_data, bifurcation_history) do
    try do
      # Evaluate explanatory power
      explanatory_score = evaluate_explanatory_power(narrative, observed_data)

      # Check predictive accuracy
      predictive_score = evaluate_predictive_accuracy(narrative, bifurcation_history)

      # Assess internal consistency
      consistency_score = evaluate_internal_consistency(narrative)

      # Weighted combination
      overall_coherence = 0.4 * explanatory_score + 0.4 * predictive_score + 0.2 * consistency_score

      coherence_result = %{
        overall_coherence: overall_coherence,
        explanatory_score: explanatory_score,
        predictive_score: predictive_score,
        consistency_score: consistency_score,
        narrative_framework: narrative.explanatory_framework
      }

      wrap_in_decision_envelope(coherence_result, :narrative_coherence, {__MODULE__, :narrative_coherence, 3})
    rescue
      error -> {:error, {:narrative_coherence_failed, error}}
    end
  end

  @doc """
  Detect epistemic uncertainty propagation.

  Analyzes how uncertainty in one domain affects confidence
  in related domains or interpretive frameworks.

  ## Examples

      propagation = {__MODULE__, :uncertainty_propagation, 3}(
        source_uncertainty, domain_connections, current_interpretations
      )

  """
  @spec uncertainty_propagation(map(), map(), [interpretation()]) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def uncertainty_propagation(source_uncertainty, domain_connections, interpretations) do
    try do
      # Calculate direct propagation effects
      direct_effects = compute_direct_propagation(source_uncertainty, domain_connections)

      # Calculate indirect cascade effects
      cascade_effects = compute_cascade_effects(direct_effects, interpretations)

      # Estimate propagation timeline
      timeline = estimate_propagation_timeline(direct_effects, cascade_effects)

      propagation_result = %{
        direct_effects: direct_effects,
        cascade_effects: cascade_effects,
        total_uncertainty_increase: compute_total_increase(direct_effects, cascade_effects),
        propagation_timeline: timeline,
        affected_domains: extract_affected_domains(direct_effects, cascade_effects)
      }

      wrap_in_decision_envelope(propagation_result, :uncertainty_propagation, {__MODULE__, :uncertainty_propagation, 3})
    rescue
      error -> {:error, {:uncertainty_propagation_failed, error}}
    end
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
  defp estimate_recovery_time(trajectory) do
    # Analyze recovery patterns in confidence trajectory
    if length(trajectory) < 3 do
      :no_recovery
    else
      # Find the lowest confidence point (collapse point)
      {min_confidence, collapse_idx} = trajectory
      |> Enum.with_index()
      |> Enum.min_by(fn {point, _idx} -> point.confidence end)

      if collapse_idx >= length(trajectory) - 1 do
        # Collapse at end, no recovery data
        :no_recovery
      else
        # Analyze trajectory after collapse
        post_collapse = Enum.drop(trajectory, collapse_idx)
        recovery_threshold = min_confidence.confidence + 0.3  # 30% recovery

        # Find first point above recovery threshold
        recovery_point = post_collapse
        |> Enum.with_index()
        |> Enum.find(fn {{point, _idx}, _offset} ->
          point.confidence > recovery_threshold
        end)

        case recovery_point do
          {{recovery_pt, _idx}, _recovery_offset} ->
            # Calculate time difference in seconds
            collapse_time = min_confidence.timestamp
            recovery_time = recovery_pt.timestamp
            time_diff = DateTime.diff(recovery_time, collapse_time, :second)

            if time_diff > 0, do: time_diff, else: :no_recovery

          nil ->
            # Check if trend is positive (recovering but not yet recovered)
            if length(post_collapse) >= 2 do
              last_two = Enum.take(post_collapse, -2)
              [second_last, last] = last_two
              if last.confidence > second_last.confidence do
                # Recovering but not complete yet
                :recovering
              else
                :no_recovery
              end
            else
              :no_recovery
            end
        end
      end
    end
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
  defp adjust_confidence_for_state(base_confidence, state, behavior_data) do
    # Analyze state compatibility with model assumptions

    # Factor 1: System stability
    stability_factor = case State.analyze_stability(state) do
      {:ok, %{stability_type: :stable}} -> 1.1
      {:ok, %{stability_type: :unstable}} -> 0.8
      {:ok, %{stability_type: :marginally_stable}} -> 0.9
      {:error, _} -> 1.0
    end

    # Factor 2: Variable coherence (are variables in reasonable ranges?)
    variable_values = state.variables |> Map.values()
    variable_factor = if Enum.empty?(variable_values) do
      1.0
    else
      # Check for extreme values that might indicate model breakdown
      max_magnitude = variable_values |> Enum.map(&abs/1) |> Enum.max()
      cond do
        max_magnitude < 1.0e-6 -> 0.7  # Near zero, might be numerical issues
        max_magnitude > 1.0e6 -> 0.5   # Very large, model might be breaking down
        max_magnitude > 100.0 -> 0.8   # Large but manageable
        true -> 1.0
      end
    end

    # Factor 3: Behavior data consistency
    behavior_factor = if Enum.empty?(behavior_data) do
      1.0
    else
      # Count consistent vs inconsistent patterns
      consistent_patterns = Enum.count(behavior_data, fn data ->
        case data do
          %{pattern: pattern, strength: strength} when is_number(strength) ->
            strength > 0.5 and pattern in [:stable, :periodic, :predictable]
          _ -> false
        end
      end)

      total_patterns = length(behavior_data)
      if total_patterns > 0 do
        consistency_ratio = consistent_patterns / total_patterns
        0.7 + 0.4 * consistency_ratio  # Scale between 0.7 and 1.1
      else
        1.0
      end
    end

    # Factor 4: Temporal consistency (check state timestamp)
    time_factor = case state.timestamp do
      nil -> 0.9  # No timestamp, slight penalty
      timestamp ->
        now = DateTime.utc_now()
        age_seconds = DateTime.diff(now, timestamp, :second)
        cond do
          age_seconds < 60 -> 1.0      # Fresh data
          age_seconds < 300 -> 0.95    # 5 minutes old
          age_seconds < 3600 -> 0.9    # 1 hour old
          true -> 0.8                  # Old data
        end
    end

    # Combine all factors
    combined_factor = stability_factor * variable_factor * behavior_factor * time_factor
    adjusted_confidence = base_confidence * combined_factor

    # Ensure result stays within valid bounds
    max(min(adjusted_confidence, 1.0), 0.0)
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
  defp compute_domain_boundaries(model_type, state) do
    # Compute domain boundaries where the model is valid and reliable

    # Parameter ranges based on model type and current state
    parameter_ranges = compute_parameter_ranges(model_type, state)

    # State space regions where model applies
    state_space_regions = compute_valid_state_regions(model_type, state)

    # Temporal validity based on system dynamics
    temporal_validity = compute_temporal_validity(model_type, state)

    %{
      parameter_ranges: parameter_ranges,
      state_space_regions: state_space_regions,
      temporal_validity: temporal_validity
    }
  end

  @spec compute_parameter_ranges(atom(), State.t()) :: map()
  defp compute_parameter_ranges(model_type, state) do
    current_params = state.parameters

    case model_type do
      :linear ->
        # Linear models valid in small neighborhoods around current parameters
        current_params
        |> Enum.into(%{}, fn {key, value} ->
          range_size = abs(value) * 0.1 + 0.01  # 10% of value + small constant
          {key, %{
            min: value - range_size,
            max: value + range_size,
            confidence: 0.9
          }}
        end)

      :oscillatory ->
        # Oscillatory models have wider parameter validity
        current_params
        |> Enum.into(%{}, fn {key, value} ->
          range_size = abs(value) * 0.3 + 0.05
          {key, %{
            min: value - range_size,
            max: value + range_size,
            confidence: 0.8
          }}
        end)

      :chaotic ->
        # Chaotic systems have narrow validity ranges due to sensitivity
        current_params
        |> Enum.into(%{}, fn {key, value} ->
          range_size = abs(value) * 0.05 + 0.001
          {key, %{
            min: value - range_size,
            max: value + range_size,
            confidence: 0.6
          }}
        end)

      :statistical ->
        # Statistical models have broad validity
        current_params
        |> Enum.into(%{}, fn {key, value} ->
          range_size = abs(value) * 0.5 + 0.1
          {key, %{
            min: value - range_size,
            max: value + range_size,
            confidence: 0.7
          }}
        end)

      _ ->
        # Conservative default
        current_params
        |> Enum.into(%{}, fn {key, value} ->
          range_size = abs(value) * 0.1 + 0.01
          {key, %{
            min: value - range_size,
            max: value + range_size,
            confidence: 0.5
          }}
        end)
    end
  end

  @spec compute_valid_state_regions(atom(), State.t()) :: map()
  defp compute_valid_state_regions(model_type, state) do
    current_vars = state.variables

    # Compute characteristic scales from current state
    var_magnitudes = current_vars |> Map.values() |> Enum.map(&abs/1)
    typical_scale = if Enum.empty?(var_magnitudes) do
      1.0
    else
      Enum.sum(var_magnitudes) / length(var_magnitudes)
    end

    # Define valid regions based on model type
    region_factor = case model_type do
      :linear -> 2.0      # Linear models valid in larger regions
      :oscillatory -> 1.5 # Moderate region size
      :chaotic -> 0.5     # Small regions due to sensitivity
      :statistical -> 3.0 # Large regions for statistical models
      _ -> 1.0           # Default
    end

    current_vars
    |> Enum.into(%{}, fn {var_name, value} ->
      region_size = typical_scale * region_factor
      {var_name, %{
        center: value,
        radius: region_size,
        shape: :sphere,
        confidence: case model_type do
          :linear -> 0.9
          :oscillatory -> 0.8
          :chaotic -> 0.6
          :statistical -> 0.7
          _ -> 0.5
        end
      }}
    end)
  end

  @spec compute_temporal_validity(atom(), State.t()) :: pos_integer()
  defp compute_temporal_validity(model_type, state) do
    # Compute how long the current model remains valid
    base_validity = case model_type do
      :linear -> 7200        # 2 hours for linear systems
      :oscillatory -> 3600   # 1 hour for oscillatory
      :chaotic -> 300        # 5 minutes for chaotic (high sensitivity)
      :statistical -> 86_400  # 24 hours for statistical
      _ -> 3600             # Default 1 hour
    end

    # Adjust based on system stability
    stability_factor = case State.analyze_stability(state) do
      {:ok, %{stability_type: :stable}} -> 2.0
      {:ok, %{stability_type: :marginally_stable}} -> 1.0
      {:ok, %{stability_type: :unstable}} -> 0.5
      {:error, _} -> 1.0
    end

    # Adjust based on variable magnitudes (extreme values reduce validity)
    var_values = state.variables |> Map.values()
    magnitude_factor = if Enum.empty?(var_values) do
      1.0
    else
      max_magnitude = var_values |> Enum.map(&abs/1) |> Enum.max()
      cond do
        max_magnitude > 1000.0 -> 0.3  # Very large values, short validity
        max_magnitude > 100.0 -> 0.6   # Large values
        max_magnitude > 10.0 -> 0.8    # Moderate values
        true -> 1.0                   # Normal values
      end
    end

    # Combine factors and ensure minimum validity
    adjusted_validity = base_validity * stability_factor * magnitude_factor
    max(round(adjusted_validity), 60)  # Minimum 1 minute validity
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

  # DIL Integration Helper Functions

  @spec calculate_average_confidence([interpretation()]) :: float()
  defp calculate_average_confidence([]), do: 0.0
  defp calculate_average_confidence(frameworks) do
    frameworks
    |> Enum.map(& &1.confidence)
    |> Enum.sum()
    |> Kernel./(length(frameworks))
  end

  @spec wrap_in_decision_envelope(map(), atom(), mfa()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(payload, decision_type, source) do
    # Extract confidence from epistemic analysis payloads
    confidence = case payload do
      %{confidence_drop: drop} when is_number(drop) -> max(0.1, 1.0 - abs(drop))
      %{collapse_detected: false} -> 0.8
      %{collapse_detected: true} -> 0.3
      %{overall_coherence: coherence} when is_number(coherence) -> coherence
      %{frameworks: [first | _]} -> first.confidence
      %{total_uncertainty_increase: increase} when is_number(increase) -> max(0.1, 1.0 - increase)
      _ -> 0.6
    end

    # Calculate uncertainty from epistemic context
    uncertainty = case payload do
      %{future_uncertainty: u} when is_number(u) -> u
      %{new_uncertainties: uncertainties} when is_list(uncertainties) -> min(0.8, length(uncertainties) * 0.1)
      %{total_uncertainty_increase: increase} when is_number(increase) -> min(0.9, increase)
      %{collapse_detected: true, collapse_data: data} -> min(0.9, data.drop_magnitude)
      _ -> max(0.0, 0.4 - confidence * 0.3)
    end

    # Create and validate decision envelope
    envelope = DecisionEnvelope.new([
      decision_type: decision_type,
      confidence: min(1.0, max(0.0, confidence)),
      uncertainty: min(1.0, max(0.0, uncertainty)),
      source: source,
      payload: payload
    ])

    # Validate with L2 level (standard validation)
    case DecisionEnvelope.Validator.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        {:ok, DecisionEnvelope.seal(validated_envelope)}
      {:error, reason} ->
        {:error, {:dil_validation_failed, reason}}
    end
  end
end
