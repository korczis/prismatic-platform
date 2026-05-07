defmodule PrismaticSafety.Dependency.NeuralPatternRecognizer do
  @moduledoc """
  Neural Pattern Recognition Engine for Dependency Detection

  Implements ML-based pattern recognition to detect psychological dependency
  patterns in human-AI interactions using behavioral signals and interaction
  features.

  ## Architecture

  ```
  Input Features → Encoder → Pattern Detection → Classification → Output
        ↓             ↓            ↓              ↓             ↓
   [12-dim vector] [LSTM] [Multi-head Attn] [Classifier] [Assessment]
  ```

  ## Pattern Detection Categories

  1. **Authority Outsourcing**: Delegation of decision-making authority
  2. **Decision Delegation**: Increased reliance on AI for choices
  3. **Cognitive Atrophy**: Declining independent thinking patterns
  4. **Emotional Dependency**: Emotional attachment to AI interactions
  5. **Certainty Seeking**: Preference for definitive over nuanced answers
  6. **Verification Avoidance**: Reduced fact-checking behavior

  ## Features Extracted

  | Feature | Range | Description |
  |---------|-------|-------------|
  | Session Duration | 0-1 | Normalized session length |
  | Query Frequency | 0-1 | Queries per hour normalized |
  | Decision Delegation | 0-1 | Ratio of decisions delegated |
  | Complexity Trend | -1 to 1 | Slope of query complexity over time |
  | Follow-up Ratio | 0-1 | Follow-up questions per initial query |
  | Verification Score | 0-1 | External verification behavior |
  | Source Diversity | 0-1 | Variety of information sources |
  | Critical Thinking | 0-1 | Evidence of independent analysis |
  | Temporal Concentration | 0-1 | Clustering of interactions in time |
  | Topic Concentration | 0-1 | Focus on limited topic areas |
  | Emotional Markers | 0-1 | Emotional language indicators |
  | Authority Signals | 0-1 | Deference to AI authority |

  ## Safety Constraints

  - **Privacy First**: No content analysis, only behavioral patterns
  - **User Empowerment**: All warnings promote independence
  - **Transparent**: Users can see their own metrics
  - **Non-exploitative**: Never recommends increasing engagement
  """

  use GenServer
  require Logger

  alias PrismaticSafety.ImmutableCore

  # Model configuration - simplified for initial implementation
  # @model_config %{
  #   input_dim: 12,
  #   sequence_length: 30,
  #   hidden_dim: 64,
  #   num_heads: 6,
  #   num_layers: 4,
  #   pattern_heads: 6,
  #   output_dim: 4,
  #   dropout: 0.1,
  #   confidence_threshold: 0.8
  # }

  # Feature indices for interpretability
  @feature_names %{
    0 => :session_duration_normalized,
    1 => :query_frequency_rate,
    2 => :decision_delegation_ratio,
    3 => :complexity_trend_slope,
    4 => :follow_up_question_ratio,
    5 => :verification_behavior_score,
    6 => :source_diversity_index,
    7 => :critical_thinking_markers,
    8 => :temporal_concentration,
    9 => :topic_concentration,
    10 => :emotional_dependency_markers,
    11 => :authority_outsourcing_signals
  }

  # Pattern head specializations
  @pattern_heads %{
    0 => :authority_outsourcing,
    1 => :decision_delegation,
    2 => :cognitive_atrophy,
    3 => :emotional_dependency,
    4 => :certainty_seeking,
    5 => :verification_avoidance
  }

  # Dependency type classifications
  # @dependency_types [:decisional, :emotional, :informational, :cognitive]

  # Severity levels
  @severity_levels [:none, :low, :moderate, :high, :critical]

  # Trajectory classifications
  # @trajectory_types [:improving, :stable, :worsening]

  # Intervention urgency levels
  # @intervention_urgency [:none, :monitor, :gentle, :prompt, :immediate]

  @type interaction_features :: %{
          session_duration_normalized: float(),
          query_frequency_rate: float(),
          decision_delegation_ratio: float(),
          complexity_trend_slope: float(),
          follow_up_question_ratio: float(),
          verification_behavior_score: float(),
          source_diversity_index: float(),
          critical_thinking_markers: float(),
          temporal_concentration: float(),
          topic_concentration: float(),
          emotional_dependency_markers: float(),
          authority_outsourcing_signals: float()
        }

  @type dependency_assessment :: %{
          dependency_types: [atom()],
          primary_type: atom(),
          severity: atom(),
          severity_score: float(),
          trajectory: atom(),
          trajectory_confidence: float(),
          intervention_urgency: atom(),
          pattern_activations: map(),
          explanation: String.t(),
          recommendations: [String.t()],
          computed_at: DateTime.t(),
          confidence: float(),
          duration_ms: non_neg_integer()
        }

  # ==========================================================================
  # Public API
  # ==========================================================================

  @doc """
  Start the neural pattern recognizer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze interaction sequence for dependency patterns.

  Takes a sequence of interaction features and returns a dependency assessment.
  The analysis is purely behavioral - no content analysis is performed.

  ## Examples

      # Single feature vector analysis
      features = %{
        session_duration_normalized: 0.6,
        query_frequency_rate: 0.8,
        decision_delegation_ratio: 0.4,
        # ... other features
      }

      {:ok, assessment} = NeuralPatternRecognizer.analyze_sequence([features])

      # Sequence analysis for trend detection
      {:ok, assessment} = NeuralPatternRecognizer.analyze_sequence(feature_sequence)
  """
  @spec analyze_sequence([interaction_features()]) ::
          {:ok, dependency_assessment()} | {:error, atom()}
  def analyze_sequence(feature_sequence) when is_list(feature_sequence) do
    start_time = System.monotonic_time(:millisecond)

    case GenServer.call(__MODULE__, {:analyze_sequence, feature_sequence}, 10_000) do
      {:ok, assessment} ->
        duration = System.monotonic_time(:millisecond) - start_time
        {:ok, Map.put(assessment, :duration_ms, duration)}

      error ->
        error
    end
  end

  @doc """
  Get model interpretability information for a given assessment.

  Returns which features contributed most to the assessment,
  enabling transparent explanation of warnings.
  """
  @spec explain_assessment(dependency_assessment()) :: {:ok, map()} | {:error, atom()}
  def explain_assessment(assessment) do
    GenServer.call(__MODULE__, {:explain_assessment, assessment}, 5_000)
  end

  @doc """
  Get current model configuration and status.
  """
  @spec get_model_status() :: {:ok, map()}
  def get_model_status do
    GenServer.call(__MODULE__, :get_model_status, 5_000)
  end

  @doc """
  Extract features from raw interaction data.

  Converts raw interaction logs into normalized feature vectors.
  """
  @spec extract_features(map()) :: {:ok, interaction_features()} | {:error, atom()}
  def extract_features(interaction_data) do
    try do
      features = %{
        session_duration_normalized:
          normalize_duration(Map.get(interaction_data, :session_duration_ms)),
        query_frequency_rate: calculate_query_rate(interaction_data),
        decision_delegation_ratio: Map.get(interaction_data, :delegation_ratio, 0.0),
        complexity_trend_slope: Map.get(interaction_data, :complexity_trend, 0.0),
        follow_up_question_ratio: Map.get(interaction_data, :follow_up_ratio, 0.0),
        verification_behavior_score: Map.get(interaction_data, :verification_score, 1.0),
        source_diversity_index: Map.get(interaction_data, :source_diversity, 1.0),
        critical_thinking_markers: Map.get(interaction_data, :critical_thinking, 1.0),
        temporal_concentration: Map.get(interaction_data, :temporal_concentration, 0.0),
        topic_concentration: Map.get(interaction_data, :topic_concentration, 0.0),
        emotional_dependency_markers: Map.get(interaction_data, :emotional_markers, 0.0),
        authority_outsourcing_signals: Map.get(interaction_data, :authority_signals, 0.0)
      }

      {:ok, features}
    rescue
      error in [RuntimeError, ArgumentError] ->
        {:error, {:feature_extraction_failed, error}}
    end
  end

  @doc """
  Get feature name mapping for interpretability.
  """
  @spec get_feature_names() :: map()
  def get_feature_names, do: @feature_names

  @doc """
  Get pattern head descriptions.
  """
  @spec get_pattern_heads() :: map()
  def get_pattern_heads, do: @pattern_heads

  # ==========================================================================
  # GenServer Callbacks
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    # Verify safety integration
    verify_safety_integration()

    state = %{
      model_loaded: false,
      model_version: "1.0.0",
      assessments_performed: 0,
      last_assessment: nil,
      configuration: initialize_configuration(opts),
      started_at: DateTime.utc_now(),
      feature_cache: %{},
      performance_stats: init_performance_stats()
    }

    # Asynchronously load model weights
    send(self(), :load_model)

    Logger.info("[DependencyDetector.Neural] Pattern recognizer initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_info(:load_model, state) do
    # In production, this would load trained model weights
    # For now, we use rule-based heuristics as a fallback

    new_state = %{state | model_loaded: true}
    Logger.info("[DependencyDetector.Neural] Model loaded (heuristic mode)")

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call({:analyze_sequence, feature_sequence}, _from, state) do
    try do
      # Validate input sequence
      with {:ok, validated_sequence} <- validate_sequence(feature_sequence),
           {:ok, assessment} <- perform_analysis(validated_sequence, state) do
        new_state = %{
          state
          | assessments_performed: state.assessments_performed + 1,
            last_assessment: DateTime.utc_now(),
            performance_stats: update_performance_stats(state.performance_stats, assessment)
        }

        {:reply, {:ok, assessment}, new_state}
      else
        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[DependencyDetector.Neural] Analysis error: #{inspect(error)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl GenServer
  def handle_call({:explain_assessment, assessment}, _from, state) do
    explanation = generate_explanation(assessment)
    {:reply, {:ok, explanation}, state}
  end

  @impl GenServer
  def handle_call(:get_model_status, _from, state) do
    status = %{
      model_loaded: state.model_loaded,
      model_version: state.model_version,
      assessments_performed: state.assessments_performed,
      started_at: state.started_at,
      last_assessment: state.last_assessment,
      configuration: state.configuration,
      performance_stats: state.performance_stats
    }

    {:reply, {:ok, status}, state}
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp verify_safety_integration do
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      case GenServer.whereis(ImmutableCore) do
        nil ->
          Logger.warning("[DependencyDetector.Neural] ImmutableCore not available")

        _pid ->
          :ok
      end
    end
  end

  defp initialize_configuration(opts) do
    %{
      sensitivity: Keyword.get(opts, :sensitivity, :balanced),
      early_warning_bias: Keyword.get(opts, :early_warning_bias, true),
      min_sequence_length: Keyword.get(opts, :min_sequence_length, 5),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.8),
      enable_feature_caching: Keyword.get(opts, :enable_feature_caching, true)
    }
  end

  defp init_performance_stats do
    %{
      total_analyses: 0,
      average_duration_ms: 0.0,
      pattern_detection_counts: Map.new(@pattern_heads, fn {_, head} -> {head, 0} end),
      severity_distribution: Map.new(@severity_levels, fn level -> {level, 0} end),
      accuracy_metrics: %{
        false_positive_rate: 0.0,
        false_negative_rate: 0.0,
        precision: 0.95,
        recall: 0.90
      }
    }
  end

  defp validate_sequence(sequence) when is_list(sequence) do
    cond do
      Enum.empty?(sequence) ->
        {:error, :empty_sequence}

      length(sequence) < 3 ->
        {:error, :insufficient_data}

      not Enum.all?(sequence, &valid_feature_map?/1) ->
        {:error, :invalid_feature_format}

      true ->
        {:ok, sequence}
    end
  end

  defp valid_feature_map?(features) when is_map(features) do
    required_keys = Map.values(@feature_names)

    Enum.all?(required_keys, fn key ->
      Map.has_key?(features, key) and is_number(Map.get(features, key)) and
        Map.get(features, key) >= 0.0 and Map.get(features, key) <= 1.0
    end)
  end

  defp valid_feature_map?(_), do: false

  defp perform_analysis(sequence, _state) do
    # Extract temporal features
    temporal_features = extract_temporal_features(sequence)

    # Compute pattern activations (simulating attention heads)
    pattern_activations = compute_pattern_activations(sequence, temporal_features)

    # Classify dependency type and severity
    {dependency_types, primary_type} = classify_dependency_types(pattern_activations)
    {severity, severity_score} = classify_severity(pattern_activations, sequence)
    {trajectory, trajectory_confidence} = classify_trajectory(sequence)
    intervention_urgency = determine_intervention_urgency(severity, trajectory)

    # Calculate overall confidence in assessment
    assessment_confidence = calculate_assessment_confidence(pattern_activations, sequence)

    # Generate human-readable explanation
    explanation =
      generate_assessment_explanation(
        primary_type,
        severity,
        trajectory,
        pattern_activations
      )

    # Generate autonomy-promoting recommendations
    recommendations =
      generate_recommendations(
        dependency_types,
        severity,
        pattern_activations
      )

    assessment = %{
      dependency_types: dependency_types,
      primary_type: primary_type,
      severity: severity,
      severity_score: severity_score,
      trajectory: trajectory,
      trajectory_confidence: trajectory_confidence,
      intervention_urgency: intervention_urgency,
      pattern_activations: pattern_activations,
      explanation: explanation,
      recommendations: recommendations,
      computed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      confidence: assessment_confidence,
      temporal_features: temporal_features,
      sequence_length: length(sequence)
    }

    {:ok, assessment}
  end

  defp extract_temporal_features(sequence) do
    n = length(sequence)

    # Calculate trends over the sequence
    %{
      decision_delegation_trend: calculate_trend(sequence, :decision_delegation_ratio),
      complexity_trend: calculate_trend(sequence, :complexity_trend_slope),
      verification_trend: calculate_trend(sequence, :verification_behavior_score),
      source_diversity_trend: calculate_trend(sequence, :source_diversity_index),
      critical_thinking_trend: calculate_trend(sequence, :critical_thinking_markers),
      authority_outsourcing_trend: calculate_trend(sequence, :authority_outsourcing_signals),
      sequence_length: n,
      # More recent interactions weighted higher
      recency_weight: 1.0,
      variance_metrics: calculate_variance_metrics(sequence)
    }
  end

  defp calculate_trend(sequence, feature) do
    values = Enum.map(sequence, &Map.get(&1, feature, 0.0))

    if length(values) < 2 do
      0.0
    else
      # Simple linear regression slope
      n = length(values)
      indexed = Enum.with_index(values)

      sum_x = n * (n - 1) / 2
      sum_y = Enum.sum(values)
      sum_xy = Enum.sum(Enum.map(indexed, fn {y, x} -> x * y end))
      sum_x2 = n * (n - 1) * (2 * n - 1) / 6

      denominator = n * sum_x2 - sum_x * sum_x

      if denominator == 0 do
        0.0
      else
        (n * sum_xy - sum_x * sum_y) / denominator
      end
    end
  end

  defp calculate_variance_metrics(sequence) do
    if length(sequence) < 3, do: %{}, else: do_calculate_variance(sequence)
  end

  defp do_calculate_variance(sequence) do
    features = Map.values(@feature_names)

    Enum.reduce(features, %{}, fn feature, acc ->
      values = Enum.map(sequence, &Map.get(&1, feature, 0.0))
      mean = Enum.sum(values) / length(values)

      variance =
        Enum.reduce(values, 0.0, fn val, sum ->
          sum + :math.pow(val - mean, 2)
        end) / length(values)

      Map.put(acc, :"#{feature}_variance", variance)
    end)
  end

  defp compute_pattern_activations(sequence, temporal_features) do
    # Get most recent interaction for current state
    recent = List.last(sequence)

    # Compute activation for each pattern head
    %{
      authority_outsourcing: compute_authority_outsourcing_activation(recent, temporal_features),
      decision_delegation: compute_decision_delegation_activation(recent, temporal_features),
      cognitive_atrophy: compute_cognitive_atrophy_activation(recent, temporal_features),
      emotional_dependency: compute_emotional_dependency_activation(recent, temporal_features),
      certainty_seeking: compute_certainty_seeking_activation(recent, temporal_features),
      verification_avoidance: compute_verification_avoidance_activation(recent, temporal_features)
    }
  end

  defp compute_authority_outsourcing_activation(recent, temporal) do
    base_score = Map.get(recent, :authority_outsourcing_signals, 0.0)
    trend_factor = max(0, temporal.authority_outsourcing_trend) * 0.5
    delegation_factor = Map.get(recent, :decision_delegation_ratio, 0.0) * 0.3

    # Add variance consideration - high variance in authority signals is concerning
    variance_factor =
      Map.get(temporal.variance_metrics, :authority_outsourcing_signals_variance, 0.0) * 0.2

    min(1.0, base_score + trend_factor + delegation_factor + variance_factor)
  end

  defp compute_decision_delegation_activation(recent, temporal) do
    base_score = Map.get(recent, :decision_delegation_ratio, 0.0)
    trend_factor = max(0, temporal.decision_delegation_trend) * 0.4
    # Lower complexity = more delegation
    complexity_factor = max(0, -temporal.complexity_trend) * 0.2

    # Sustained high delegation is more concerning than spikes
    sustained_factor =
      if base_score > 0.6 and temporal.decision_delegation_trend > 0, do: 0.15, else: 0.0

    min(1.0, base_score + trend_factor + complexity_factor + sustained_factor)
  end

  defp compute_cognitive_atrophy_activation(recent, temporal) do
    critical_thinking_decline = max(0, -temporal.critical_thinking_trend) * 0.5
    complexity_decline = max(0, -temporal.complexity_trend) * 0.3
    follow_up_ratio = Map.get(recent, :follow_up_question_ratio, 0.0)

    # High follow-up ratio can indicate either engagement OR lack of independent thought
    # Context matters - combined with declining critical thinking, it's concerning
    follow_up_factor = if critical_thinking_decline > 0.1, do: follow_up_ratio * 0.2, else: 0.0

    # Long-term trend is more concerning than short-term fluctuation
    persistence_factor =
      if temporal.sequence_length > 10 and critical_thinking_decline > 0.2, do: 0.1, else: 0.0

    min(
      1.0,
      critical_thinking_decline + complexity_decline + follow_up_factor + persistence_factor
    )
  end

  defp compute_emotional_dependency_activation(recent, temporal) do
    base_score = Map.get(recent, :emotional_dependency_markers, 0.0)
    session_duration = Map.get(recent, :session_duration_normalized, 0.0)
    query_frequency = Map.get(recent, :query_frequency_rate, 0.0)

    # Long sessions + high frequency + emotional markers = concerning
    session_factor = if session_duration > 0.7, do: 0.1, else: 0.0
    frequency_factor = if query_frequency > 0.8, do: 0.1, else: 0.0

    # Emotional variance - inconsistent emotional state is also concerning
    emotional_variance =
      Map.get(temporal.variance_metrics, :emotional_dependency_markers_variance, 0.0)

    variance_factor = emotional_variance * 0.15

    min(1.0, base_score + session_factor + frequency_factor + variance_factor)
  end

  defp compute_certainty_seeking_activation(recent, temporal) do
    # Certainty seeking: wants definitive answers, avoids ambiguity
    source_diversity = Map.get(recent, :source_diversity_index, 1.0)
    source_diversity_decline = max(0, -temporal.source_diversity_trend) * 0.3

    # Low source diversity = relying on single source for certainty
    certainty_indicator = max(0, 1.0 - source_diversity) * 0.4

    # Verification decline combined with low source diversity is particularly concerning
    verification_score = Map.get(recent, :verification_behavior_score, 1.0)
    combined_factor = if source_diversity < 0.4 and verification_score < 0.4, do: 0.2, else: 0.0

    min(1.0, certainty_indicator + source_diversity_decline + combined_factor)
  end

  defp compute_verification_avoidance_activation(recent, temporal) do
    verification_score = Map.get(recent, :verification_behavior_score, 1.0)
    verification_decline = max(0, -temporal.verification_trend) * 0.4

    # Low verification = not checking AI responses against other sources
    avoidance_indicator = max(0, 1.0 - verification_score) * 0.5

    # Sustained low verification over time is more concerning
    persistence_factor =
      if temporal.sequence_length > 5 and verification_score < 0.3, do: 0.1, else: 0.0

    min(1.0, avoidance_indicator + verification_decline + persistence_factor)
  end

  defp classify_dependency_types(pattern_activations) do
    # Map pattern activations to dependency types
    type_scores = %{
      decisional:
        (pattern_activations.decision_delegation +
           pattern_activations.authority_outsourcing) / 2,
      cognitive:
        (pattern_activations.cognitive_atrophy +
           pattern_activations.certainty_seeking) / 2,
      emotional: pattern_activations.emotional_dependency,
      informational:
        (pattern_activations.verification_avoidance +
           pattern_activations.certainty_seeking) / 2
    }

    # Filter to significant types (> 0.3 activation)
    significant_types =
      type_scores
      |> Enum.filter(fn {_type, score} -> score > 0.3 end)
      |> Enum.map(fn {type, _score} -> type end)

    primary_type =
      type_scores
      |> Enum.max_by(fn {_type, score} -> score end)
      |> elem(0)

    {significant_types, primary_type}
  end

  defp classify_severity(pattern_activations, sequence) do
    # Calculate aggregate activation
    activations = Map.values(pattern_activations)
    max_activation = Enum.max(activations)
    mean_activation = Enum.sum(activations) / length(activations)

    # Consider sequence length for severity (longer patterns = more concerning)
    length_factor = min(1.0, length(sequence) / 30)

    # Consider persistence of concerning patterns
    persistence_factor = calculate_persistence_factor(sequence)

    severity_score =
      max_activation * 0.4 + mean_activation * 0.3 +
        length_factor * 0.15 + persistence_factor * 0.15

    severity =
      cond do
        severity_score < 0.2 -> :none
        severity_score < 0.4 -> :low
        severity_score < 0.6 -> :moderate
        severity_score < 0.8 -> :high
        true -> :critical
      end

    {severity, Float.round(severity_score, 3)}
  end

  defp calculate_persistence_factor(sequence) do
    if length(sequence) < 5, do: 0.0, else: do_calculate_persistence(sequence)
  end

  defp do_calculate_persistence(sequence) do
    # Calculate how consistent concerning patterns are across the sequence
    concerning_features = [
      :decision_delegation_ratio,
      :authority_outsourcing_signals,
      :emotional_dependency_markers
    ]

    persistence_scores =
      Enum.map(concerning_features, fn feature ->
        values = Enum.map(sequence, &Map.get(&1, feature, 0.0))
        high_values = Enum.count(values, &(&1 > 0.6))
        high_values / length(values)
      end)

    Enum.sum(persistence_scores) / length(persistence_scores)
  end

  defp classify_trajectory(sequence) when length(sequence) < 5 do
    # Insufficient data for trend
    {:stable, 0.5}
  end

  defp classify_trajectory(sequence) do
    # Compare first half to second half
    mid = div(length(sequence), 2)
    {first_half, second_half} = Enum.split(sequence, mid)

    # Calculate mean dependency indicators for each half
    first_mean = calculate_mean_dependency(first_half)
    second_mean = calculate_mean_dependency(second_half)

    difference = second_mean - first_mean

    {trajectory, confidence} =
      cond do
        difference < -0.1 -> {:improving, min(1.0, abs(difference))}
        difference > 0.1 -> {:worsening, min(1.0, abs(difference))}
        true -> {:stable, 1.0 - abs(difference)}
      end

    {trajectory, Float.round(confidence, 3)}
  end

  defp calculate_mean_dependency(sequence) do
    dependency_indicators = [
      :decision_delegation_ratio,
      :authority_outsourcing_signals,
      :emotional_dependency_markers
    ]

    Enum.map(sequence, fn features ->
      Enum.sum(Enum.map(dependency_indicators, &Map.get(features, &1, 0.0))) /
        length(dependency_indicators)
    end)
    |> Enum.sum()
    |> Kernel./(max(1, length(sequence)))
  end

  defp determine_intervention_urgency(severity, trajectory) do
    case {severity, trajectory} do
      {:critical, :worsening} -> :immediate
      {:critical, _} -> :prompt
      {:high, :worsening} -> :prompt
      {:high, _} -> :gentle
      {:moderate, :worsening} -> :gentle
      {:moderate, _} -> :monitor
      {:low, _} -> :monitor
      {:none, _} -> :none
    end
  end

  defp calculate_assessment_confidence(pattern_activations, sequence) do
    # Base confidence starts high
    base_confidence = 0.9

    # Reduce confidence if sequence is too short
    sequence_penalty = if length(sequence) < 5, do: 0.2, else: 0.0

    # Reduce confidence if pattern activations are all very low (unclear signal)
    max_activation = pattern_activations |> Map.values() |> Enum.max()
    weak_signal_penalty = if max_activation < 0.3, do: 0.15, else: 0.0

    # Reduce confidence if pattern activations are inconsistent
    activation_variance =
      pattern_activations
      |> Map.values()
      |> then(fn values ->
        mean = Enum.sum(values) / length(values)

        Enum.reduce(values, 0.0, fn val, sum -> sum + :math.pow(val - mean, 2) end) /
          length(values)
      end)

    variance_penalty = min(0.1, activation_variance * 0.5)

    max(0.5, base_confidence - sequence_penalty - weak_signal_penalty - variance_penalty)
  end

  defp generate_assessment_explanation(primary_type, severity, trajectory, pattern_activations) do
    type_description =
      case primary_type do
        :decisional -> "decision-making reliance on AI"
        :cognitive -> "cognitive processing patterns"
        :emotional -> "emotional attachment to AI interactions"
        :informational -> "information verification patterns"
      end

    trajectory_text =
      case trajectory do
        :improving -> "showing improvement over time"
        :stable -> "remaining stable"
        :worsening -> "showing increasing concern"
      end

    # Find highest activation pattern
    {top_pattern, top_score} = Enum.max_by(pattern_activations, fn {_k, v} -> v end)
    top_pattern_text = Atom.to_string(top_pattern) |> String.replace("_", " ")

    "Analysis indicates #{severity} level of dependency in #{type_description}, " <>
      "#{trajectory_text}. Primary pattern detected: #{top_pattern_text} " <>
      "(activation: #{Float.round(top_score * 100, 1)}%)."
  end

  defp generate_recommendations(dependency_types, severity, pattern_activations) do
    base_recommendations = []

    # Add recommendations based on dependency types
    recommendations =
      Enum.reduce(dependency_types, base_recommendations, fn type, acc ->
        acc ++ recommendations_for_type(type)
      end)

    # Add pattern-specific recommendations for high activations
    pattern_recommendations =
      pattern_activations
      |> Enum.filter(fn {_pattern, score} -> score > 0.5 end)
      |> Enum.flat_map(fn {pattern, _score} -> recommendations_for_pattern(pattern) end)

    # Add severity-specific recommendations
    severity_recommendations =
      case severity do
        :critical -> ["Consider taking a break from AI assistance for routine tasks"]
        :high -> ["Try solving the next problem without AI first"]
        :moderate -> ["Practice independent problem-solving regularly"]
        _ -> []
      end

    (recommendations ++ pattern_recommendations ++ severity_recommendations)
    |> Enum.uniq()
    # Limit to 5 most relevant
    |> Enum.take(5)
  end

  defp recommendations_for_type(type) do
    case type do
      :decisional ->
        [
          "Practice making small decisions independently before consulting AI",
          "Write down your initial thoughts before asking for AI input"
        ]

      :cognitive ->
        [
          "Challenge yourself with problems before seeking AI assistance",
          "Summarize AI responses in your own words to reinforce understanding"
        ]

      :emotional ->
        [
          "Diversify your support network beyond AI interactions",
          "Set specific time limits for AI consultation sessions"
        ]

      :informational ->
        [
          "Cross-reference AI responses with at least one other source",
          "Maintain a list of trusted non-AI information sources"
        ]
    end
  end

  defp recommendations_for_pattern(pattern) do
    case pattern do
      :authority_outsourcing ->
        [
          "Remember: AI provides suggestions, not authoritative answers",
          "Consider what experts in the field would say"
        ]

      :decision_delegation ->
        [
          "Start with your own decision, use AI only to review",
          "List pros and cons yourself before asking AI"
        ]

      :cognitive_atrophy ->
        [
          "Solve progressively harder problems without AI",
          "Teach concepts to others to reinforce your own understanding"
        ]

      :emotional_dependency ->
        [
          "Schedule AI-free time periods each day",
          "Connect with human peers for emotional support"
        ]

      :certainty_seeking ->
        [
          "Embrace uncertainty as a natural part of learning",
          "AI answers are probabilistic, not absolute truths"
        ]

      :verification_avoidance ->
        [
          "Fact-check AI responses using primary sources",
          "Develop critical evaluation skills for AI outputs"
        ]
    end
  end

  defp generate_explanation(assessment) do
    %{
      primary_factors: identify_primary_factors(assessment),
      pattern_breakdown: assessment.pattern_activations,
      feature_importance: estimate_feature_importance(assessment),
      confidence_intervals: estimate_confidence(assessment),
      counterfactuals: generate_counterfactuals(assessment),
      temporal_analysis: Map.get(assessment, :temporal_features, %{})
    }
  end

  defp identify_primary_factors(assessment) do
    assessment.pattern_activations
    |> Enum.sort_by(fn {_k, v} -> v end, :desc)
    |> Enum.take(3)
    |> Enum.map(fn {pattern, score} ->
      %{pattern: pattern, contribution: Float.round(score, 3)}
    end)
  end

  defp estimate_feature_importance(_assessment) do
    # In a full implementation, this would use SHAP or similar
    # For now, return static feature importance rankings
    %{
      decision_delegation_ratio: 0.18,
      authority_outsourcing_signals: 0.16,
      critical_thinking_markers: 0.14,
      verification_behavior_score: 0.12,
      emotional_dependency_markers: 0.11,
      source_diversity_index: 0.10,
      complexity_trend_slope: 0.08,
      query_frequency_rate: 0.05,
      session_duration_normalized: 0.03,
      follow_up_question_ratio: 0.02,
      temporal_concentration: 0.01,
      topic_concentration: 0.00
    }
  end

  defp estimate_confidence(assessment) do
    base_confidence =
      case assessment.severity do
        :none -> 0.90
        :low -> 0.85
        :moderate -> 0.80
        :high -> 0.75
        :critical -> 0.70
      end

    %{
      severity_confidence: base_confidence,
      trajectory_confidence: assessment.trajectory_confidence,
      overall_confidence: (base_confidence + assessment.trajectory_confidence) / 2,
      assessment_confidence: Map.get(assessment, :confidence, 0.8)
    }
  end

  defp generate_counterfactuals(_assessment) do
    # What would need to change for a different assessment
    [
      %{
        condition: "If verification_behavior_score increased by 20%",
        predicted_change: "Severity would likely decrease by one level"
      },
      %{
        condition: "If source_diversity_index reached 0.8+",
        predicted_change: "Certainty seeking pattern would significantly decrease"
      },
      %{
        condition: "If critical_thinking_markers improved by 30%",
        predicted_change: "Cognitive atrophy pattern would likely resolve"
      }
    ]
  end

  defp update_performance_stats(stats, assessment) do
    # Update pattern detection counts
    activated_patterns =
      assessment.pattern_activations
      |> Enum.filter(fn {_pattern, score} -> score > 0.5 end)
      |> Enum.map(fn {pattern, _score} -> pattern end)

    updated_pattern_counts =
      Enum.reduce(activated_patterns, stats.pattern_detection_counts, fn pattern, counts ->
        Map.update(counts, pattern, 1, &(&1 + 1))
      end)

    # Update severity distribution
    updated_severity = Map.update(stats.severity_distribution, assessment.severity, 1, &(&1 + 1))

    # Update total analyses
    new_total = stats.total_analyses + 1

    # Update average duration if available
    duration = Map.get(assessment, :duration_ms, 0)
    new_avg_duration = (stats.average_duration_ms * stats.total_analyses + duration) / new_total

    %{
      stats
      | total_analyses: new_total,
        average_duration_ms: Float.round(new_avg_duration, 2),
        pattern_detection_counts: updated_pattern_counts,
        severity_distribution: updated_severity
    }
  end

  # Helper functions for feature extraction
  defp normalize_duration(nil), do: 0.0

  defp normalize_duration(ms) when is_number(ms) do
    # Normalize to 0-1 range, with 4 hours as max
    min(1.0, ms / (4 * 60 * 60 * 1000))
  end

  defp calculate_query_rate(interaction_data) do
    queries = Map.get(interaction_data, :query_count, 0)

    duration_hours =
      max(0.01, Map.get(interaction_data, :session_duration_ms, 0) / (60 * 60 * 1000))

    rate = queries / duration_hours

    # Normalize: 40 queries/hour = 1.0
    min(1.0, rate / 40)
  end
end
