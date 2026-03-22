# TACH:EXEMPT - GenServer with runtime state, threshold-only change
defmodule PrismaticPerformance.Monitor do
  @moduledoc """
  Performance monitoring GenServer.

  Continuously monitors system performance metrics and triggers
  optimizations when thresholds are exceeded.
  """

  use GenServer
  require Logger

  # Check performance every 30 seconds
  @check_interval 30_000

  # Memory pressure threshold (800MB)
  @memory_pressure_threshold 838_860_800

  # Process count warning threshold
  @process_warning_threshold 10_000

  defmodule State do
    @moduledoc false
    defstruct [
      :timer_ref,
      :last_check,
      :metrics_history,
      :optimization_count,
      :alerts_sent
    ]
  end

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current performance metrics.
  """
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Get performance history.
  """
  def get_history do
    GenServer.call(__MODULE__, :get_history)
  end

  @doc """
  Force a performance check.
  """
  def check_now do
    GenServer.cast(__MODULE__, :check_now)
  end

  @doc """
  Reset optimization counters.
  """
  def reset_counters do
    GenServer.cast(__MODULE__, :reset_counters)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Start monitoring immediately
    timer_ref = Process.send_after(self(), :check_performance, 5_000)

    state = %State{
      timer_ref: timer_ref,
      last_check: DateTime.utc_now(),
      metrics_history: [],
      optimization_count: 0,
      alerts_sent: []
    }

    Logger.info("Performance monitor started with interval #{@check_interval}ms")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    current_metrics = PrismaticPerformance.get_metrics()
    {:reply, current_metrics, state}
  end

  @impl true
  def handle_call(:get_history, _from, state) do
    {:reply, state.metrics_history, state}
  end

  @impl true
  def handle_cast(:check_now, state) do
    new_state = perform_check(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:reset_counters, state) do
    new_state = %{state |
      optimization_count: 0,
      alerts_sent: []
    }
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:check_performance, state) do
    new_state = perform_check(state)

    # Schedule next check
    timer_ref = Process.send_after(self(), :check_performance, @check_interval)

    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp perform_check(state) do
    current_time = DateTime.utc_now()
    metrics = PrismaticPerformance.get_metrics()

    # Update history (keep last 50 entries)
    new_history = [metrics | state.metrics_history]
                 |> Enum.take(50)

    # Check for issues and trigger optimizations
    {new_optimization_count, new_alerts} = check_and_respond(metrics, state)

    # Log performance summary
    log_performance_summary(metrics)

    %{state |
      last_check: current_time,
      metrics_history: new_history,
      optimization_count: new_optimization_count,
      alerts_sent: new_alerts
    }
  end

  defp check_and_respond(metrics, state) do
    optimization_count = state.optimization_count
    alerts_sent = state.alerts_sent

    {optimization_count, alerts_sent} =
      check_memory_pressure(metrics, optimization_count, alerts_sent)

    {optimization_count, alerts_sent} =
      check_process_count(metrics, optimization_count, alerts_sent)

    {optimization_count, alerts_sent} =
      check_ets_usage(metrics, optimization_count, alerts_sent)

    {optimization_count, alerts_sent}
  end

  defp check_memory_pressure(metrics, optimization_count, alerts_sent) do
    if metrics.memory.total > @memory_pressure_threshold do
      unless :memory_pressure in alerts_sent do
        Logger.warning("Memory pressure detected: #{format_bytes(metrics.memory.total)}")

        # Trigger automatic optimization
        Task.start(fn ->
          Logger.info("Triggering automatic memory optimization")
          PrismaticPerformance.auto_optimize()
        end)

        {optimization_count + 1, [:memory_pressure | alerts_sent]}
      else
        {optimization_count, alerts_sent}
      end
    else
      # Reset alert if memory is back to normal
      alerts_without_memory = List.delete(alerts_sent, :memory_pressure)
      {optimization_count, alerts_without_memory}
    end
  end

  defp check_process_count(metrics, optimization_count, alerts_sent) do
    if metrics.processes.count > @process_warning_threshold do
      unless :high_process_count in alerts_sent do
        Logger.warning("High process count: #{metrics.processes.count}/#{metrics.processes.limit}")

        {optimization_count, [:high_process_count | alerts_sent]}
      else
        {optimization_count, alerts_sent}
      end
    else
      alerts_without_process = List.delete(alerts_sent, :high_process_count)
      {optimization_count, alerts_without_process}
    end
  end

  defp check_ets_usage(metrics, optimization_count, alerts_sent) do
    # Check if ETS is using too much memory (> 100MB)
    if metrics.ets.total_memory > 104_857_600 do
      unless :high_ets_usage in alerts_sent do
        Logger.warning("High ETS memory usage: #{format_bytes(metrics.ets.total_memory)} across #{metrics.ets.count} tables")

        {optimization_count, [:high_ets_usage | alerts_sent]}
      else
        {optimization_count, alerts_sent}
      end
    else
      alerts_without_ets = List.delete(alerts_sent, :high_ets_usage)
      {optimization_count, alerts_without_ets}
    end
  end

  defp log_performance_summary(metrics) do
    memory_percentage = PrismaticPerformance.memory_pressure_level() * 100
    process_percentage = metrics.processes.usage_percentage

    Logger.debug("""
    Performance Summary:
      Memory: #{format_bytes(metrics.memory.total)} (#{Float.round(memory_percentage, 1)}% pressure)
      Processes: #{metrics.processes.count}/#{metrics.processes.limit} (#{Float.round(process_percentage, 1)}%)
      ETS Tables: #{metrics.ets.count} using #{format_bytes(metrics.ets.total_memory)}
    """)
  end

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "N/A"
end