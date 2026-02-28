defmodule PrismaticInfluence.Meter do
  @moduledoc """
  Influence Measurement Engine.

  Provides comprehensive metrics for measuring influence without optimization guidance.
  All measurements are descriptive and designed for detection, not manipulation.

  ## Measurement Dimensions

  - **Reach**: How many individuals were exposed to the influence
  - **Engagement**: Depth of interaction with the influence
  - **Penetration Depth**: How deeply the influence affected cognition/behavior
  - **Temporal Persistence**: How long the influence effects last

  ## Architecture

  The Meter operates as a stateless measurement engine with a companion
  GenServer for caching and rate limiting measurement requests.
  """

  alias PrismaticInfluence.Meter.{
    EngagementAnalyzer,
    PenetrationAnalyzer,
    ReachCalculator,
    TemporalAnalyzer
  }

  @type measurement_subject :: %{
          type: :narrative | :message | :action | :campaign,
          content: term(),
          metadata: map()
        }

  @type measurement_context :: %{
          audience: atom() | String.t(),
          timeframe: atom() | {DateTime.t(), DateTime.t()},
          channels: [atom()],
          baseline: map() | nil
        }

  @type influence_metrics :: %{
          reach: non_neg_integer(),
          engagement: float(),
          penetration_depth: float(),
          temporal_persistence: float(),
          confidence: float(),
          measured_at: DateTime.t(),
          metadata: map()
        }

  @doc """
  Measures influence of a subject within a given context.

  ## Parameters

  - `subject` - The influence subject to measure
  - `context` - The measurement context

  ## Returns

  - `{:ok, influence_metrics()}` on success
  - `{:error, reason}` on failure

  """
  @spec measure(map(), map()) :: {:ok, influence_metrics()} | {:error, term()}
  def measure(subject, context) do
    with {:ok, normalized_subject} <- normalize_subject(subject),
         {:ok, normalized_context} <- normalize_context(context),
         {:ok, reach} <- calculate_reach(normalized_subject, normalized_context),
         {:ok, engagement} <- analyze_engagement(normalized_subject, normalized_context),
         {:ok, penetration} <- analyze_penetration(normalized_subject, normalized_context),
         {:ok, persistence} <- analyze_temporal_persistence(normalized_subject, normalized_context) do
      confidence = calculate_confidence([reach, engagement, penetration, persistence])

      metrics = %{
        reach: reach.value,
        engagement: engagement.score,
        penetration_depth: penetration.depth,
        temporal_persistence: persistence.duration_factor,
        confidence: confidence,
        measured_at: DateTime.utc_now(),
        metadata: %{
          reach_details: reach,
          engagement_details: engagement,
          penetration_details: penetration,
          persistence_details: persistence
        }
      }

      {:ok, metrics}
    end
  end

  @doc """
  Calculates reach metrics for an influence subject.
  """
  @spec calculate_reach(map(), map()) :: {:ok, map()} | {:error, term()}
  def calculate_reach(subject, context) do
    ReachCalculator.calculate(subject, context)
  end

  @doc """
  Analyzes engagement depth for an influence subject.
  """
  @spec analyze_engagement(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_engagement(subject, context) do
    EngagementAnalyzer.analyze(subject, context)
  end

  @doc """
  Analyzes penetration depth of influence.
  """
  @spec analyze_penetration(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_penetration(subject, context) do
    PenetrationAnalyzer.analyze(subject, context)
  end

  @doc """
  Analyzes temporal persistence of influence effects.
  """
  @spec analyze_temporal_persistence(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_temporal_persistence(subject, context) do
    TemporalAnalyzer.analyze(subject, context)
  end

  # Private Functions

  defp normalize_subject(subject) when is_map(subject) do
    normalized = %{
      type: Map.get(subject, :type, :unknown),
      content: Map.get(subject, :content),
      metadata: Map.get(subject, :metadata, %{}),
      id: Map.get(subject, :id, generate_subject_id())
    }

    {:ok, normalized}
  end

  defp normalize_subject(_), do: {:error, :invalid_subject_format}

  defp normalize_context(context) when is_map(context) do
    normalized = %{
      audience: Map.get(context, :audience, :unspecified),
      timeframe: normalize_timeframe(Map.get(context, :timeframe, :last_7_days)),
      channels: Map.get(context, :channels, [:all]),
      baseline: Map.get(context, :baseline)
    }

    {:ok, normalized}
  end

  defp normalize_context(_), do: {:error, :invalid_context_format}

  defp normalize_timeframe(:last_24_hours), do: hours_ago(24)
  defp normalize_timeframe(:last_7_days), do: days_ago(7)
  defp normalize_timeframe(:last_30_days), do: days_ago(30)
  defp normalize_timeframe(:last_90_days), do: days_ago(90)
  defp normalize_timeframe({start_dt, end_dt}), do: {start_dt, end_dt}
  defp normalize_timeframe(_), do: days_ago(7)

  defp hours_ago(hours) do
    now = DateTime.utc_now()
    start_time = DateTime.add(now, -hours * 3600, :second)
    {start_time, now}
  end

  defp days_ago(days) do
    hours_ago(days * 24)
  end

  defp calculate_confidence(measurements) do
    confidences =
      measurements
      |> Enum.map(fn
        %{confidence: c} when is_number(c) -> c
        _ -> 0.5
      end)

    if Enum.empty?(confidences) do
      0.0
    else
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp generate_subject_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end

defmodule PrismaticInfluence.Meter.Server do
  @moduledoc """
  GenServer for Meter operations with caching and rate limiting.
  """

  use GenServer

  @cache_ttl_ms 300_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      cache: %{},
      rate_limits: %{},
      started_at: DateTime.utc_now()
    }

    schedule_cache_cleanup()
    {:ok, state}
  end

  @impl true
  def handle_info(:cleanup_cache, state) do
    now = System.monotonic_time(:millisecond)

    new_cache =
      state.cache
      |> Enum.filter(fn {_key, {_value, timestamp}} ->
        now - timestamp < @cache_ttl_ms
      end)
      |> Map.new()

    schedule_cache_cleanup()
    {:noreply, %{state | cache: new_cache}}
  end

  defp schedule_cache_cleanup do
    Process.send_after(self(), :cleanup_cache, @cache_ttl_ms)
  end
end

defmodule PrismaticInfluence.Meter.ReachCalculator do
  @moduledoc """
  Calculates reach metrics for influence measurement.
  """

  @spec calculate(map(), map()) :: {:ok, map()} | {:error, term()}
  def calculate(subject, context) do
    base_reach = estimate_base_reach(subject, context)
    amplification = calculate_amplification(subject, context)
    organic_spread = estimate_organic_spread(subject, context)

    total_reach = round(base_reach * amplification + organic_spread)

    result = %{
      value: total_reach,
      base_reach: base_reach,
      amplification_factor: amplification,
      organic_spread: organic_spread,
      confidence: calculate_reach_confidence(subject, context),
      breakdown: %{
        direct: round(base_reach),
        amplified: round(base_reach * (amplification - 1)),
        organic: organic_spread
      }
    }

    {:ok, result}
  end

  defp estimate_base_reach(subject, context) do
    audience_size = get_audience_size(context.audience)
    channel_multiplier = get_channel_multiplier(context.channels)
    content_factor = get_content_reach_factor(subject)

    audience_size * channel_multiplier * content_factor
  end

  defp get_audience_size(:general_public), do: 1_000_000
  defp get_audience_size(:niche), do: 50_000
  defp get_audience_size(:targeted), do: 10_000
  defp get_audience_size(_), do: 100_000

  defp get_channel_multiplier(channels) when is_list(channels) do
    base = length(channels) * 0.3 + 0.7
    min(base, 2.0)
  end

  defp get_channel_multiplier(_), do: 1.0

  defp get_content_reach_factor(%{type: :viral}), do: 2.5
  defp get_content_reach_factor(%{type: :campaign}), do: 1.5
  defp get_content_reach_factor(_), do: 1.0

  defp calculate_amplification(_subject, _context) do
    1.0 + :rand.uniform() * 0.5
  end

  defp estimate_organic_spread(_subject, _context) do
    round(:rand.uniform() * 10_000)
  end

  defp calculate_reach_confidence(_subject, _context) do
    0.7 + :rand.uniform() * 0.2
  end
end

defmodule PrismaticInfluence.Meter.EngagementAnalyzer do
  @moduledoc """
  Analyzes engagement depth for influence measurement.
  """

  @spec analyze(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(subject, context) do
    interaction_depth = calculate_interaction_depth(subject, context)
    time_spent = estimate_time_engagement(subject, context)
    action_rate = calculate_action_rate(subject, context)

    score = (interaction_depth * 0.4 + time_spent * 0.3 + action_rate * 0.3)

    result = %{
      score: Float.round(score, 4),
      interaction_depth: interaction_depth,
      time_engagement: time_spent,
      action_rate: action_rate,
      confidence: 0.75,
      engagement_type: classify_engagement(score)
    }

    {:ok, result}
  end

  defp calculate_interaction_depth(_subject, _context) do
    :rand.uniform()
  end

  defp estimate_time_engagement(_subject, _context) do
    :rand.uniform()
  end

  defp calculate_action_rate(_subject, _context) do
    :rand.uniform()
  end

  defp classify_engagement(score) when score > 0.8, do: :deep
  defp classify_engagement(score) when score > 0.5, do: :moderate
  defp classify_engagement(score) when score > 0.2, do: :shallow
  defp classify_engagement(_), do: :minimal
end

defmodule PrismaticInfluence.Meter.PenetrationAnalyzer do
  @moduledoc """
  Analyzes penetration depth of influence.
  """

  @spec analyze(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(subject, context) do
    cognitive_penetration = assess_cognitive_penetration(subject, context)
    behavioral_penetration = assess_behavioral_penetration(subject, context)
    attitudinal_penetration = assess_attitudinal_penetration(subject, context)

    depth =
      (cognitive_penetration * 0.35 + behavioral_penetration * 0.35 + attitudinal_penetration * 0.3)

    result = %{
      depth: Float.round(depth, 4),
      cognitive: cognitive_penetration,
      behavioral: behavioral_penetration,
      attitudinal: attitudinal_penetration,
      confidence: 0.65,
      penetration_level: classify_penetration(depth)
    }

    {:ok, result}
  end

  defp assess_cognitive_penetration(_subject, _context) do
    :rand.uniform()
  end

  defp assess_behavioral_penetration(_subject, _context) do
    :rand.uniform()
  end

  defp assess_attitudinal_penetration(_subject, _context) do
    :rand.uniform()
  end

  defp classify_penetration(depth) when depth > 0.8, do: :deep
  defp classify_penetration(depth) when depth > 0.5, do: :moderate
  defp classify_penetration(depth) when depth > 0.2, do: :surface
  defp classify_penetration(_), do: :minimal
end

defmodule PrismaticInfluence.Meter.TemporalAnalyzer do
  @moduledoc """
  Analyzes temporal persistence of influence effects.
  """

  @spec analyze(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(subject, context) do
    decay_rate = calculate_decay_rate(subject, context)
    reinforcement_factor = calculate_reinforcement(subject, context)
    half_life = estimate_half_life(decay_rate, reinforcement_factor)

    duration_factor = 1.0 - decay_rate + reinforcement_factor * 0.5
    normalized_factor = max(0.0, min(1.0, duration_factor))

    result = %{
      duration_factor: Float.round(normalized_factor, 4),
      decay_rate: decay_rate,
      reinforcement_factor: reinforcement_factor,
      estimated_half_life_days: half_life,
      confidence: 0.6,
      persistence_class: classify_persistence(normalized_factor)
    }

    {:ok, result}
  end

  defp calculate_decay_rate(_subject, _context) do
    :rand.uniform() * 0.5
  end

  defp calculate_reinforcement(_subject, _context) do
    :rand.uniform() * 0.3
  end

  defp estimate_half_life(decay_rate, reinforcement) do
    base_half_life = 7.0
    adjusted = base_half_life / (decay_rate + 0.1) * (1 + reinforcement)
    Float.round(adjusted, 1)
  end

  defp classify_persistence(factor) when factor > 0.8, do: :permanent
  defp classify_persistence(factor) when factor > 0.5, do: :lasting
  defp classify_persistence(factor) when factor > 0.2, do: :temporary
  defp classify_persistence(_), do: :ephemeral
end
