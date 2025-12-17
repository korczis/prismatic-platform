defmodule PrismaticNabla.Types.Trait do
  @moduledoc """
  Trait types and tracking for NABLA-Infinity cognitive framework.

  Provides dynamic personality modeling, behavioral patterns, and adaptive
  characteristics for agents with evolution and learning capabilities.
  Inspired by the garden project traits system design.

  ## Trait Categories

  Following the garden project's taxonomy, traits are organized into four
  primary categories:

  - **Cognitive**: Mental processing patterns (analytical, creative, curious, etc.)
  - **Emotional**: Affective tendencies (empathetic, resilient, volatile, etc.)
  - **Behavioral**: Action patterns (cautious, determined, adaptive, etc.)
  - **Social**: Interpersonal characteristics (cooperative, trustworthy, dominant, etc.)

  ## Trait Lifecycle

  Traits evolve through the NABLA levels:

  | Level | Trait Processing |
  |-------|------------------|
  | ∇⁵ | Initial trait inference from social signals |
  | ∇⁹ | Self-trait extraction and identity integration |
  | ∇¹¹ | Pattern recognition across trait expressions |
  | ∇¹² | Philosophical trait integration |

  ## Evolution & Tracking

  Traits support:
  - Time-series tracking with history
  - Trend analysis and prediction
  - Threshold-based alerts
  - Decay and reinforcement

  ## Usage

      # Create a trait measurement
      trait = Trait.measure(:analytical, 0.8, category: :cognitive)

      # Track trait change
      tracker = Trait.track_change(tracker, :empathetic, 0.5, 0.7, :interaction)

      # Get traits by category
      cognitive_traits = Trait.by_category(:cognitive)

  ## Cross-References

  - `PrismaticNabla.Levels.SocialInference` - Level 5 trait attribution
  - `PrismaticNabla.Levels.SelfModeling` - Level 9 self-trait extraction
  - `PrismaticNabla.Types.ConsciousnessIndicator` - Trait-consciousness integration
  """

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc """
  Trait category classification following garden project taxonomy.
  """
  @type category :: :cognitive | :emotional | :behavioral | :social

  @typedoc """
  Individual trait identifiers organized by category.

  **Cognitive Traits**: Mental processing patterns
  - `:analytical` - Systematic, logical thinking
  - `:creative` - Innovative, original thinking
  - `:curious` - Information-seeking, exploratory
  - `:focused` - Concentration and attention
  - `:intuitive` - Pattern recognition, gut-feel decisions

  **Emotional Traits**: Affective tendencies
  - `:empathetic` - Understanding others' emotions
  - `:resilient` - Emotional recovery and stability
  - `:optimistic` - Positive outlook bias
  - `:volatile` - Emotional variability
  - `:composed` - Emotional regulation

  **Behavioral Traits**: Action patterns
  - `:cautious` - Risk-averse, careful
  - `:determined` - Persistent, committed
  - `:adaptive` - Flexible, responsive to change
  - `:aggressive` - Forceful, assertive actions
  - `:methodical` - Systematic, procedural

  **Social Traits**: Interpersonal characteristics
  - `:cooperative` - Collaborative, team-oriented
  - `:trustworthy` - Reliable, honest
  - `:dominant` - Leadership, influence-seeking
  - `:sociable` - Interaction-seeking
  - `:independent` - Self-reliant, autonomous
  """
  @type trait ::
          # Cognitive
          :analytical
          | :creative
          | :curious
          | :focused
          | :intuitive
          # Emotional
          | :empathetic
          | :resilient
          | :optimistic
          | :volatile
          | :composed
          # Behavioral
          | :cautious
          | :determined
          | :adaptive
          | :aggressive
          | :methodical
          # Social
          | :cooperative
          | :trustworthy
          | :dominant
          | :sociable
          | :independent

  @typedoc """
  A single trait measurement with metadata.
  """
  @type measurement :: %{
          trait: trait(),
          value: float(),
          confidence: float(),
          category: category(),
          evidence_count: non_neg_integer(),
          measured_at: DateTime.t(),
          source_level: non_neg_integer() | :infinity
        }

  @typedoc """
  Trait change record for evolution tracking.
  """
  @type change_record :: %{
          trait: trait(),
          old_value: float(),
          new_value: float(),
          delta: float(),
          trigger: atom(),
          timestamp: DateTime.t()
        }

  @typedoc """
  Trait tracker state for time-series tracking.
  """
  @type tracker :: %{
          agent_id: term(),
          trait_history: %{trait() => [measurement()]},
          current_state: %{trait() => measurement()},
          change_triggers: [change_record()],
          trend_analysis: %{trait() => trend()},
          alerts: [alert()]
        }

  @typedoc """
  Trend analysis for a trait over time.
  """
  @type trend :: %{
          direction: :increasing | :decreasing | :stable | :oscillating,
          strength: float(),
          prediction: float(),
          samples: non_neg_integer()
        }

  @typedoc """
  Alert when trait crosses threshold.
  """
  @type alert :: %{
          trait: trait(),
          alert_type: :high | :low | :rapid_change,
          value: float(),
          threshold: float(),
          triggered_at: DateTime.t()
        }

  # ===========================================================================
  # Module Constants - Trait Definitions
  # ===========================================================================

  @cognitive_traits [:analytical, :creative, :curious, :focused, :intuitive]
  @emotional_traits [:empathetic, :resilient, :optimistic, :volatile, :composed]
  @behavioral_traits [:cautious, :determined, :adaptive, :aggressive, :methodical]
  @social_traits [:cooperative, :trustworthy, :dominant, :sociable, :independent]

  @all_traits @cognitive_traits ++ @emotional_traits ++ @behavioral_traits ++ @social_traits

  @trait_categories %{
    cognitive: @cognitive_traits,
    emotional: @emotional_traits,
    behavioral: @behavioral_traits,
    social: @social_traits
  }

  @trait_to_category Enum.reduce(@trait_categories, %{}, fn {category, traits}, acc ->
                       Enum.reduce(traits, acc, fn trait, inner_acc ->
                         Map.put(inner_acc, trait, category)
                       end)
                     end)

  # Trait weights for importance scoring
  @trait_weights %{
    # Cognitive - high weight for reasoning systems
    analytical: 1.2,
    creative: 1.0,
    curious: 0.9,
    focused: 0.8,
    intuitive: 1.1,
    # Emotional - moderate weight
    empathetic: 1.0,
    resilient: 0.9,
    optimistic: 0.7,
    volatile: 0.8,
    composed: 0.9,
    # Behavioral - high weight for action prediction
    cautious: 1.0,
    determined: 1.1,
    adaptive: 1.2,
    aggressive: 0.9,
    methodical: 0.8,
    # Social - high weight for multi-agent scenarios
    cooperative: 1.1,
    trustworthy: 1.3,
    dominant: 0.9,
    sociable: 0.7,
    independent: 0.8
  }

  # Text indicators for trait inference (used by levels 5 and 9)
  @trait_indicators %{
    # Cognitive
    analytical: ["analyze", "logical", "systematic", "rational", "deduce", "examine"],
    creative: ["creative", "innovative", "imaginative", "original", "invent", "novel"],
    curious: ["curious", "interested", "questioning", "exploring", "wonder", "inquire"],
    focused: ["focused", "concentrated", "attentive", "dedicated", "intent"],
    intuitive: ["intuitive", "sense", "feel", "instinct", "hunch", "gut"],
    # Emotional
    empathetic: ["empathetic", "caring", "understanding", "compassionate", "feel for"],
    resilient: ["resilient", "recover", "bounce back", "endure", "persistent"],
    optimistic: ["optimistic", "hopeful", "positive", "bright", "expect good"],
    volatile: ["volatile", "unstable", "moody", "unpredictable", "emotional"],
    composed: ["composed", "calm", "collected", "steady", "balanced", "serene"],
    # Behavioral
    cautious: ["careful", "cautious", "prudent", "wary", "hesitant", "conservative"],
    determined: ["determined", "persistent", "committed", "focused", "resolute"],
    adaptive: ["adaptive", "flexible", "adjust", "change", "responsive", "versatile"],
    aggressive: ["aggressive", "forceful", "assertive", "bold", "competitive"],
    methodical: ["methodical", "systematic", "organized", "procedural", "step-by-step"],
    # Social
    cooperative: ["cooperative", "collaborative", "supportive", "friendly", "team"],
    trustworthy: ["reliable", "honest", "dependable", "trust", "faithful", "loyal"],
    dominant: ["dominant", "leader", "authority", "control", "influence", "direct"],
    sociable: ["sociable", "outgoing", "social", "gregarious", "friendly"],
    independent: ["independent", "autonomous", "self-reliant", "solo", "alone"]
  }

  # Default thresholds for alerts
  @default_thresholds %{
    high: 0.85,
    low: 0.15,
    rapid_change: 0.3
  }

  # ===========================================================================
  # Public API - Trait Queries
  # ===========================================================================

  @doc """
  Returns all defined traits.

  ## Example

      iex> Trait.all() |> length()
      20
  """
  @spec all() :: [trait()]
  def all, do: @all_traits

  @doc """
  Returns all trait categories.

  ## Example

      iex> Trait.categories()
      [:cognitive, :emotional, :behavioral, :social]
  """
  @spec categories() :: [category()]
  def categories, do: Map.keys(@trait_categories)

  @doc """
  Returns traits belonging to a specific category.

  ## Example

      iex> Trait.by_category(:cognitive)
      [:analytical, :creative, :curious, :focused, :intuitive]
  """
  @spec by_category(category()) :: [trait()]
  def by_category(category) do
    Map.get(@trait_categories, category, [])
  end

  @doc """
  Returns the category for a given trait.

  ## Example

      iex> Trait.category(:empathetic)
      :emotional
  """
  @spec category(trait()) :: category() | nil
  def category(trait) do
    Map.get(@trait_to_category, trait)
  end

  @doc """
  Checks if a value is a valid trait.

  ## Example

      iex> Trait.valid?(:analytical)
      true
      iex> Trait.valid?(:invalid)
      false
  """
  @spec valid?(term()) :: boolean()
  def valid?(trait) when trait in @all_traits, do: true
  def valid?(_), do: false

  @doc """
  Returns the weight for a given trait.

  ## Example

      iex> Trait.weight(:trustworthy)
      1.3
  """
  @spec weight(trait()) :: float()
  def weight(trait), do: Map.get(@trait_weights, trait, 1.0)

  @doc """
  Returns the text indicators used for inferring a trait.

  ## Example

      iex> Trait.indicators(:analytical)
      ["analyze", "logical", "systematic", "rational", "deduce", "examine"]
  """
  @spec indicators(trait()) :: [String.t()]
  def indicators(trait) do
    Map.get(@trait_indicators, trait, [])
  end

  # ===========================================================================
  # Public API - Trait Measurement
  # ===========================================================================

  @doc """
  Creates a new trait measurement.

  ## Options

  - `:confidence` - Confidence in the measurement (0.0-1.0), default 0.5
  - `:evidence_count` - Number of evidence items, default 1
  - `:source_level` - NABLA level that produced this measurement, default 5

  ## Example

      iex> Trait.measure(:analytical, 0.8, confidence: 0.9)
      %{trait: :analytical, value: 0.8, confidence: 0.9, category: :cognitive, ...}
  """
  @spec measure(trait(), float(), keyword()) :: measurement()
  def measure(trait, value, opts \\ []) do
    %{
      trait: trait,
      value: clamp(value),
      confidence: Keyword.get(opts, :confidence, 0.5) |> clamp(),
      category: category(trait),
      evidence_count: Keyword.get(opts, :evidence_count, 1),
      measured_at: DateTime.utc_now(),
      source_level: Keyword.get(opts, :source_level, 5)
    }
  end

  @doc """
  Infers traits from text content using indicator matching.

  Returns a list of trait measurements with confidence based on
  indicator match counts.

  ## Example

      iex> Trait.infer_from_text("She is very analytical and logical in her approach")
      [%{trait: :analytical, value: 0.6, ...}]
  """
  @spec infer_from_text(String.t(), keyword()) :: [measurement()]
  def infer_from_text(text, opts \\ []) do
    text_lower = String.downcase(text)
    source_level = Keyword.get(opts, :source_level, 5)

    @trait_indicators
    |> Enum.flat_map(fn {trait, indicators} ->
      matches = Enum.count(indicators, &String.contains?(text_lower, &1))

      if matches > 0 do
        value = min(1.0, matches * 0.3)
        confidence = min(1.0, matches * 0.25)

        [
          measure(trait, value,
            confidence: confidence,
            evidence_count: matches,
            source_level: source_level
          )
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(& &1.value, :desc)
  end

  @doc """
  Combines multiple measurements for the same trait.

  Uses weighted average based on confidence scores.

  ## Example

      iex> measurements = [Trait.measure(:analytical, 0.8), Trait.measure(:analytical, 0.6)]
      iex> Trait.combine_measurements(measurements)
      %{trait: :analytical, value: 0.7, ...}
  """
  @spec combine_measurements([measurement()]) :: measurement() | nil
  def combine_measurements([]), do: nil

  def combine_measurements([single]), do: single

  def combine_measurements(measurements) do
    # Group by trait - should all be the same
    trait = hd(measurements).trait

    # Weighted average by confidence
    total_weight = Enum.sum(Enum.map(measurements, & &1.confidence))

    weighted_value =
      if total_weight > 0 do
        Enum.reduce(measurements, 0.0, fn m, acc ->
          acc + m.value * m.confidence
        end) / total_weight
      else
        Enum.sum(Enum.map(measurements, & &1.value)) / length(measurements)
      end

    # Combined confidence increases slightly with more evidence
    avg_confidence = Enum.sum(Enum.map(measurements, & &1.confidence)) / length(measurements)
    combined_confidence = min(1.0, avg_confidence * (1.0 + length(measurements) * 0.05))

    total_evidence = Enum.sum(Enum.map(measurements, & &1.evidence_count))

    measure(trait, weighted_value,
      confidence: combined_confidence,
      evidence_count: total_evidence,
      source_level: hd(measurements).source_level
    )
  end

  # ===========================================================================
  # Public API - Trait Tracking & Evolution
  # ===========================================================================

  @doc """
  Creates a new trait tracker for an agent.

  ## Example

      iex> Trait.new_tracker("agent-1")
      %{agent_id: "agent-1", trait_history: %{}, ...}
  """
  @spec new_tracker(term()) :: tracker()
  def new_tracker(agent_id) do
    %{
      agent_id: agent_id,
      trait_history: %{},
      current_state: %{},
      change_triggers: [],
      trend_analysis: %{},
      alerts: []
    }
  end

  @doc """
  Records a trait measurement in the tracker.

  ## Example

      iex> tracker = Trait.new_tracker("agent-1")
      iex> measurement = Trait.measure(:analytical, 0.8)
      iex> Trait.record(tracker, measurement)
      %{agent_id: "agent-1", current_state: %{analytical: ...}, ...}
  """
  @spec record(tracker(), measurement()) :: tracker()
  def record(tracker, measurement) do
    trait = measurement.trait

    # Add to history
    history = Map.get(tracker.trait_history, trait, [])
    updated_history = [measurement | history] |> Enum.take(100)

    # Update current state
    current_state = Map.put(tracker.current_state, trait, measurement)

    # Check for alerts
    alerts = check_alerts(tracker, measurement)

    # Update trend analysis
    trend = analyze_trend(updated_history)

    %{
      tracker
      | trait_history: Map.put(tracker.trait_history, trait, updated_history),
        current_state: current_state,
        alerts: alerts ++ tracker.alerts,
        trend_analysis: Map.put(tracker.trend_analysis, trait, trend)
    }
  end

  @doc """
  Records a trait change with trigger information.

  ## Example

      iex> tracker = Trait.new_tracker("agent-1")
      iex> Trait.track_change(tracker, :empathetic, 0.5, 0.7, :positive_interaction)
      %{change_triggers: [%{trait: :empathetic, delta: 0.2, ...}], ...}
  """
  @spec track_change(tracker(), trait(), float(), float(), atom()) :: tracker()
  def track_change(tracker, trait, old_value, new_value, trigger) do
    change = %{
      trait: trait,
      old_value: old_value,
      new_value: new_value,
      delta: new_value - old_value,
      trigger: trigger,
      timestamp: DateTime.utc_now()
    }

    # Also record the new measurement
    measurement = measure(trait, new_value, confidence: 0.8)
    tracker = record(tracker, measurement)

    %{tracker | change_triggers: [change | tracker.change_triggers] |> Enum.take(500)}
  end

  @doc """
  Gets the current value for a trait from the tracker.

  ## Example

      iex> tracker = Trait.record(Trait.new_tracker("a"), Trait.measure(:analytical, 0.8))
      iex> Trait.get_current(tracker, :analytical)
      0.8
  """
  @spec get_current(tracker(), trait()) :: float() | nil
  def get_current(tracker, trait) do
    case Map.get(tracker.current_state, trait) do
      nil -> nil
      measurement -> measurement.value
    end
  end

  @doc """
  Gets the trend for a trait.

  ## Example

      iex> Trait.get_trend(tracker, :analytical)
      %{direction: :increasing, strength: 0.3, prediction: 0.85, samples: 5}
  """
  @spec get_trend(tracker(), trait()) :: trend() | nil
  def get_trend(tracker, trait) do
    Map.get(tracker.trend_analysis, trait)
  end

  @doc """
  Applies time decay to all traits in the tracker.

  Traits decay towards a neutral value (0.5) over time.

  ## Options

  - `:decay_rate` - Rate of decay (0.0-1.0), default 0.01
  - `:neutral_value` - Target value for decay, default 0.5

  ## Example

      iex> Trait.apply_decay(tracker, decay_rate: 0.05)
  """
  @spec apply_decay(tracker(), keyword()) :: tracker()
  def apply_decay(tracker, opts \\ []) do
    decay_rate = Keyword.get(opts, :decay_rate, 0.01)
    neutral = Keyword.get(opts, :neutral_value, 0.5)

    updated_state =
      Enum.reduce(tracker.current_state, %{}, fn {trait, measurement}, acc ->
        decayed_value = measurement.value + (neutral - measurement.value) * decay_rate

        updated_measurement = %{
          measurement
          | value: clamp(decayed_value),
            measured_at: DateTime.utc_now()
        }

        Map.put(acc, trait, updated_measurement)
      end)

    %{tracker | current_state: updated_state}
  end

  @doc """
  Exports current trait state as a summary map.

  Useful for serialization and cross-level communication.

  ## Example

      iex> Trait.export_state(tracker)
      %{
        analytical: %{value: 0.8, trend: :increasing},
        empathetic: %{value: 0.7, trend: :stable},
        ...
      }
  """
  @spec export_state(tracker()) :: map()
  def export_state(tracker) do
    Enum.reduce(tracker.current_state, %{}, fn {trait, measurement}, acc ->
      trend = Map.get(tracker.trend_analysis, trait, %{direction: :unknown})

      Map.put(acc, trait, %{
        value: measurement.value,
        confidence: measurement.confidence,
        category: measurement.category,
        trend: Map.get(trend, :direction, :unknown)
      })
    end)
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: value

  defp check_alerts(tracker, measurement) do
    thresholds = @default_thresholds
    alerts = []

    # High value alert
    alerts =
      if measurement.value >= thresholds.high do
        [
          %{
            trait: measurement.trait,
            alert_type: :high,
            value: measurement.value,
            threshold: thresholds.high,
            triggered_at: DateTime.utc_now()
          }
          | alerts
        ]
      else
        alerts
      end

    # Low value alert
    alerts =
      if measurement.value <= thresholds.low do
        [
          %{
            trait: measurement.trait,
            alert_type: :low,
            value: measurement.value,
            threshold: thresholds.low,
            triggered_at: DateTime.utc_now()
          }
          | alerts
        ]
      else
        alerts
      end

    # Rapid change alert
    previous = Map.get(tracker.current_state, measurement.trait)

    alerts =
      if previous && abs(measurement.value - previous.value) >= thresholds.rapid_change do
        [
          %{
            trait: measurement.trait,
            alert_type: :rapid_change,
            value: measurement.value,
            threshold: thresholds.rapid_change,
            triggered_at: DateTime.utc_now()
          }
          | alerts
        ]
      else
        alerts
      end

    alerts
  end

  defp analyze_trend([]), do: %{direction: :unknown, strength: 0.0, prediction: 0.5, samples: 0}

  defp analyze_trend([single]) do
    %{direction: :stable, strength: 0.0, prediction: single.value, samples: 1}
  end

  defp analyze_trend(history) do
    # Take recent samples for trend analysis
    recent = Enum.take(history, 10)
    values = Enum.map(recent, & &1.value)
    n = length(values)

    # Calculate simple linear regression
    avg = Enum.sum(values) / n
    indexed = Enum.with_index(values)

    slope =
      if n > 1 do
        numerator =
          Enum.reduce(indexed, 0.0, fn {v, i}, acc ->
            acc + (i - (n - 1) / 2) * (v - avg)
          end)

        denominator =
          Enum.reduce(0..(n - 1), 0.0, fn i, acc ->
            acc + :math.pow(i - (n - 1) / 2, 2)
          end)

        if denominator != 0, do: numerator / denominator, else: 0.0
      else
        0.0
      end

    # Determine direction and strength
    {direction, strength} =
      cond do
        abs(slope) < 0.02 -> {:stable, 0.0}
        slope > 0.1 -> {:increasing, min(1.0, slope * 5)}
        slope < -0.1 -> {:decreasing, min(1.0, abs(slope) * 5)}
        slope > 0 -> {:increasing, slope * 5}
        true -> {:decreasing, abs(slope) * 5}
      end

    # Simple prediction (next value based on trend)
    latest = hd(values)
    prediction = clamp(latest + slope)

    %{direction: direction, strength: strength, prediction: prediction, samples: n}
  end
end
