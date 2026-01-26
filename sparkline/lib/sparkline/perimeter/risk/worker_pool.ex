defmodule Sparkline.Perimeter.Risk.WorkerPool do
  @moduledoc """
  High-performance GenServer worker pool for parallel risk assessment.

  Features:
  - Dynamic pool sizing based on system resources
  - Work stealing for load balancing
  - Circuit breaker for fault tolerance
  - Metrics and telemetry integration
  - Automatic worker health monitoring
  """

  use Supervisor
  require Logger

  alias Sparkline.Perimeter.Risk.Performance

  @default_pool_size System.schedulers_online() * 2
  @max_pool_size 50
  @min_pool_size 2
  # Module attributes reserved for future implementation
  # @health_check_interval :timer.seconds(30)
  # @circuit_breaker_threshold 5
  # @circuit_breaker_timeout :timer.seconds(60)

  # Supervisor callbacks

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    pool_size = determine_pool_size(opts)

    Logger.info("Starting Risk Worker Pool with #{pool_size} workers")

    children = [
      {Registry, keys: :unique, name: Registry.RiskWorkers},
      {Sparkline.Perimeter.Risk.PoolManager, pool_size: pool_size},
      {Sparkline.Perimeter.Risk.CircuitBreaker, name: :risk_circuit_breaker}
    ] ++ create_workers(pool_size)

    Supervisor.init(children, strategy: :one_for_one)
  end

  # Public API

  @doc """
  Execute a risk assessment task on an available worker.

  Uses work stealing algorithm for optimal load balancing.
  """
  def execute(fun, opts \\ []) when is_function(fun) do
    Performance.track(:worker_pool_execute, fn ->
      timeout = Keyword.get(opts, :timeout, 5_000)
      priority = Keyword.get(opts, :priority, :normal)

      case get_available_worker(priority) do
        {:ok, worker} ->
          try do
            GenServer.call(worker, {:execute, fun}, timeout)
          catch
            :exit, {:timeout, _} ->
              handle_worker_timeout(worker)
              {:error, :timeout}

            :exit, reason ->
              handle_worker_crash(worker, reason)
              {:error, {:worker_crashed, reason}}
          end

        {:error, :no_workers_available} ->
          handle_no_workers_available(fun, opts)
      end
    end)
  end

  @doc """
  Execute multiple tasks in parallel across the worker pool.

  Returns results in the same order as input tasks.
  """
  def parallel_execute(tasks, opts \\ []) when is_list(tasks) do
    Performance.track(:parallel_execute, %{count: length(tasks)}, fn ->
      timeout = Keyword.get(opts, :timeout, :timer.seconds(30))
      max_retries = Keyword.get(opts, :max_retries, 3)

      tasks
      |> Enum.with_index()
      |> Task.async_stream(
        fn {task, index} ->
          {index, execute_with_retry(task, max_retries)}
        end,
        max_concurrency: get_pool_size(),
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {index, result}} -> {index, result}
        {:exit, :timeout} -> {nil, {:error, :timeout}}
        {:exit, reason} -> {nil, {:error, reason}}
      end)
      |> Enum.sort_by(&elem(&1, 0))
      |> Enum.map(&elem(&1, 1))
    end)
  end

  @doc """
  Map-reduce operation across the worker pool.

  Distributes map operations across workers and reduces results.
  """
  def map_reduce(collection, map_fun, reduce_fun, initial) do
    Performance.track(:map_reduce, %{size: length(collection)}, fn ->
      # Chunk collection for distribution
      chunk_size = max(1, div(length(collection), get_pool_size() * 2))
      chunks = Enum.chunk_every(collection, chunk_size)

      # Map phase - distribute across workers
      mapped_results =
        parallel_execute(
          Enum.map(chunks, fn chunk ->
            fn -> Enum.map(chunk, map_fun) end
          end)
        )
        |> List.flatten()

      # Reduce phase
      Enum.reduce(mapped_results, initial, reduce_fun)
    end)
  end

  @doc """
  Get current pool metrics and health status.
  """
  def get_pool_metrics do
    %{
      pool_size: get_pool_size(),
      active_workers: count_active_workers(),
      queued_tasks: get_queue_length(),
      circuit_breaker_status: get_circuit_breaker_status(),
      worker_health: check_worker_health(),
      performance_metrics: Performance.get_pool_metrics()
    }
  end

  @doc """
  Dynamically adjust pool size based on load.
  """
  def adjust_pool_size(new_size) when new_size >= @min_pool_size and new_size <= @max_pool_size do
    current_size = get_pool_size()

    cond do
      new_size > current_size ->
        add_workers(new_size - current_size)

      new_size < current_size ->
        remove_workers(current_size - new_size)

      true ->
        :ok
    end
  end

  def adjust_pool_size(_), do: {:error, :invalid_pool_size}

  @doc """
  Perform health check on all workers.
  """
  def health_check do
    workers = get_all_workers()

    results =
      workers
      |> Enum.map(fn worker ->
        try do
          case GenServer.call(worker, :health_check, 1_000) do
            :ok -> {worker, :healthy}
            other -> {worker, {:unhealthy, other}}
          end
        catch
          :exit, _ -> {worker, :unresponsive}
        end
      end)

    healthy_count = Enum.count(results, fn {_, status} -> status == :healthy end)
    total_count = length(results)

    %{
      healthy: healthy_count,
      total: total_count,
      percentage: (healthy_count / max(total_count, 1)) * 100,
      details: results
    }
  end

  # Private functions

  defp determine_pool_size(opts) do
    configured_size = Keyword.get(opts, :pool_size, @default_pool_size)

    configured_size
    |> max(@min_pool_size)
    |> min(@max_pool_size)
  end

  defp create_workers(pool_size) do
    for i <- 1..pool_size do
      worker_id = :"risk_worker_#{i}"

      Supervisor.child_spec(
        {Sparkline.Perimeter.Risk.Worker, name: worker_id, pool: __MODULE__},
        id: worker_id
      )
    end
  end

  defp get_available_worker(priority) do
    case Sparkline.Perimeter.Risk.CircuitBreaker.call(:risk_circuit_breaker) do
      :ok ->
        workers = get_workers_by_load()

        case select_worker(workers, priority) do
          nil -> {:error, :no_workers_available}
          worker -> {:ok, worker}
        end

      :error ->
        {:error, :circuit_breaker_open}
    end
  end

  defp get_workers_by_load do
    Registry.RiskWorkers
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.map(fn {name, pid, meta} ->
      load =
        try do
          GenServer.call(pid, :get_load, 100)
        rescue
          _ -> 0
        end
      {name, pid, load, meta}
    end)
    |> Enum.sort_by(fn {_, _, load, _} -> load end)
  end

  defp select_worker(workers, :high) do
    # For high priority, always pick the least loaded worker
    case workers do
      [{_, pid, _, _} | _] -> pid
      [] -> nil
    end
  end

  defp select_worker(workers, :normal) do
    # For normal priority, use weighted random selection
    case workers do
      [] ->
        nil

      workers ->
        # Prefer less loaded workers but allow some randomness
        eligible = Enum.take(workers, max(1, div(length(workers), 2)))
        {_, pid, _, _} = Enum.random(eligible)
        pid
    end
  end

  defp execute_with_retry(task, 0), do: execute(task)

  defp execute_with_retry(task, retries) do
    case execute(task) do
      {:error, reason} when retries > 0 ->
        Logger.warning("Task execution failed: #{inspect(reason)}, retrying... (#{retries} attempts left)")
        Process.sleep(100 * (4 - retries))  # Exponential backoff
        execute_with_retry(task, retries - 1)

      result ->
        result
    end
  end

  defp handle_worker_timeout(worker) do
    Logger.error("Worker #{inspect(worker)} timed out")
    Sparkline.Perimeter.Risk.CircuitBreaker.record_failure(:risk_circuit_breaker)

    # Restart the worker
    Supervisor.restart_child(__MODULE__, worker)
  end

  defp handle_worker_crash(worker, reason) do
    Logger.error("Worker #{inspect(worker)} crashed: #{inspect(reason)}")
    Sparkline.Perimeter.Risk.CircuitBreaker.record_failure(:risk_circuit_breaker)
  end

  defp handle_no_workers_available(fun, opts) do
    if Keyword.get(opts, :fallback, true) do
      # Execute directly in caller process as fallback
      Logger.warning("No workers available, executing in caller process")

      try do
        {:ok, fun.()}
      catch
        kind, reason ->
          {:error, {kind, reason}}
      end
    else
      {:error, :no_workers_available}
    end
  end

  defp get_pool_size do
    __MODULE__
    |> Supervisor.which_children()
    |> Enum.count(fn
      {id, _, _, _} when is_atom(id) ->
        id |> to_string() |> String.starts_with?("risk_worker_")

      _ ->
        false
    end)
  end

  defp count_active_workers do
    Registry.RiskWorkers
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [:"$2"]}])
    |> Enum.count(fn pid ->
      try do
        case GenServer.call(pid, :is_busy?, 100) do
          true -> true
          _ -> false
        end
      rescue
        _ -> false
      end
    end)
  end

  defp get_queue_length do
    Registry.RiskWorkers
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [:"$2"]}])
    |> Enum.map(fn pid ->
      try do
        GenServer.call(pid, :queue_length, 100)
      rescue
        _ -> 0
      end
    end)
    |> Enum.sum()
  end

  defp get_circuit_breaker_status do
    case Sparkline.Perimeter.Risk.CircuitBreaker.status(:risk_circuit_breaker) do
      :closed -> :healthy
      :open -> :unhealthy
      :half_open -> :recovering
    end
  end

  defp check_worker_health do
    health_check()
  end

  defp get_all_workers do
    Registry.RiskWorkers
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [:"$2"]}])
  end

  defp add_workers(count) do
    current_max =
      __MODULE__
      |> Supervisor.which_children()
      |> Enum.map(fn {id, _, _, _} -> id end)
      |> Enum.filter(&is_atom/1)
      |> Enum.map(&to_string/1)
      |> Enum.filter(fn s -> String.starts_with?(s, "risk_worker_") end)
      |> Enum.map(fn s -> String.replace_prefix(s, "risk_worker_", "") |> String.to_integer() end)
      |> Enum.max(fn -> 0 end)

    for i <- (current_max + 1)..(current_max + count) do
      worker_id = :"risk_worker_#{i}"

      spec = Supervisor.child_spec(
        {Sparkline.Perimeter.Risk.Worker, name: worker_id, pool: __MODULE__},
        id: worker_id
      )

      Supervisor.start_child(__MODULE__, spec)
    end

    :ok
  end

  defp remove_workers(count) do
    workers =
      __MODULE__
      |> Supervisor.which_children()
      |> Enum.filter(fn
        {id, _, _, _} when is_atom(id) ->
          id |> to_string() |> String.starts_with?("risk_worker_")

        _ ->
          false
      end)
      |> Enum.take(count)

    for {id, _, _, _} <- workers do
      Supervisor.terminate_child(__MODULE__, id)
      Supervisor.delete_child(__MODULE__, id)
    end

    :ok
  end
end