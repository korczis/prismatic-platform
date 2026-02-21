defmodule PrismaticSignals.MetricsCollector do
  @moduledoc """
  Telemetry and metrics collection for PrismaticSignals.

  Tracks operational metrics such as:
  - Sample ingestion rates per context/channel
  - Computation performance
  - Weak signal detection rates
  - Turbulence levels
  - System health indicators

  Integrates with the platform's telemetry infrastructure.
  """

  use GenServer

  require Logger

  @typedoc "Metrics state"
  @type state :: %{
          sample_counts: %{Types.context_id() => %{Types.channel_id() => non_neg_integer()}},
          computation_times: [non_neg_integer()],
          weak_signal_counts: %{Types.context_id() => non_neg_integer()},
          turbulence_levels: %{Types.context_id() => atom()},
          start_time: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the metrics collector.
  """
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Increment sample count for a context/channel.
  """
  @spec increment_sample_count(Types.context_id(), Types.channel_id()) :: :ok
  def increment_sample_count(context_id, channel_id) do
    GenServer.cast(__MODULE__, {:increment_sample, context_id, channel_id})
  end

  @doc """
  Record computation time in microseconds.
  """
  @spec record_computation_time(non_neg_integer()) :: :ok
  def record_computation_time(time_us) do
    GenServer.cast(__MODULE__, {:record_computation_time, time_us})
  end

  @doc """
  Record weak signal detection.
  """
  @spec record_weak_signal(Types.context_id()) :: :ok
  def record_weak_signal(context_id) do
    GenServer.cast(__MODULE__, {:record_weak_signal, context_id})
  end

  @doc """
  Update turbulence level for a context.
  """
  @spec update_turbulence_level(Types.context_id(), atom()) :: :ok
  def update_turbulence_level(context_id, level) do
    GenServer.cast(__MODULE__, {:update_turbulence, context_id, level})
  end

  @doc """
  Get current metrics summary.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    # Emit telemetry events periodically
    Process.send_after(self(), :emit_telemetry, 5000)

    state = %{
      sample_counts: %{},
      computation_times: [],
      weak_signal_counts: %{},
      turbulence_levels: %{},
      start_time: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:increment_sample, context_id, channel_id}, state) do
    new_counts =
      state.sample_counts
      |> Map.put_new(context_id, %{})
      |> update_in([context_id], fn context_counts ->
        Map.update(context_counts, channel_id, 1, &(&1 + 1))
      end)

    new_state = %{state | sample_counts: new_counts}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_computation_time, time_us}, state) do
    # Keep only last 100 computation times
    new_times = [time_us | Enum.take(state.computation_times, 99)]
    new_state = %{state | computation_times: new_times}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_weak_signal, context_id}, state) do
    new_counts = Map.update(state.weak_signal_counts, context_id, 1, &(&1 + 1))
    new_state = %{state | weak_signal_counts: new_counts}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:update_turbulence, context_id, level}, state) do
    new_levels = Map.put(state.turbulence_levels, context_id, level)
    new_state = %{state | turbulence_levels: new_levels}
    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = compile_metrics(state)
    {:reply, metrics, state}
  end

  @impl true
  def handle_info(:emit_telemetry, state) do
    emit_telemetry_events(state)

    # Schedule next emission
    Process.send_after(self(), :emit_telemetry, 30_000)

    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp compile_metrics(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    total_samples =
      state.sample_counts
      |> Enum.flat_map(fn {_ctx, channels} -> Map.values(channels) end)
      |> Enum.sum()

    avg_computation_time =
      if length(state.computation_times) > 0 do
        Enum.sum(state.computation_times) / length(state.computation_times)
      else
        0.0
      end

    total_weak_signals = state.weak_signal_counts |> Map.values() |> Enum.sum()

    turbulence_distribution =
      state.turbulence_levels
      |> Map.values()
      |> Enum.reduce(%{low: 0, medium: 0, high: 0, critical: 0}, fn level, acc ->
        Map.update(acc, level, 1, &(&1 + 1))
      end)

    %{
      uptime_seconds: uptime_seconds,
      total_samples: total_samples,
      samples_per_second: if(uptime_seconds > 0, do: total_samples / uptime_seconds, else: 0.0),
      active_contexts: map_size(state.sample_counts),
      total_weak_signals: total_weak_signals,
      avg_computation_time_us: avg_computation_time,
      turbulence_distribution: turbulence_distribution,
      sample_counts_by_context: state.sample_counts,
      recent_computation_times: Enum.take(state.computation_times, 10)
    }
  end

  defp emit_telemetry_events(state) do
    metrics = compile_metrics(state)

    # Emit to platform telemetry
    :telemetry.execute(
      [:prismatic_signals, :metrics],
      %{
        sample_count: metrics.total_samples,
        weak_signal_count: metrics.total_weak_signals,
        active_contexts: metrics.active_contexts,
        avg_computation_time: metrics.avg_computation_time_us
      },
      %{
        turbulence_distribution: metrics.turbulence_distribution
      }
    )

    Logger.debug("Emitted PrismaticSignals telemetry: #{inspect(metrics)}")
  end
end
