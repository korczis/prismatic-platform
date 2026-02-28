defmodule PrismaticPerformance.ResourceCleaner do
  @moduledoc """
  Automated resource cleanup GenServer.

  Performs periodic cleanup of system resources to maintain optimal performance.
  """

  use GenServer
  require Logger

  # Clean resources every 5 minutes
  @cleanup_interval 300_000

  defmodule State do
    @moduledoc false
    defstruct [
      :timer_ref,
      :last_cleanup,
      :cleanup_count,
      :total_memory_cleaned
    ]
  end

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Force immediate cleanup.
  """
  def cleanup_now do
    GenServer.cast(__MODULE__, :cleanup_now)
  end

  @doc """
  Get cleanup statistics.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Start cleanup after 1 minute to allow system to stabilize
    timer_ref = Process.send_after(self(), :perform_cleanup, 60_000)

    state = %State{
      timer_ref: timer_ref,
      last_cleanup: nil,
      cleanup_count: 0,
      total_memory_cleaned: 0
    }

    Logger.info("Resource cleaner started with interval #{@cleanup_interval}ms")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      last_cleanup: state.last_cleanup,
      cleanup_count: state.cleanup_count,
      total_memory_cleaned: state.total_memory_cleaned,
      next_cleanup: calculate_next_cleanup()
    }
    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:cleanup_now, state) do
    new_state = perform_cleanup_cycle(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:perform_cleanup, state) do
    new_state = perform_cleanup_cycle(state)

    # Schedule next cleanup
    timer_ref = Process.send_after(self(), :perform_cleanup, @cleanup_interval)

    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp perform_cleanup_cycle(state) do
    start_time = System.monotonic_time(:millisecond)
    before_memory = get_current_memory()

    Logger.debug("Starting resource cleanup cycle")

    # Perform cleanup tasks
    cleanup_results = PrismaticPerformance.cleanup_resources()

    after_memory = get_current_memory()
    end_time = System.monotonic_time(:millisecond)

    duration = end_time - start_time
    memory_cleaned = max(before_memory - after_memory, 0)

    # Log cleanup results
    log_cleanup_results(cleanup_results, duration, memory_cleaned)

    %{state |
      last_cleanup: DateTime.utc_now(),
      cleanup_count: state.cleanup_count + 1,
      total_memory_cleaned: state.total_memory_cleaned + memory_cleaned
    }
  end

  defp get_current_memory do
    :erlang.memory(:total)
  end

  defp calculate_next_cleanup do
    DateTime.utc_now()
    |> DateTime.add(@cleanup_interval, :millisecond)
  end

  defp log_cleanup_results(results, duration, memory_cleaned) do
    successful_tasks = Enum.count(results.results, fn {_task, result} ->
      result == :success
    end)

    failed_tasks = Enum.count(results.results, fn {_task, result} ->
      match?({:error, _}, result)
    end)

    Logger.info("""
    Resource cleanup completed:
      Duration: #{duration}ms
      Memory cleaned: #{format_bytes(memory_cleaned)}
      Successful tasks: #{successful_tasks}
      Failed tasks: #{failed_tasks}
    """)

    # Log any failures
    Enum.each(results.results, fn {task, result} ->
      case result do
        {:error, reason} ->
          Logger.warning("Cleanup task #{task} failed: #{inspect(reason)}")
        _ -> :ok
      end
    end)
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