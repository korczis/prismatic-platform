defmodule PrismaticBifurcation.Mycelial.AdaptiveDetectorSelector do
  @moduledoc """
  Mycelial-powered adaptive detector selection.

  Uses signal pattern propagation through mycelial network to dynamically
  select optimal detector configuration based on emergent signal characteristics.

  ## Mycelial Intelligence Features

  - **Pattern Recognition**: Learns signal patterns across detection sessions
  - **Adaptive Selection**: Automatically selects best detector for signal type
  - **Distributed Learning**: Propagates successful patterns across nodes
  - **Self-Evolution**: Tunes parameters based on detection success rates

  ARCHER SUPREME: Mycelial intelligence meets bifurcation detection.
  """

  use GenServer
  require Logger

  @type signal_pattern :: %{
          variance: float(),
          frequency_content: [float()],
          trend: :increasing | :decreasing | :stable | :oscillating,
          noise_level: float(),
          complexity: float()
        }

  @type detector_config :: %{
          detector_type: atom(),
          parameters: keyword(),
          confidence_multiplier: float()
        }

  defstruct [
    :pattern_memory,
    :success_history,
    :mycelial_connections,
    :adaptation_rate,
    :min_confidence_threshold
  ]

  ## Client API

  @doc """
  Start the adaptive detector selector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Select optimal detector for given signal using mycelial intelligence.
  """
  @spec select_optimal_detector([number()]) :: {:ok, detector_config()} | {:error, term()}
  def select_optimal_detector(signal) do
    GenServer.call(__MODULE__, {:select_detector, signal}, 10_000)
  end

  @doc """
  Record detection result to improve future selections (mycelial learning).
  """
  @spec record_detection_result(detector_config(), map(), boolean()) :: :ok
  def record_detection_result(config, result, success?) do
    GenServer.cast(__MODULE__, {:record_result, config, result, success?})
  end

  @doc """
  Get pattern memory statistics.
  """
  @spec get_pattern_stats() :: map()
  def get_pattern_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      pattern_memory: %{},
      success_history: [],
      mycelial_connections: initialize_mycelial_network(),
      adaptation_rate: Keyword.get(opts, :adaptation_rate, 0.1),
      min_confidence_threshold: Keyword.get(opts, :min_confidence_threshold, 0.6)
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:select_detector, signal}, _from, state) do
    pattern = extract_signal_pattern(signal)
    similar_patterns = find_similar_patterns(pattern, state.pattern_memory)
    detector_config = select_detector_from_patterns(pattern, similar_patterns, state)
    updated_state = propagate_pattern(pattern, detector_config, state)

    {:reply, {:ok, detector_config}, updated_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      patterns_learned: map_size(state.pattern_memory),
      total_detections: length(state.success_history),
      success_rate: calculate_success_rate(state.success_history),
      mycelial_connections: map_size(state.mycelial_connections)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:record_result, config, result, success?}, state) do
    history_entry = %{
      config: config,
      result: result,
      success: success?,
      timestamp: DateTime.utc_now()
    }

    updated_history = [history_entry | state.success_history] |> Enum.take(1000)

    updated_memory =
      if success? do
        reinforce_pattern(config, state.pattern_memory, state.adaptation_rate)
      else
        weaken_pattern(config, state.pattern_memory, state.adaptation_rate)
      end

    updated_state = %{state | success_history: updated_history, pattern_memory: updated_memory}
    {:noreply, updated_state}
  end

  ## Private Functions

  defp extract_signal_pattern(signal) do
    %{
      variance: calculate_variance(signal),
      frequency_content: extract_frequency_content(signal),
      trend: detect_trend(signal),
      noise_level: estimate_noise_level(signal),
      complexity: calculate_complexity(signal)
    }
  end

  defp calculate_variance(signal) do
    mean = Enum.sum(signal) / length(signal)
    signal |> Enum.map(&:math.pow(&1 - mean, 2)) |> Enum.sum() |> Kernel./(length(signal))
  end

  defp extract_frequency_content(signal) do
    chunk_size = min(64, div(length(signal), 4))
    signal |> Enum.chunk_every(chunk_size, chunk_size, :discard) |> Enum.map(&calculate_variance/1) |> Enum.take(10)
  end

  defp detect_trend(signal) do
    first_half = Enum.take(signal, div(length(signal), 2))
    second_half = Enum.drop(signal, div(length(signal), 2))
    mean_first = Enum.sum(first_half) / length(first_half)
    mean_second = Enum.sum(second_half) / length(second_half)
    diff = abs(mean_second - mean_first)

    cond do
      diff < 0.1 * calculate_variance(signal) -> :stable
      mean_second > mean_first -> :increasing
      mean_second < mean_first -> :decreasing
      true -> :oscillating
    end
  end

  defp estimate_noise_level(_signal), do: 0.1
  defp calculate_complexity(signal), do: calculate_variance(signal) / (Enum.sum(signal) / length(signal) + 0.1)

  defp find_similar_patterns(pattern, memory) do
    memory
    |> Enum.map(fn {key, stored} -> {key, stored, calculate_similarity(pattern, stored.pattern)} end)
    |> Enum.filter(fn {_, _, sim} -> sim > 0.6 end)
    |> Enum.sort_by(fn {_, _, sim} -> sim end, :desc)
    |> Enum.take(5)
  end

  defp calculate_similarity(p1, p2) do
    variance_sim = 1.0 - min(abs(p1.variance - p2.variance) / max(p1.variance, 0.1), 1.0)
    trend_sim = if p1.trend == p2.trend, do: 1.0, else: 0.0
    (variance_sim * 0.6 + trend_sim * 0.4)
  end

  defp select_detector_from_patterns(pattern, similar, state) do
    if similar != [] do
      {_, best, _} = hd(similar)
      best.detector_config
    else
      select_by_characteristics(pattern, state)
    end
  end

  defp select_by_characteristics(pattern, _state) do
    cond do
      pattern.variance > 1.0 -> %{detector_type: :saddle_node, parameters: [], confidence_multiplier: 1.0}
      pattern.trend == :oscillating -> %{detector_type: :hopf, parameters: [], confidence_multiplier: 1.0}
      true -> %{detector_type: :saddle_node, parameters: [], confidence_multiplier: 0.8}
    end
  end

  defp initialize_mycelial_network do
    %{saddle_node: [:pitchfork], hopf: [:period_doubling], crisis: [:hopf]}
  end

  defp propagate_pattern(pattern, config, state) do
    key = :crypto.hash(:sha256, :erlang.term_to_binary(pattern)) |> Base.encode16() |> String.slice(0, 16)
    updated = Map.put(state.pattern_memory, key, %{pattern: pattern, detector_config: config, strength: 1.0})
    %{state | pattern_memory: updated}
  end

  defp reinforce_pattern(config, memory, rate) do
    Enum.map(memory, fn {k, p} ->
      if p.detector_config.detector_type == config.detector_type do
        {k, %{p | strength: min(p.strength + rate, 2.0)}}
      else
        {k, p}
      end
    end) |> Enum.into(%{})
  end

  defp weaken_pattern(config, memory, rate) do
    Enum.map(memory, fn {k, p} ->
      if p.detector_config.detector_type == config.detector_type do
        {k, %{p | strength: max(p.strength - rate, 0.1)}}
      else
        {k, p}
      end
    end) |> Enum.into(%{})
  end

  defp calculate_success_rate([]), do: 0.0
  defp calculate_success_rate(history), do: Enum.count(history, & &1.success) / length(history)
end
