defmodule PrismaticSignals.StreamWorker do
  @moduledoc """
  GenServer that manages sliding window signal processing for a single context.

  Each StreamWorker maintains:
  - Ring buffers for multiple signal channels
  - Periodic DWT computation and weak signal detection
  - Integration with PrismaticBifurcation.Wavelet subsystem
  - Turbulence monitoring for decision gating

  ## State Management

  - Per-channel circular buffers (fixed size sliding windows)
  - Latest weak signals cache
  - Current turbulence measure
  - Processing statistics

  ## Processing Pipeline

  1. Ingest samples into channel buffers
  2. Trigger DWT analysis every N samples or on timer
  3. Extract features and detect weak signals
  4. Compute turbulence measures
  5. Store results for querying
  """

  use GenServer

  alias PrismaticSignals.{Types, Features}
  alias PrismaticBifurcation.Wavelet.{DWT, WeakSignals}

  require Logger

  @typedoc "Internal state of the stream worker"
  @type state :: %{
          context_id: Types.context_id(),
          config: Types.config(),
          channels: %{Types.channel_id() => CircularBuffer.t()},
          weak_signals: [Types.weak_signal()],
          turbulence: Types.turbulence() | nil,
          last_computation: DateTime.t() | nil,
          sample_count: non_neg_integer(),
          statistics: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start a StreamWorker for the given context with configuration.
  """
  @spec start_link(Types.context_id(), Types.config()) :: GenServer.on_start()
  def start_link(context_id, config) do
    GenServer.start_link(__MODULE__, {context_id, config},
      name: {:via, Registry, {PrismaticSignals.ContextRegistry, context_id}}
    )
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init({context_id, config}) do
    # Schedule periodic computation
    if config.compute_interval_ms > 0 do
      Process.send_after(self(), :periodic_compute, config.compute_interval_ms)
    end

    state = %{
      context_id: context_id,
      config: config,
      channels: %{},
      weak_signals: [],
      turbulence: nil,
      last_computation: nil,
      sample_count: 0,
      statistics: %{
        samples_processed: 0,
        computations_performed: 0,
        last_error: nil
      }
    }

    Logger.info("StreamWorker started for context: #{context_id}")
    {:ok, state}
  end

  @impl true
  def handle_cast({:ingest_sample, sample}, state) do
    # Add sample to appropriate channel buffer
    channels = ensure_channel_buffer(state.channels, sample.channel_id, state.config)
    updated_channels = add_sample_to_buffer(channels, sample)

    # Increment sample count
    new_sample_count = state.sample_count + 1

    # Check if we should trigger computation
    should_compute = should_trigger_computation?(new_sample_count, state.config)

    new_state =
      state
      |> Map.put(:channels, updated_channels)
      |> Map.put(:sample_count, new_sample_count)
      |> update_in([:statistics, :samples_processed], &(&1 + 1))

    if should_compute do
      # Trigger async computation
      Task.Supervisor.start_child(PrismaticSignals.TaskSupervisor, fn ->
        send(self(), :compute_features)
      end)
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_weak_signals, opts}, _from, state) do
    filtered_signals = filter_weak_signals(state.weak_signals, opts)
    {:reply, filtered_signals, state}
  end

  @impl true
  def handle_call(:get_turbulence, _from, state) do
    {:reply, state.turbulence, state}
  end

  @impl true
  def handle_call(:get_snapshot, _from, state) do
    snapshot = %{
      context_id: state.context_id,
      channels: extract_channel_samples(state.channels),
      weak_signals: state.weak_signals,
      turbulence: state.turbulence,
      statistics: state.statistics,
      captured_at: DateTime.utc_now()
    }

    {:reply, snapshot, state}
  end

  @impl true
  def handle_info(:periodic_compute, state) do
    # Schedule next computation
    Process.send_after(self(), :periodic_compute, state.config.compute_interval_ms)

    # Trigger computation
    send(self(), :compute_features)

    {:noreply, state}
  end

  @impl true
  def handle_info(:compute_features, state) do
    try do
      new_state = perform_computation(state)
      {:noreply, new_state}
    rescue
      e ->
        Logger.error("StreamWorker computation failed: #{inspect(e)}")

        error_state =
          state
          |> put_in([:statistics, :last_error], inspect(e))

        {:noreply, error_state}
    end
  end

  # ============================================================================
  # Private Functions - Buffer Management
  # ============================================================================

  defp ensure_channel_buffer(channels, channel_id, config) do
    case Map.get(channels, channel_id) do
      nil ->
        buffer = CircularBuffer.new(config.window_size)
        Map.put(channels, channel_id, buffer)

      _ ->
        channels
    end
  end

  defp add_sample_to_buffer(channels, sample) do
    channel_id = sample.channel_id
    buffer = Map.get(channels, channel_id)

    # Convert sample to simple tuple for storage
    sample_tuple = {sample.timestamp, sample.value}
    updated_buffer = CircularBuffer.insert(buffer, sample_tuple)

    Map.put(channels, channel_id, updated_buffer)
  end

  defp should_trigger_computation?(sample_count, config) do
    rem(sample_count, config.compute_every_n) == 0
  end

  # ============================================================================
  # Private Functions - Feature Computation
  # ============================================================================

  defp perform_computation(state) do
    Logger.debug("Performing DWT computation for context: #{state.context_id}")

    # Extract signals from buffers
    channel_signals = extract_channel_signals(state.channels)

    # Skip computation if no sufficient data
    if Enum.empty?(channel_signals) or insufficient_data?(channel_signals, state.config) do
      state
    else
      # Perform DWT analysis and feature extraction
      {weak_signals, turbulence} = analyze_signals(channel_signals, state.config)

      state
      |> Map.put(:weak_signals, weak_signals)
      |> Map.put(:turbulence, turbulence)
      |> Map.put(:last_computation, DateTime.utc_now())
      |> update_in([:statistics, :computations_performed], &(&1 + 1))
    end
  end

  defp extract_channel_signals(channels) do
    channels
    |> Enum.map(fn {channel_id, buffer} ->
      samples = CircularBuffer.to_list(buffer)

      if length(samples) > 0 do
        # Sort by timestamp and extract values
        sorted_samples = Enum.sort_by(samples, fn {ts, _val} -> ts end)
        values = Enum.map(sorted_samples, fn {_ts, val} -> val end)

        {channel_id, values}
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Map.new()
  end

  defp insufficient_data?(channel_signals, config) do
    min_length = div(config.window_size, 4)  # Need at least 25% of window filled

    channel_signals
    |> Enum.all?(fn {_channel, signal} -> length(signal) < min_length end)
  end

  defp analyze_signals(channel_signals, config) do
    _weak_signals = []
    _turbulence_components = %{}

    # Process each channel
    {all_weak_signals, all_turbulence} =
      Enum.reduce(channel_signals, {[], %{}}, fn {channel_id, signal}, {acc_signals, acc_turb} ->
        # Resample to fixed intervals if needed
        resampled_signal = resample_signal(signal)

        # Perform DWT decomposition
        case DWT.decompose(resampled_signal, config.wavelet, config.levels) do
          {:ok, decomposition} ->
            # Extract weak signals using existing infrastructure
            weak_signal_result = WeakSignals.analyze(decomposition,
              channel_id: channel_id,
              threshold_percentile: config.peak_threshold_percentile,
              persistence_window: config.persistence_window
            )

            # Extract turbulence components
            turbulence = Features.compute_turbulence(decomposition)

            {
              acc_signals ++ extract_weak_signals_from_result(weak_signal_result, channel_id),
              Map.put(acc_turb, channel_id, turbulence)
            }

          {:error, reason} ->
            Logger.warning("DWT decomposition failed for channel #{channel_id}: #{inspect(reason)}")
            {acc_signals, acc_turb}
        end
      end)

    # Aggregate turbulence across channels
    aggregated_turbulence = aggregate_turbulence(all_turbulence)

    {all_weak_signals, aggregated_turbulence}
  end

  defp resample_signal(signal) when length(signal) < 32 do
    # Pad short signals with zeros or interpolate
    padding = List.duplicate(0.0, 32 - length(signal))
    signal ++ padding
  end

  defp resample_signal(signal) do
    # For now, just take the signal as-is
    # Could implement proper resampling here
    signal
  end

  defp extract_weak_signals_from_result(result, channel_id) do
    # Convert WeakSignals.analyze result to our weak signal format
    # This depends on the actual interface of the existing weak signals module
    case result do
      {:ok, analysis} when is_map(analysis) ->
        # Extract relevant information and convert to our format
        [
          %{
            context_id: :unknown,  # Will be filled by caller
            channel_id: channel_id,
            t0: 0,  # Would need proper timestamp mapping
            t1: 0,
            scales: Map.get(analysis, :significant_scales, []),
            strength: Map.get(analysis, :overall_strength, 0.0),
            evidence: %{
              peaks: Map.get(analysis, :peak_count, 0),
              persistence: Map.get(analysis, :persistence, 0.0),
              consensus: Map.get(analysis, :consensus_score, 0.0),
              scale_band: {1, 5},
              entropy: Map.get(analysis, :entropy, 0.0)
            },
            detected_at: DateTime.utc_now()
          }
        ]

      _ ->
        []
    end
  end

  defp aggregate_turbulence(channel_turbulences) when map_size(channel_turbulences) == 0 do
    nil
  end

  defp aggregate_turbulence(channel_turbulences) do
    # Compute overall turbulence from all channels
    values = Map.values(channel_turbulences)

    avg_value = values |> Enum.map(& &1.value) |> Enum.sum() |> Kernel./(length(values))

    level =
      cond do
        avg_value < 0.3 -> :low
        avg_value < 0.6 -> :medium
        avg_value < 0.8 -> :high
        true -> :critical
      end

    %{
      value: avg_value,
      level: level,
      components: %{
        detail_energy: avg_value,
        entropy: avg_value,
        variance: avg_value,
        flip_rate: 0.0
      },
      computed_at: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Private Functions - Query Support
  # ============================================================================

  defp filter_weak_signals(signals, opts) do
    signals
    |> filter_by_time(Keyword.get(opts, :since))
    |> filter_by_strength(Keyword.get(opts, :min_strength, 0.0))
    |> filter_by_channels(Keyword.get(opts, :channels))
    |> Enum.take(Keyword.get(opts, :limit, 50))
  end

  defp filter_by_time(signals, nil), do: signals

  defp filter_by_time(signals, since_time) do
    Enum.filter(signals, fn signal ->
      DateTime.compare(signal.detected_at, since_time) != :lt
    end)
  end

  defp filter_by_strength(signals, min_strength) do
    Enum.filter(signals, fn signal -> signal.strength >= min_strength end)
  end

  defp filter_by_channels(signals, nil), do: signals

  defp filter_by_channels(signals, allowed_channels) do
    Enum.filter(signals, fn signal -> signal.channel_id in allowed_channels end)
  end

  defp extract_channel_samples(channels) do
    channels
    |> Enum.map(fn {channel_id, buffer} ->
      samples =
        buffer
        |> CircularBuffer.to_list()
        |> Enum.map(fn {ts, val} ->
          %{
            channel_id: channel_id,
            timestamp: ts,
            value: val,
            metadata: %{}
          }
        end)

      {channel_id, samples}
    end)
    |> Map.new()
  end
end
