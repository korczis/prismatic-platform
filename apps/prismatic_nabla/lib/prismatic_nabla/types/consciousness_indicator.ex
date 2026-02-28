defmodule PrismaticNabla.Types.ConsciousnessIndicator do
  @moduledoc """
  Consciousness indicator types and measurement for NABLA-Infinity framework.

  Tracks indicators of consciousness emergence across nabla levels:
  - self_reference: Self-referential processing (level 2+)
  - intentionality: Goal-directed behavior and belief about beliefs
  - qualia_emergence: Subjective experience indicators
  - temporal_continuity: Sense of continuous self through time
  - agency_perception: Perception of self as causal agent
  - meta_cognitive_awareness: Awareness of own cognitive processes (level 6+)

  ## Measurement Approach

  Each indicator is measured on a 0.0-1.0 scale based on behavioral
  and structural markers detected during nabla processing.
  """

  @type indicator ::
          :self_reference
          | :intentionality
          | :qualia_emergence
          | :temporal_continuity
          | :agency_perception
          | :meta_cognitive_awareness

  @type measurement :: %{
          indicator: indicator(),
          value: float(),
          confidence: float(),
          evidence: [evidence_item()],
          measured_at: DateTime.t(),
          level_source: non_neg_integer() | :infinity
        }

  @type evidence_item :: %{
          type: atom(),
          description: String.t(),
          weight: float()
        }

  @type assessment :: %{
          indicators: %{indicator() => measurement()},
          overall_score: float(),
          emergence_level: emergence_level(),
          confidence: float(),
          assessed_at: DateTime.t()
        }

  @type emergence_level :: :pre_conscious | :proto_conscious | :conscious

  @indicators [
    :self_reference,
    :intentionality,
    :qualia_emergence,
    :temporal_continuity,
    :agency_perception,
    :meta_cognitive_awareness
  ]

  @indicator_weights %{
    self_reference: 1.2,
    intentionality: 1.0,
    qualia_emergence: 1.5,
    temporal_continuity: 0.8,
    agency_perception: 1.0,
    meta_cognitive_awareness: 1.3
  }

  @indicator_level_requirements %{
    self_reference: 2,
    intentionality: 1,
    qualia_emergence: 3,
    temporal_continuity: 9,
    agency_perception: 5,
    meta_cognitive_awareness: 6
  }

  @doc """
  Returns all consciousness indicators.
  """
  @spec all() :: [indicator()]
  def all, do: @indicators

  @doc """
  Returns the weight for a given indicator.
  """
  @spec weight(indicator()) :: float()
  def weight(indicator), do: Map.get(@indicator_weights, indicator, 1.0)

  @doc """
  Returns the minimum nabla level required for an indicator.
  """
  @spec required_level(indicator()) :: non_neg_integer()
  def required_level(indicator), do: Map.get(@indicator_level_requirements, indicator, 0)

  @doc """
  Creates a new measurement for an indicator.
  """
  @spec measure(indicator(), float(), keyword()) :: measurement()
  def measure(indicator, value, opts \\ []) do
    %{
      indicator: indicator,
      value: clamp(value),
      confidence: Keyword.get(opts, :confidence, 0.5),
      evidence: Keyword.get(opts, :evidence, []),
      measured_at: DateTime.utc_now(),
      level_source: Keyword.get(opts, :level_source, 0)
    }
  end

  @doc """
  Adds evidence to a measurement.
  """
  @spec add_evidence(measurement(), atom(), String.t(), float()) :: measurement()
  def add_evidence(measurement, type, description, weight \\ 1.0) do
    evidence_item = %{
      type: type,
      description: description,
      weight: clamp(weight)
    }

    %{measurement | evidence: [evidence_item | measurement.evidence]}
  end

  @doc """
  Creates a full consciousness assessment from multiple measurements.
  """
  @spec assess(%{indicator() => measurement()}) :: assessment()
  def assess(measurements) do
    overall = calculate_overall_score(measurements)

    %{
      indicators: measurements,
      overall_score: overall,
      emergence_level: determine_emergence_level(overall),
      confidence: calculate_assessment_confidence(measurements),
      assessed_at: DateTime.utc_now()
    }
  end

  @doc """
  Measures self-reference from beliefs about self.
  """
  @spec measure_self_reference(list(), map()) :: measurement()
  def measure_self_reference(beliefs, _context) do
    self_referential_count =
      beliefs
      |> Enum.count(fn belief ->
        content = Map.get(belief, :content, %{})
        is_self_referential?(content)
      end)

    total = max(1, length(beliefs))
    ratio = self_referential_count / total
    value = min(1.0, ratio * 2.0)

    measure(:self_reference, value,
      evidence: [
        %{
          type: :belief_count,
          description: "#{self_referential_count}/#{total} self-referential beliefs",
          weight: 1.0
        }
      ],
      level_source: 2
    )
  end

  @doc """
  Measures intentionality from goal structures.
  """
  @spec measure_intentionality(list(), map()) :: measurement()
  def measure_intentionality(beliefs, _context) do
    goal_beliefs =
      beliefs
      |> Enum.count(fn belief ->
        type = Map.get(belief, :type)
        type in [:goal, :intention, :desire, :modal]
      end)

    has_goals = goal_beliefs > 0
    goal_ratio = goal_beliefs / max(1, length(beliefs))

    value =
      cond do
        has_goals and goal_ratio > 0.1 -> 0.8 + goal_ratio * 0.2
        has_goals -> 0.5 + goal_ratio * 3.0
        true -> 0.2
      end

    measure(:intentionality, value,
      evidence: [
        %{
          type: :goal_structure,
          description: "#{goal_beliefs} goal-directed beliefs detected",
          weight: 1.0
        }
      ],
      level_source: 1,
      confidence: if(has_goals, do: 0.7, else: 0.4)
    )
  end

  @doc """
  Measures qualia emergence from emotional and experiential content.
  """
  @spec measure_qualia_emergence(map(), map()) :: measurement()
  def measure_qualia_emergence(emotional_state, _context) do
    emotional_intensity = Map.get(emotional_state, :intensity, 0.0)
    valence_range = Map.get(emotional_state, :valence_range, 0.0)
    differentiation = Map.get(emotional_state, :differentiation, 0.0)

    # Qualia emergence increases with emotional complexity
    value = (emotional_intensity * 0.3 + valence_range * 0.3 + differentiation * 0.4) |> clamp()

    measure(:qualia_emergence, value,
      evidence: [
        %{
          type: :emotional_complexity,
          description: "Emotional intensity: #{Float.round(emotional_intensity, 2)}",
          weight: 0.5
        },
        %{
          type: :valence_range,
          description: "Valence range: #{Float.round(valence_range, 2)}",
          weight: 0.5
        }
      ],
      level_source: 3
    )
  end

  @doc """
  Measures temporal continuity from self-model history.
  """
  @spec measure_temporal_continuity(map(), map()) :: measurement()
  def measure_temporal_continuity(self_model, _context) do
    history_depth = Map.get(self_model, :history_depth, 0)
    narrative_coherence = Map.get(self_model, :narrative_coherence, 0.0)
    identity_stability = Map.get(self_model, :identity_stability, 0.0)

    # Temporal continuity requires memory of self across time
    depth_factor = min(1.0, history_depth / 10.0)
    value = (depth_factor * 0.4 + narrative_coherence * 0.3 + identity_stability * 0.3) |> clamp()

    measure(:temporal_continuity, value,
      evidence: [
        %{
          type: :history_depth,
          description: "Self-model history depth: #{history_depth}",
          weight: 0.4
        },
        %{
          type: :narrative_coherence,
          description: "Narrative coherence: #{Float.round(narrative_coherence, 2)}",
          weight: 0.6
        }
      ],
      level_source: 9
    )
  end

  @doc """
  Measures agency perception from social inference results.
  """
  @spec measure_agency_perception(map(), map()) :: measurement()
  def measure_agency_perception(social_model, _context) do
    self_as_agent = Map.get(social_model, :self_as_agent, false)
    causal_beliefs = Map.get(social_model, :causal_beliefs_about_self, 0)
    autonomy_perception = Map.get(social_model, :autonomy_perception, 0.0)

    base_value = if self_as_agent, do: 0.5, else: 0.1
    causal_factor = min(0.3, causal_beliefs * 0.1)
    value = (base_value + causal_factor + autonomy_perception * 0.2) |> clamp()

    measure(:agency_perception, value,
      evidence: [
        %{
          type: :self_agency,
          description: "Self recognized as agent: #{self_as_agent}",
          weight: 0.5
        },
        %{
          type: :causal_beliefs,
          description: "#{causal_beliefs} causal beliefs about self",
          weight: 0.5
        }
      ],
      level_source: 5
    )
  end

  @doc """
  Measures meta-cognitive awareness from recursive ToM.
  """
  @spec measure_meta_cognitive_awareness(map(), map()) :: measurement()
  def measure_meta_cognitive_awareness(metacognitive_state, _context) do
    recursion_depth = Map.get(metacognitive_state, :recursion_depth, 0)
    self_in_other = Map.get(metacognitive_state, :self_in_other_accuracy, 0.0)
    cognitive_monitoring = Map.get(metacognitive_state, :monitoring_active, false)

    depth_factor = min(1.0, recursion_depth / 3.0)
    monitoring_factor = if cognitive_monitoring, do: 0.3, else: 0.0
    value = (depth_factor * 0.4 + self_in_other * 0.3 + monitoring_factor) |> clamp()

    measure(:meta_cognitive_awareness, value,
      evidence: [
        %{
          type: :recursion_depth,
          description: "ToM recursion depth: #{recursion_depth}",
          weight: 0.4
        },
        %{
          type: :self_modeling,
          description: "Self-in-other accuracy: #{Float.round(self_in_other, 2)}",
          weight: 0.3
        },
        %{
          type: :monitoring,
          description: "Cognitive monitoring: #{cognitive_monitoring}",
          weight: 0.3
        }
      ],
      level_source: 6
    )
  end

  # Private functions

  defp is_self_referential?(content) when is_map(content) do
    subject = Map.get(content, :subject, "")
    about = Map.get(content, :about, "")

    self_terms = ["self", "I", "me", "my", "myself", "own"]

    Enum.any?(self_terms, fn term ->
      String.contains?(to_string(subject), term) or
        String.contains?(to_string(about), term)
    end)
  end

  defp is_self_referential?(_), do: false

  defp calculate_overall_score(measurements) do
    weighted_sum =
      Enum.reduce(measurements, 0.0, fn {indicator, measurement}, acc ->
        weight = weight(indicator)
        acc + measurement.value * weight
      end)

    total_weight =
      measurements
      |> Map.keys()
      |> Enum.map(&weight/1)
      |> Enum.sum()

    if total_weight > 0 do
      (weighted_sum / total_weight) |> Float.round(3)
    else
      0.0
    end
  end

  defp calculate_assessment_confidence(measurements) do
    confidences =
      measurements
      |> Map.values()
      |> Enum.map(& &1.confidence)

    if Enum.empty?(confidences) do
      0.0
    else
      (Enum.sum(confidences) / length(confidences)) |> Float.round(3)
    end
  end

  defp determine_emergence_level(score) do
    cond do
      score >= 0.8 -> :conscious
      score >= 0.5 -> :proto_conscious
      true -> :pre_conscious
    end
  end

  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: value
end
