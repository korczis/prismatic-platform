defmodule PrismaticPerformance.MemoryMonitor do
  @moduledoc """
  Specialized memory monitoring GenServer.

  Provides early warning system for memory pressure and automatic
  intervention when memory usage becomes critical.
  """

  use GenServer
  require Logger

  # Check memory every 10 seconds
  @check_interval 10_000

  # Memory thresholds in bytes
  @warning_threshold   500_000_000  # 500MB
  @critical_threshold  800_000_000  # 800MB
  @emergency_threshold 1_200_000_000 # 1.2GB

  defmodule State do
    @moduledoc false
    defstruct [
      :timer_ref,
      :current_level,
      :last_intervention,
      :intervention_count,
      :memory_samples
    ]
  end

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current memory status.
  """
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Force memory check.
  """
  def check_now do
    GenServer.cast(__MODULE__, :check_now)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Start monitoring immediately
    timer_ref = Process.send_after(self(), :check_memory, 1_000)

    state = %State{
      timer_ref: timer_ref,
      current_level: :normal,
      last_intervention: nil,
      intervention_count: 0,
      memory_samples: []
    }

    Logger.info("Memory monitor started")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    current_memory = get_current_memory()

    status = %{
      current_level: state.current_level,
      current_memory: current_memory,
      memory_threshold: get_threshold_for_level(state.current_level),
      last_intervention: state.last_intervention,
      intervention_count: state.intervention_count,
      trend: calculate_memory_trend(state.memory_samples)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:check_now, state) do
    new_state = perform_memory_check(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:check_memory, state) do
    new_state = perform_memory_check(state)

    # Schedule next check
    timer_ref = Process.send_after(self(), :check_memory, @check_interval)

    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp perform_memory_check(state) do
    current_memory = get_current_memory()
    new_level = determine_memory_level(current_memory)

    # Update memory samples (keep last 10 for trend analysis)
    new_samples = [current_memory | state.memory_samples]
                 |> Enum.take(10)

    # Handle level changes
    {new_intervention_count, new_last_intervention} =
      handle_level_change(state.current_level, new_level, state)

    %{state |
      current_level: new_level,
      memory_samples: new_samples,
      intervention_count: new_intervention_count,
      last_intervention: new_last_intervention
    }
  end

  defp get_current_memory do
    :erlang.memory(:total)
  end

  defp determine_memory_level(memory) do
    cond do
      memory >= @emergency_threshold -> :emergency
      memory >= @critical_threshold -> :critical
      memory >= @warning_threshold -> :warning
      true -> :normal
    end
  end

  defp get_threshold_for_level(level) do
    case level do
      :emergency -> @emergency_threshold
      :critical -> @critical_threshold
      :warning -> @warning_threshold
      :normal -> @warning_threshold
    end
  end

  defp handle_level_change(old_level, new_level, state) do
    if old_level != new_level do
      log_level_change(old_level, new_level)

      case new_level do
        :warning ->
          trigger_warning_actions(state)

        :critical ->
          trigger_critical_actions(state)

        :emergency ->
          trigger_emergency_actions(state)

        :normal ->
          log_normal_recovery()
          {state.intervention_count, state.last_intervention}
      end
    else
      {state.intervention_count, state.last_intervention}
    end
  end

  defp log_level_change(old_level, new_level) do
    current_memory = get_current_memory()

    Logger.warning("""
    Memory level changed: #{old_level} → #{new_level}
    Current memory: #{format_bytes(current_memory)}
    """)
  end

  defp trigger_warning_actions(state) do
    Logger.warning("Memory warning level reached - monitoring closely")
    {state.intervention_count, state.last_intervention}
  end

  defp trigger_critical_actions(state) do
    Logger.error("Critical memory level reached - triggering optimization")

    # Trigger immediate optimization
    Task.start(fn ->
      PrismaticPerformance.auto_optimize()
    end)

    {state.intervention_count + 1, DateTime.utc_now()}
  end

  defp trigger_emergency_actions(state) do
    Logger.error("EMERGENCY: Memory usage critical - aggressive cleanup")

    # Trigger aggressive cleanup
    Task.start(fn ->
      # Multiple rounds of GC
      for _ <- 1..3 do
        :erlang.garbage_collect()
        :timer.sleep(100)
      end

      # Force GC on all processes
      Process.list()
      |> Enum.each(fn pid ->
        try do
          :erlang.garbage_collect(pid)
        rescue
          _ -> :ok
        end
      end)

      Logger.info("Emergency memory cleanup completed")
    end)

    {state.intervention_count + 1, DateTime.utc_now()}
  end

  defp log_normal_recovery do
    Logger.info("Memory levels returned to normal")
  end

  defp calculate_memory_trend(samples) when length(samples) < 3 do
    :insufficient_data
  end

  defp calculate_memory_trend(samples) do
    # Calculate if memory is increasing, decreasing, or stable
    recent = Enum.take(samples, 3)
    [newest, middle, oldest] = recent

    cond do
      newest > middle and middle > oldest ->
        :increasing
      newest < middle and middle < oldest ->
        :decreasing
      true ->
        :stable
    end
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