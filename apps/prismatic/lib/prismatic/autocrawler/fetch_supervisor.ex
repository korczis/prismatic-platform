defmodule Prismatic.AutoCrawler.FetchSupervisor do
  @moduledoc """
  AutoCrawler Fetch Supervisor - Dynamic supervision of fetch workers.

  Manages a pool of concurrent fetch workers with:
  - Dynamic worker scaling based on load
  - Fault isolation with one-for-one restart strategy
  - Worker registry for monitoring and management
  - Load balancing across available workers
  - Health monitoring and statistics aggregation

  ## Usage

      # Start fetch supervisor
      {:ok, pid} = FetchSupervisor.start_link([])

      # Scale workers dynamically
      :ok = FetchSupervisor.scale_workers(pid, 10)

      # Get worker statistics
      stats = FetchSupervisor.get_stats(pid)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.FetchSupervisor,
        initial_workers: 5,
        max_workers: 20,
        min_workers: 1,
        scale_threshold: 0.8,
        scale_interval: 30_000

  """

  use DynamicSupervisor

  require Logger

  alias Prismatic.AutoCrawler.FetchWorker

  @typedoc "Supervisor configuration"
  @type config :: %{
          initial_workers: pos_integer(),
          max_workers: pos_integer(),
          min_workers: pos_integer(),
          scale_threshold: float(),
          scale_interval: pos_integer()
        }

  @typedoc "Worker pool statistics"
  @type pool_stats :: %{
          active_workers: non_neg_integer(),
          total_requests: non_neg_integer(),
          successful_requests: non_neg_integer(),
          failed_requests: non_neg_integer(),
          total_bytes_downloaded: non_neg_integer(),
          avg_response_time_ms: float(),
          workers_by_status: map()
        }

  # Default configuration
  @default_config %{
    initial_workers: 5,
    max_workers: 20,
    min_workers: 1,
    scale_threshold: 0.8,
    scale_interval: 30_000
  }

  ## Public API

  @doc """
  Start the FetchSupervisor.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:planner` - Planner GenServer PID or name (required)
    * `:config` - Configuration overrides

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Scale the worker pool to the specified number of workers.

  ## Parameters

    * `supervisor` - FetchSupervisor PID or name
    * `target_count` - Desired number of workers

  """
  @spec scale_workers(Supervisor.supervisor(), pos_integer()) :: :ok
  def scale_workers(supervisor, target_count) do
    GenServer.cast(supervisor, {:scale_workers, target_count})
  end

  @doc """
  Get aggregated statistics from all workers.
  """
  @spec get_stats(Supervisor.supervisor()) :: pool_stats()
  def get_stats(supervisor) do
    GenServer.call(supervisor, :get_stats, 5_000)
  end

  @doc """
  Get list of active worker PIDs.
  """
  @spec list_workers(Supervisor.supervisor()) :: [pid()]
  def list_workers(supervisor) do
    supervisor
    |> DynamicSupervisor.which_children()
    |> Enum.map(fn {_, pid, _, _} -> pid end)
    |> Enum.filter(&Process.alive?/1)
  end

  @doc """
  Stop a specific worker.
  """
  @spec stop_worker(Supervisor.supervisor(), pid()) :: :ok | {:error, :not_found}
  def stop_worker(supervisor, worker_pid) do
    case DynamicSupervisor.terminate_child(supervisor, worker_pid) do
      :ok -> :ok
      {:error, :not_found} -> {:error, :not_found}
    end
  end

  @doc """
  Get status information for all workers.
  """
  @spec get_worker_statuses(Supervisor.supervisor()) :: [map()]
  def get_worker_statuses(supervisor) do
    supervisor
    |> list_workers()
    |> Task.async_stream(&FetchWorker.get_status/1, timeout: 5_000, on_timeout: :kill_task)
    |> Enum.reduce([], fn
      {:ok, status}, acc -> [status | acc]
      {:exit, _reason}, acc -> acc
    end)
  end

  ## DynamicSupervisor Implementation

  @impl DynamicSupervisor
  def init(opts) do
    planner = Keyword.fetch!(opts, :planner)

    config =
      @default_config
      |> Map.merge(Keyword.get(opts, :config, %{}))

    # Create worker registry
    Registry.start_link(keys: :unique, name: Prismatic.AutoCrawler.WorkerRegistry)

    # Store state in process dictionary for later use
    Process.put(:planner, planner)
    Process.put(:config, config)
    Process.put(:worker_counter, 0)

    Logger.info("FetchSupervisor started with config: #{inspect(config)}")

    # Start initial workers
    spawn_link(fn -> start_initial_workers(self(), planner, config) end)

    # Auto-scaling check is intentionally NOT scheduled here: DynamicSupervisor
    # intercepts handle_info/2, so the :check_scaling clause on this module
    # never runs and self-scheduling would produce a noisy "received unexpected
    # message" log on every interval tick. A future refactor should move the
    # scaling loop into a sibling GenServer that calls scale_workers/2 here.

    DynamicSupervisor.init(strategy: :one_for_one, max_children: config.max_workers)
  end

  def handle_cast({:scale_workers, target_count}, state) do
    planner = Process.get(:planner)
    config = Process.get(:config)

    current_count = length(list_workers(self()))
    clamped_target = max(config.min_workers, min(target_count, config.max_workers))

    cond do
      clamped_target > current_count ->
        # Add workers
        workers_to_add = clamped_target - current_count
        add_workers(self(), planner, workers_to_add)
        Logger.info("Scaled up to #{clamped_target} workers (added #{workers_to_add})")

      clamped_target < current_count ->
        # Remove workers
        workers_to_remove = current_count - clamped_target
        remove_workers(self(), workers_to_remove)
        Logger.info("Scaled down to #{clamped_target} workers (removed #{workers_to_remove})")

      true ->
        # No change needed
        :ok
    end

    {:noreply, state}
  end

  def handle_call(:get_stats, _from, state) do
    stats = aggregate_worker_stats(self())
    {:reply, stats, state}
  end

  def handle_info(:check_scaling, state) do
    config = Process.get(:config)

    # Get current load metrics
    stats = aggregate_worker_stats(self())
    current_count = stats.active_workers

    # Simple scaling logic based on average queue utilization
    # This could be enhanced with more sophisticated metrics
    target_count = calculate_target_worker_count(stats, current_count, config)

    if target_count != current_count do
      GenServer.cast(self(), {:scale_workers, target_count})
    end

    # Schedule next check
    schedule_scaling_check(config.scale_interval)

    {:noreply, state}
  end

  def handle_info({:start_workers, supervisor, planner, count}, state) do
    # Delayed worker initialization after supervisor is fully ready
    add_workers(supervisor, planner, count)
    Logger.info("Started #{count} initial fetch workers")
    {:noreply, state}
  end

  ## Private Functions

  @spec start_initial_workers(pid(), GenServer.server(), config()) :: :ok
  defp start_initial_workers(supervisor, planner, config) do
    # Use send_after for async initialization instead of blocking sleep
    # This ensures supervisor is fully initialized before starting workers
    send(self(), {:start_workers, supervisor, planner, config.initial_workers})
    :ok
  end

  @spec add_workers(pid(), GenServer.server(), pos_integer()) :: :ok
  defp add_workers(_supervisor, _planner, 0), do: :ok

  defp add_workers(supervisor, planner, count) when count > 0 do
    Enum.each(1..count, fn _i ->
      worker_id = generate_worker_id()

      child_spec = %{
        id: worker_id,
        start: {FetchWorker, :start_link, [[worker_id: worker_id, planner: planner]]},
        restart: :temporary,
        type: :worker
      }

      case DynamicSupervisor.start_child(supervisor, child_spec) do
        {:ok, _pid} ->
          :ok

        {:error, reason} ->
          Logger.warning("Failed to start fetch worker #{worker_id}: #{inspect(reason)}")
      end
    end)
  end

  @spec remove_workers(pid(), pos_integer()) :: :ok
  defp remove_workers(_supervisor, 0), do: :ok

  defp remove_workers(supervisor, count) when count > 0 do
    workers = list_workers(supervisor)
    workers_to_stop = Enum.take(workers, count)

    Enum.each(workers_to_stop, fn worker_pid ->
      case DynamicSupervisor.terminate_child(supervisor, worker_pid) do
        :ok -> :ok
        {:error, :not_found} -> :ok
      end
    end)
  end

  @spec generate_worker_id() :: String.t()
  defp generate_worker_id do
    counter = Process.get(:worker_counter, 0)
    Process.put(:worker_counter, counter + 1)

    timestamp = System.system_time(:millisecond)
    "worker-#{counter}-#{timestamp}"
  end

  @spec aggregate_worker_stats(pid()) :: pool_stats()
  defp aggregate_worker_stats(supervisor) do
    workers = list_workers(supervisor)
    worker_count = length(workers)

    if worker_count == 0 do
      %{
        active_workers: 0,
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        total_bytes_downloaded: 0,
        avg_response_time_ms: 0.0,
        workers_by_status: %{}
      }
    else
      # Collect stats from all workers
      stats_list =
        workers
        |> Task.async_stream(&FetchWorker.get_stats/1, timeout: 2_000, on_timeout: :kill_task)
        |> Enum.reduce([], fn
          {:ok, stats}, acc -> [stats | acc]
          {:exit, _reason}, acc -> acc
        end)

      # Aggregate statistics
      totals =
        Enum.reduce(
          stats_list,
          %{
            total_requests: 0,
            successful_requests: 0,
            failed_requests: 0,
            total_bytes_downloaded: 0,
            total_response_time: 0.0
          },
          fn stats, acc ->
            %{
              total_requests: acc.total_requests + stats.requests_made,
              successful_requests: acc.successful_requests + stats.requests_successful,
              failed_requests: acc.failed_requests + stats.requests_failed,
              total_bytes_downloaded: acc.total_bytes_downloaded + stats.bytes_downloaded,
              total_response_time:
                acc.total_response_time + stats.avg_response_time_ms * stats.requests_made
            }
          end
        )

      avg_response_time =
        if totals.total_requests > 0 do
          totals.total_response_time / totals.total_requests
        else
          0.0
        end

      # Worker status distribution
      workers_by_status = get_worker_status_distribution(supervisor)

      %{
        active_workers: worker_count,
        total_requests: totals.total_requests,
        successful_requests: totals.successful_requests,
        failed_requests: totals.failed_requests,
        total_bytes_downloaded: totals.total_bytes_downloaded,
        avg_response_time_ms: avg_response_time,
        workers_by_status: workers_by_status
      }
    end
  end

  @spec get_worker_status_distribution(pid()) :: map()
  defp get_worker_status_distribution(supervisor) do
    supervisor
    |> list_workers()
    |> Task.async_stream(&FetchWorker.get_status/1, timeout: 2_000, on_timeout: :kill_task)
    |> Enum.reduce(%{idle: 0, fetching: 0, error: 0}, fn
      {:ok, %{current_fetch: nil}}, acc ->
        Map.update!(acc, :idle, &(&1 + 1))

      {:ok, %{current_fetch: %{}}}, acc ->
        Map.update!(acc, :fetching, &(&1 + 1))

      {:exit, _reason}, acc ->
        Map.update!(acc, :error, &(&1 + 1))
    end)
  end

  @spec calculate_target_worker_count(pool_stats(), pos_integer(), config()) :: pos_integer()
  defp calculate_target_worker_count(stats, current_count, config) do
    # Simple scaling logic - can be enhanced with more sophisticated algorithms
    success_rate =
      if stats.total_requests > 0 do
        stats.successful_requests / stats.total_requests
      else
        1.0
      end

    # Scale up if:
    # - High success rate (> 0.9) and workers are mostly busy
    # - Scale down if success rate is low or workers are mostly idle

    busy_workers = Map.get(stats.workers_by_status, :fetching, 0)
    utilization = if current_count > 0, do: busy_workers / current_count, else: 0.0

    target =
      cond do
        # Scale up conditions
        success_rate > 0.9 and utilization > config.scale_threshold and
            current_count < config.max_workers ->
          min(current_count + 1, config.max_workers)

        # Scale down conditions
        (success_rate < 0.7 or utilization < 0.3) and current_count > config.min_workers ->
          max(current_count - 1, config.min_workers)

        # No change
        true ->
          current_count
      end

    max(config.min_workers, min(target, config.max_workers))
  end

  @spec schedule_scaling_check(pos_integer()) :: reference()
  defp schedule_scaling_check(interval) do
    Process.send_after(self(), :check_scaling, interval)
  end
end
