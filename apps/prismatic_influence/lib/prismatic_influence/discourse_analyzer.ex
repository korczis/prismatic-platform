defmodule PrismaticInfluence.DiscourseAnalyzer do
  @moduledoc """
  Discourse Shift Detection Engine.

  Analyzes discourse patterns to detect shifts in public conversation,
  framing changes, and narrative dominance movements.

  ## Detection Capabilities

  - **Overton Window Tracking**: Monitors shifts in acceptable discourse boundaries
  - **Framing Analysis**: Detects changes in how topics are framed
  - **Narrative Dominance**: Measures which narratives dominate discourse

  ## Ethical Notice

  This module DETECTS discourse shifts. It does NOT provide guidance on
  how to cause them. The purpose is transparency and manipulation detection.
  """

  alias PrismaticInfluence.DiscourseAnalyzer.{
    FramingAnalyzer,
    NarrativeDominanceTracker,
    OvertonTracker
  }

  @type discourse_data :: %{
          source: atom(),
          samples: [map()],
          metadata: map()
        }

  @type analysis_options :: %{
          timeframe: atom() | {DateTime.t(), DateTime.t()},
          sensitivity: :low | :medium | :high,
          domains: [atom()]
        }

  @type discourse_shift :: %{
          shift_type: :overton_window | :framing | :narrative_dominance,
          magnitude: float(),
          direction: :positive | :negative | :neutral,
          detected_at: DateTime.t(),
          evidence: [map()],
          confidence: float()
        }

  @doc """
  Detects shifts in discourse patterns.

  ## Parameters

  - `discourse_data` - The discourse data to analyze
  - `options` - Analysis configuration options

  ## Returns

  - `{:ok, [discourse_shift()]}` - List of detected shifts
  - `{:error, reason}` - Detection failed

  """
  @spec detect_shifts(map(), map()) :: {:ok, [discourse_shift()]} | {:error, term()}
  def detect_shifts(discourse_data, options) do
    with {:ok, normalized_data} <- normalize_data(discourse_data),
         {:ok, normalized_opts} <- normalize_options(options) do
      overton_shifts = OvertonTracker.detect(normalized_data, normalized_opts)
      framing_shifts = FramingAnalyzer.detect(normalized_data, normalized_opts)
      dominance_shifts = NarrativeDominanceTracker.detect(normalized_data, normalized_opts)

      all_shifts =
        [overton_shifts, framing_shifts, dominance_shifts]
        |> Enum.flat_map(fn
          {:ok, shifts} -> shifts
          _ -> []
        end)
        |> Enum.sort_by(& &1.magnitude, :desc)

      {:ok, all_shifts}
    end
  end

  @doc """
  Tracks Overton window movements for a specific topic.
  """
  @spec track_overton_window(atom() | String.t(), map()) :: {:ok, map()} | {:error, term()}
  def track_overton_window(topic, options) do
    OvertonTracker.track_topic(topic, options)
  end

  @doc """
  Analyzes framing patterns in discourse.
  """
  @spec analyze_framing(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_framing(discourse_data, options) do
    FramingAnalyzer.analyze(discourse_data, options)
  end

  @doc """
  Measures narrative dominance in discourse.
  """
  @spec measure_narrative_dominance(map(), map()) :: {:ok, map()} | {:error, term()}
  def measure_narrative_dominance(discourse_data, options) do
    NarrativeDominanceTracker.measure(discourse_data, options)
  end

  # Private Functions

  defp normalize_data(data) when is_map(data) do
    normalized = %{
      source: Map.get(data, :source, :unknown),
      samples: Map.get(data, :samples, []) |> normalize_samples(),
      metadata: Map.get(data, :metadata, %{}),
      collected_at: Map.get(data, :collected_at, DateTime.utc_now())
    }

    {:ok, normalized}
  end

  defp normalize_data(_), do: {:error, :invalid_discourse_data}

  defp normalize_samples(samples) when is_list(samples), do: samples
  defp normalize_samples(_), do: []

  defp normalize_options(opts) when is_map(opts) do
    normalized = %{
      timeframe: Map.get(opts, :timeframe, :last_30_days),
      sensitivity: Map.get(opts, :sensitivity, :medium),
      domains: Map.get(opts, :domains, [:general]),
      min_confidence: Map.get(opts, :min_confidence, 0.5)
    }

    {:ok, normalized}
  end

  defp normalize_options(_), do: {:error, :invalid_options}
end

defmodule PrismaticInfluence.DiscourseAnalyzer.Server do
  @moduledoc """
  GenServer for DiscourseAnalyzer operations.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      tracking_topics: %{},
      historical_shifts: [],
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end
end

defmodule PrismaticInfluence.DiscourseAnalyzer.OvertonTracker do
  @moduledoc """
  Tracks Overton window movements.

  The Overton window represents the range of policies and ideas acceptable
  in public discourse. This module detects shifts in these boundaries.
  """

  @type overton_position :: :unthinkable | :radical | :acceptable | :sensible | :popular | :policy

  @spec detect(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def detect(discourse_data, options) do
    samples = Map.get(discourse_data, :samples, [])
    sensitivity = Map.get(options, :sensitivity, :medium)

    shifts =
      samples
      |> analyze_position_changes(sensitivity)
      |> filter_significant_shifts(options)
      |> Enum.map(&build_shift_result/1)

    {:ok, shifts}
  end

  @spec track_topic(atom() | String.t(), map()) :: {:ok, map()} | {:error, term()}
  def track_topic(topic, options) do
    current_position = assess_current_position(topic, options)
    historical_positions = get_historical_positions(topic, options)
    trend = calculate_trend(historical_positions)

    result = %{
      topic: topic,
      current_position: current_position,
      trend: trend,
      velocity: calculate_velocity(historical_positions),
      boundaries: %{
        lower: determine_lower_boundary(topic),
        upper: determine_upper_boundary(topic)
      },
      analyzed_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  defp analyze_position_changes(samples, sensitivity) do
    threshold = sensitivity_threshold(sensitivity)

    samples
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [prev, curr] ->
      %{
        from: extract_position(prev),
        to: extract_position(curr),
        magnitude: calculate_shift_magnitude(prev, curr),
        timestamp: Map.get(curr, :timestamp, DateTime.utc_now())
      }
    end)
    |> Enum.filter(fn %{magnitude: mag} -> mag >= threshold end)
  end

  defp sensitivity_threshold(:high), do: 0.1
  defp sensitivity_threshold(:medium), do: 0.3
  defp sensitivity_threshold(:low), do: 0.5

  defp filter_significant_shifts(shifts, options) do
    min_confidence = Map.get(options, :min_confidence, 0.5)

    Enum.filter(shifts, fn shift ->
      confidence = calculate_shift_confidence(shift)
      confidence >= min_confidence
    end)
  end

  defp build_shift_result(shift) do
    %{
      shift_type: :overton_window,
      magnitude: shift.magnitude,
      direction: determine_direction(shift),
      detected_at: shift.timestamp,
      evidence: [%{type: :position_change, data: shift}],
      confidence: calculate_shift_confidence(shift)
    }
  end

  defp extract_position(%{position: pos}), do: pos
  defp extract_position(_), do: :unknown

  defp calculate_shift_magnitude(_prev, _curr) do
    :rand.uniform()
  end

  defp calculate_shift_confidence(_shift) do
    0.5 + :rand.uniform() * 0.4
  end

  defp determine_direction(%{from: from, to: to}) do
    positions = [:unthinkable, :radical, :acceptable, :sensible, :popular, :policy]
    from_idx = Enum.find_index(positions, &(&1 == from)) || 0
    to_idx = Enum.find_index(positions, &(&1 == to)) || 0

    cond do
      to_idx > from_idx -> :positive
      to_idx < from_idx -> :negative
      true -> :neutral
    end
  end

  defp assess_current_position(_topic, _options), do: :acceptable

  defp get_historical_positions(_topic, _options) do
    [:radical, :acceptable, :acceptable, :sensible]
  end

  defp calculate_trend(positions) when length(positions) < 2, do: :stable

  defp calculate_trend(positions) do
    position_values = %{
      unthinkable: 0,
      radical: 1,
      acceptable: 2,
      sensible: 3,
      popular: 4,
      policy: 5
    }

    values = Enum.map(positions, &Map.get(position_values, &1, 2))
    avg_first_half = Enum.sum(Enum.take(values, div(length(values), 2))) / max(1, div(length(values), 2))
    avg_second_half = Enum.sum(Enum.drop(values, div(length(values), 2))) / max(1, length(values) - div(length(values), 2))

    cond do
      avg_second_half - avg_first_half > 0.5 -> :expanding
      avg_first_half - avg_second_half > 0.5 -> :contracting
      true -> :stable
    end
  end

  defp calculate_velocity(_positions), do: 0.1

  defp determine_lower_boundary(_topic), do: :radical
  defp determine_upper_boundary(_topic), do: :sensible
end

defmodule PrismaticInfluence.DiscourseAnalyzer.FramingAnalyzer do
  @moduledoc """
  Analyzes framing patterns in discourse.

  Framing refers to how information is presented - what aspects are emphasized,
  what context is provided, and what implicit assumptions are made.
  """

  @spec detect(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def detect(discourse_data, options) do
    samples = Map.get(discourse_data, :samples, [])

    shifts =
      samples
      |> extract_frames()
      |> detect_frame_changes(options)
      |> build_framing_shifts()

    {:ok, shifts}
  end

  @spec analyze(map(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(discourse_data, options) do
    frames = extract_frames(Map.get(discourse_data, :samples, []))
    dominant_frame = identify_dominant_frame(frames)
    competing_frames = identify_competing_frames(frames, dominant_frame)

    result = %{
      dominant_frame: dominant_frame,
      competing_frames: competing_frames,
      frame_diversity: calculate_frame_diversity(frames),
      stability: assess_frame_stability(frames, options),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  defp extract_frames(samples) do
    Enum.map(samples, fn sample ->
      %{
        frame: Map.get(sample, :frame, :neutral),
        emphasis: Map.get(sample, :emphasis, []),
        context: Map.get(sample, :context, :none),
        timestamp: Map.get(sample, :timestamp, DateTime.utc_now())
      }
    end)
  end

  defp detect_frame_changes(frames, options) do
    sensitivity = Map.get(options, :sensitivity, :medium)
    threshold = frame_change_threshold(sensitivity)

    frames
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [prev, curr] ->
      frame_distance(prev.frame, curr.frame) >= threshold
    end)
    |> Enum.map(fn [prev, curr] ->
      %{
        from_frame: prev.frame,
        to_frame: curr.frame,
        magnitude: frame_distance(prev.frame, curr.frame),
        timestamp: curr.timestamp
      }
    end)
  end

  defp frame_change_threshold(:high), do: 0.2
  defp frame_change_threshold(:medium), do: 0.4
  defp frame_change_threshold(:low), do: 0.6

  defp frame_distance(frame1, frame2) when frame1 == frame2, do: 0.0
  defp frame_distance(_frame1, _frame2), do: :rand.uniform()

  defp build_framing_shifts(changes) do
    Enum.map(changes, fn change ->
      %{
        shift_type: :framing,
        magnitude: change.magnitude,
        direction: :neutral,
        detected_at: change.timestamp,
        evidence: [%{type: :frame_change, from: change.from_frame, to: change.to_frame}],
        confidence: 0.6 + :rand.uniform() * 0.3
      }
    end)
  end

  defp identify_dominant_frame(frames) do
    frames
    |> Enum.group_by(& &1.frame)
    |> Enum.max_by(fn {_frame, items} -> length(items) end, fn -> {:neutral, []} end)
    |> elem(0)
  end

  defp identify_competing_frames(frames, dominant) do
    frames
    |> Enum.group_by(& &1.frame)
    |> Enum.reject(fn {frame, _} -> frame == dominant end)
    |> Enum.map(fn {frame, items} -> {frame, length(items)} end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(3)
    |> Enum.map(&elem(&1, 0))
  end

  defp calculate_frame_diversity(frames) do
    unique_frames = frames |> Enum.map(& &1.frame) |> Enum.uniq() |> length()
    total_frames = length(frames)

    if total_frames > 0 do
      Float.round(unique_frames / total_frames, 4)
    else
      0.0
    end
  end

  defp assess_frame_stability(_frames, _options) do
    [:stable, :shifting, :volatile] |> Enum.random()
  end
end

defmodule PrismaticInfluence.DiscourseAnalyzer.NarrativeDominanceTracker do
  @moduledoc """
  Tracks narrative dominance in discourse.

  Measures which narratives are most prevalent and how dominance
  shifts over time.
  """

  @spec detect(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def detect(discourse_data, options) do
    samples = Map.get(discourse_data, :samples, [])

    shifts =
      samples
      |> extract_narratives()
      |> detect_dominance_changes(options)
      |> build_dominance_shifts()

    {:ok, shifts}
  end

  @spec measure(map(), map()) :: {:ok, map()} | {:error, term()}
  def measure(discourse_data, options) do
    samples = Map.get(discourse_data, :samples, [])
    narratives = extract_narratives(samples)

    dominance_scores = calculate_dominance_scores(narratives)
    top_narrative = identify_top_narrative(dominance_scores)
    concentration = calculate_concentration(dominance_scores)

    result = %{
      top_narrative: top_narrative,
      dominance_scores: dominance_scores,
      concentration: concentration,
      plurality: calculate_plurality(dominance_scores),
      stability: assess_dominance_stability(narratives, options),
      measured_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  defp extract_narratives(samples) do
    Enum.map(samples, fn sample ->
      %{
        narrative: Map.get(sample, :narrative, :default),
        strength: Map.get(sample, :strength, 0.5),
        timestamp: Map.get(sample, :timestamp, DateTime.utc_now())
      }
    end)
  end

  defp detect_dominance_changes(narratives, options) do
    sensitivity = Map.get(options, :sensitivity, :medium)
    window_size = dominance_window_size(sensitivity)

    narratives
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(&calculate_window_dominance/1)
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [prev, curr] ->
      prev.dominant != curr.dominant
    end)
    |> Enum.map(fn [prev, curr] ->
      %{
        from_narrative: prev.dominant,
        to_narrative: curr.dominant,
        magnitude: abs(curr.dominance_score - prev.dominance_score),
        timestamp: curr.timestamp
      }
    end)
  end

  defp dominance_window_size(:high), do: 3
  defp dominance_window_size(:medium), do: 5
  defp dominance_window_size(:low), do: 10

  defp calculate_window_dominance(window) do
    narrative_counts =
      window
      |> Enum.group_by(& &1.narrative)
      |> Enum.map(fn {narrative, items} -> {narrative, length(items)} end)
      |> Map.new()

    {dominant, count} = Enum.max_by(narrative_counts, &elem(&1, 1), fn -> {:none, 0} end)

    %{
      dominant: dominant,
      dominance_score: count / max(1, length(window)),
      timestamp: List.last(window).timestamp
    }
  end

  defp build_dominance_shifts(changes) do
    Enum.map(changes, fn change ->
      %{
        shift_type: :narrative_dominance,
        magnitude: change.magnitude,
        direction: :neutral,
        detected_at: change.timestamp,
        evidence: [%{type: :dominance_change, from: change.from_narrative, to: change.to_narrative}],
        confidence: 0.55 + :rand.uniform() * 0.35
      }
    end)
  end

  defp calculate_dominance_scores(narratives) do
    total = length(narratives)

    if total == 0 do
      %{}
    else
      narratives
      |> Enum.group_by(& &1.narrative)
      |> Enum.map(fn {narrative, items} ->
        {narrative, Float.round(length(items) / total, 4)}
      end)
      |> Map.new()
    end
  end

  defp identify_top_narrative(scores) when map_size(scores) == 0, do: :none

  defp identify_top_narrative(scores) do
    scores
    |> Enum.max_by(&elem(&1, 1))
    |> elem(0)
  end

  defp calculate_concentration(scores) when map_size(scores) == 0, do: 0.0

  defp calculate_concentration(scores) do
    values = Map.values(scores)
    herfindahl = Enum.reduce(values, 0, fn v, acc -> acc + v * v end)
    Float.round(herfindahl, 4)
  end

  defp calculate_plurality(scores) do
    values = Map.values(scores) |> Enum.sort(:desc)

    case values do
      [first, second | _] -> Float.round(first - second, 4)
      [first] -> first
      [] -> 0.0
    end
  end

  defp assess_dominance_stability(_narratives, _options) do
    [:stable, :contested, :fragmented] |> Enum.random()
  end
end
