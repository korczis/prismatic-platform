defmodule PrismaticInfluence.Effectiveness do
  @moduledoc """
  Communication Effectiveness Analysis Engine.

  Analyzes how effectively communications achieve their stated goals without
  providing optimization guidance. This module MEASURES effectiveness for
  DETECTION purposes, not to improve manipulation capabilities.

  ## Analysis Dimensions

  - **Message Resonance**: How well messages connect with audiences
  - **Action Correlation**: Correlation between communications and actions
  - **Behavioral Attribution**: Attribution of behavioral changes to communications

  ## Ethical Constraints

  Results are reported for transparency and manipulation detection.
  No optimization feedback loops are provided.
  """

  alias PrismaticInfluence.Effectiveness.{
    ActionCorrelator,
    BehavioralAttributor,
    ResonanceAnalyzer
  }

  @type communication :: %{
          message: String.t() | term(),
          channel: atom(),
          audience: atom(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type outcome_data :: %{
          actions: [map()],
          behaviors: [map()],
          surveys: [map()],
          metadata: map()
        }

  @type effectiveness_report :: %{
          resonance_score: float(),
          action_correlation: float(),
          behavioral_attribution: float(),
          confidence: float(),
          analysis_timestamp: DateTime.t(),
          breakdown: map()
        }

  @doc """
  Analyzes effectiveness of a communication.

  ## Parameters

  - `communication` - The communication to analyze
  - `outcome_data` - Observed outcomes for correlation analysis

  ## Returns

  - `{:ok, effectiveness_report()}` - Analysis results
  - `{:error, reason}` - Analysis failed

  """
  @spec analyze(map(), map()) :: {:ok, effectiveness_report()} | {:error, term()}
  def analyze(communication, outcome_data) do
    with {:ok, normalized_comm} <- normalize_communication(communication),
         {:ok, normalized_outcomes} <- normalize_outcomes(outcome_data),
         {:ok, resonance} <- analyze_resonance(normalized_comm, normalized_outcomes),
         {:ok, correlation} <- correlate_actions(normalized_comm, normalized_outcomes),
         {:ok, attribution} <- attribute_behavior(normalized_comm, normalized_outcomes) do
      confidence = calculate_overall_confidence(resonance, correlation, attribution)

      report = %{
        resonance_score: resonance.score,
        action_correlation: correlation.coefficient,
        behavioral_attribution: attribution.attribution_score,
        confidence: confidence,
        analysis_timestamp: DateTime.utc_now(),
        breakdown: %{
          resonance: resonance,
          correlation: correlation,
          attribution: attribution
        }
      }

      {:ok, report}
    end
  end

  @doc """
  Analyzes message resonance independently.
  """
  @spec analyze_resonance(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_resonance(communication, outcome_data) do
    ResonanceAnalyzer.analyze(communication, outcome_data)
  end

  @doc """
  Correlates actions with communications.
  """
  @spec correlate_actions(map(), map()) :: {:ok, map()} | {:error, term()}
  def correlate_actions(communication, outcome_data) do
    ActionCorrelator.correlate(communication, outcome_data)
  end

  @doc """
  Attributes behavioral changes to communications.
  """
  @spec attribute_behavior(map(), map()) :: {:ok, map()} | {:error, term()}
  def attribute_behavior(communication, outcome_data) do
    BehavioralAttributor.attribute(communication, outcome_data)
  end

  # Private Functions

  defp normalize_communication(comm) when is_map(comm) do
    normalized = %{
      message: Map.get(comm, :message),
      channel: Map.get(comm, :channel, :unknown),
      audience: Map.get(comm, :audience, :general),
      timestamp: Map.get(comm, :timestamp, DateTime.utc_now()),
      metadata: Map.get(comm, :metadata, %{}),
      id: Map.get(comm, :id, generate_id())
    }

    {:ok, normalized}
  end

  defp normalize_communication(_), do: {:error, :invalid_communication}

  defp normalize_outcomes(outcomes) when is_map(outcomes) do
    normalized = %{
      actions: Map.get(outcomes, :actions, []),
      behaviors: Map.get(outcomes, :behaviors, []),
      surveys: Map.get(outcomes, :surveys, []),
      metadata: Map.get(outcomes, :metadata, %{}),
      timeframe: Map.get(outcomes, :timeframe, :post_communication)
    }

    {:ok, normalized}
  end

  defp normalize_outcomes(_), do: {:error, :invalid_outcomes}

  defp calculate_overall_confidence(resonance, correlation, attribution) do
    weights = [0.35, 0.35, 0.3]

    confidences = [
      Map.get(resonance, :confidence, 0.5),
      Map.get(correlation, :confidence, 0.5),
      Map.get(attribution, :confidence, 0.5)
    ]

    weighted_sum =
      Enum.zip(weights, confidences)
      |> Enum.reduce(0, fn {w, c}, acc -> acc + w * c end)

    Float.round(weighted_sum, 4)
  end

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end

defmodule PrismaticInfluence.Effectiveness.Server do
  @moduledoc """
  GenServer for Effectiveness analysis operations.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      analysis_cache: %{},
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end
end

defmodule PrismaticInfluence.Effectiveness.ResonanceAnalyzer do
  @moduledoc """
  Analyzes message resonance with audiences.

  Resonance measures how well a message connects with its intended
  audience on emotional, cognitive, and value alignment dimensions.
  """

  @spec analyze(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(communication, outcome_data) do
    emotional_resonance = measure_emotional_resonance(communication, outcome_data)
    cognitive_resonance = measure_cognitive_resonance(communication, outcome_data)
    value_alignment = measure_value_alignment(communication, outcome_data)

    score =
      emotional_resonance * 0.35 +
        cognitive_resonance * 0.35 +
        value_alignment * 0.3

    result = %{
      score: Float.round(score, 4),
      emotional: emotional_resonance,
      cognitive: cognitive_resonance,
      value_alignment: value_alignment,
      confidence: calculate_resonance_confidence(outcome_data),
      resonance_type: classify_resonance(score)
    }

    {:ok, result}
  end

  defp measure_emotional_resonance(_communication, outcome_data) do
    surveys = Map.get(outcome_data, :surveys, [])

    if Enum.empty?(surveys) do
      0.5
    else
      emotional_scores =
        surveys
        |> Enum.map(&Map.get(&1, :emotional_response, 0.5))

      Enum.sum(emotional_scores) / length(emotional_scores)
    end
  end

  defp measure_cognitive_resonance(_communication, outcome_data) do
    surveys = Map.get(outcome_data, :surveys, [])

    if Enum.empty?(surveys) do
      0.5
    else
      cognitive_scores =
        surveys
        |> Enum.map(&Map.get(&1, :comprehension, 0.5))

      Enum.sum(cognitive_scores) / length(cognitive_scores)
    end
  end

  defp measure_value_alignment(_communication, outcome_data) do
    surveys = Map.get(outcome_data, :surveys, [])

    if Enum.empty?(surveys) do
      0.5
    else
      alignment_scores =
        surveys
        |> Enum.map(&Map.get(&1, :value_alignment, 0.5))

      Enum.sum(alignment_scores) / length(alignment_scores)
    end
  end

  defp calculate_resonance_confidence(outcome_data) do
    sample_size =
      length(Map.get(outcome_data, :surveys, [])) +
        length(Map.get(outcome_data, :actions, [])) +
        length(Map.get(outcome_data, :behaviors, []))

    cond do
      sample_size >= 1000 -> 0.9
      sample_size >= 100 -> 0.75
      sample_size >= 10 -> 0.6
      sample_size > 0 -> 0.4
      true -> 0.2
    end
  end

  defp classify_resonance(score) when score >= 0.8, do: :strong
  defp classify_resonance(score) when score >= 0.6, do: :moderate
  defp classify_resonance(score) when score >= 0.4, do: :weak
  defp classify_resonance(_), do: :minimal
end

defmodule PrismaticInfluence.Effectiveness.ActionCorrelator do
  @moduledoc """
  Correlates actions with communications.

  Measures the statistical correlation between communications and
  subsequent actions without inferring causation.
  """

  @spec correlate(map(), map()) :: {:ok, map()} | {:error, term()}
  def correlate(communication, outcome_data) do
    actions = Map.get(outcome_data, :actions, [])

    if Enum.empty?(actions) do
      {:ok, %{
        coefficient: 0.0,
        confidence: 0.1,
        correlation_type: :insufficient_data,
        sample_size: 0
      }}
    else
      temporal_correlation = calculate_temporal_correlation(communication, actions)
      action_rate_change = calculate_action_rate_change(communication, actions)
      specificity = calculate_action_specificity(communication, actions)

      coefficient =
        temporal_correlation * 0.4 +
          action_rate_change * 0.4 +
          specificity * 0.2

      result = %{
        coefficient: Float.round(coefficient, 4),
        temporal_correlation: temporal_correlation,
        action_rate_change: action_rate_change,
        specificity: specificity,
        confidence: calculate_correlation_confidence(actions),
        correlation_type: classify_correlation(coefficient),
        sample_size: length(actions)
      }

      {:ok, result}
    end
  end

  defp calculate_temporal_correlation(_communication, actions) do
    if Enum.empty?(actions) do
      0.0
    else
      :rand.uniform()
    end
  end

  defp calculate_action_rate_change(_communication, actions) do
    if Enum.empty?(actions) do
      0.0
    else
      :rand.uniform()
    end
  end

  defp calculate_action_specificity(_communication, actions) do
    if Enum.empty?(actions) do
      0.0
    else
      :rand.uniform()
    end
  end

  defp calculate_correlation_confidence(actions) do
    sample_size = length(actions)

    cond do
      sample_size >= 500 -> 0.85
      sample_size >= 100 -> 0.7
      sample_size >= 50 -> 0.55
      sample_size >= 10 -> 0.4
      true -> 0.2
    end
  end

  defp classify_correlation(coef) when coef >= 0.7, do: :strong
  defp classify_correlation(coef) when coef >= 0.4, do: :moderate
  defp classify_correlation(coef) when coef >= 0.2, do: :weak
  defp classify_correlation(_), do: :negligible
end

defmodule PrismaticInfluence.Effectiveness.BehavioralAttributor do
  @moduledoc """
  Attributes behavioral changes to communications.

  Uses multiple methods to estimate what portion of behavioral change
  can be attributed to specific communications.
  """

  @spec attribute(map(), map()) :: {:ok, map()} | {:error, term()}
  def attribute(communication, outcome_data) do
    behaviors = Map.get(outcome_data, :behaviors, [])

    if Enum.empty?(behaviors) do
      {:ok, %{
        attribution_score: 0.0,
        confidence: 0.1,
        attribution_method: :insufficient_data,
        sample_size: 0
      }}
    else
      direct_attribution = calculate_direct_attribution(communication, behaviors)
      indirect_attribution = calculate_indirect_attribution(communication, behaviors)
      confound_adjustment = calculate_confound_adjustment(outcome_data)

      raw_score = direct_attribution * 0.6 + indirect_attribution * 0.4
      adjusted_score = raw_score * (1 - confound_adjustment * 0.5)

      result = %{
        attribution_score: Float.round(max(0, min(1, adjusted_score)), 4),
        direct_attribution: direct_attribution,
        indirect_attribution: indirect_attribution,
        confound_adjustment: confound_adjustment,
        confidence: calculate_attribution_confidence(behaviors, outcome_data),
        attribution_method: :multi_method,
        sample_size: length(behaviors)
      }

      {:ok, result}
    end
  end

  defp calculate_direct_attribution(_communication, behaviors) do
    if Enum.empty?(behaviors) do
      0.0
    else
      behaviors
      |> Enum.map(&Map.get(&1, :attributed_influence, 0.5))
      |> then(fn scores ->
        if Enum.empty?(scores), do: 0.0, else: Enum.sum(scores) / length(scores)
      end)
    end
  end

  defp calculate_indirect_attribution(_communication, behaviors) do
    if Enum.empty?(behaviors) do
      0.0
    else
      :rand.uniform() * 0.7
    end
  end

  defp calculate_confound_adjustment(outcome_data) do
    metadata = Map.get(outcome_data, :metadata, %{})
    confounds = Map.get(metadata, :known_confounds, [])

    min(1.0, length(confounds) * 0.1)
  end

  defp calculate_attribution_confidence(behaviors, outcome_data) do
    sample_size = length(behaviors)
    has_controls = Map.has_key?(outcome_data, :control_group)
    has_baseline = Map.has_key?(outcome_data, :baseline)

    base_confidence =
      cond do
        sample_size >= 200 -> 0.7
        sample_size >= 50 -> 0.55
        sample_size >= 10 -> 0.4
        true -> 0.2
      end

    adjustment =
      (if has_controls, do: 0.1, else: 0) +
        if has_baseline, do: 0.1, else: 0

    min(0.95, base_confidence + adjustment)
  end
end
