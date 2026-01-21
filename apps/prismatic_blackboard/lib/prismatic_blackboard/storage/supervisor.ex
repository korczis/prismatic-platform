defmodule PrismaticBlackboard.Storage.Supervisor do
  @moduledoc """
  Storage Supervisor for Blackboard System.

  Manages the supervision of storage-related processes:
  - Memory GenServer instances (the core biological memory system)
  - Performance metrics tracking (ETS-based counters)

  This supervisor ensures proper lifecycle management and fault tolerance
  for all storage components.
  """
  use Supervisor

  require Logger

  @default_memory_name :prismatic_blackboard_memory
  @metrics_table :prismatic_blackboard_metrics

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    # Initialize metrics tracking table
    init_metrics_table()

    children = [
      # Default Memory instance for the system
      {PrismaticBlackboard.Memory,
       Keyword.merge([name: @default_memory_name], Keyword.get(opts, :memory_opts, []))}
    ]

    Logger.info(
      "PrismaticBlackboard.Storage.Supervisor starting with #{length(children)} children"
    )

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Get the default memory process name.
  """
  @spec default_memory_name() :: atom()
  def default_memory_name, do: @default_memory_name

  @doc """
  Get the default memory process PID if running.
  """
  @spec default_memory() :: pid() | nil
  def default_memory do
    GenServer.whereis(@default_memory_name)
  end

  @doc """
  Record an operation for performance metrics.
  """
  @spec record_operation(atom(), non_neg_integer()) :: :ok
  def record_operation(operation_type, duration_us) do
    try do
      :ets.update_counter(@metrics_table, :total_operations, 1, {:total_operations, 0})

      :ets.update_counter(
        @metrics_table,
        {:operation, operation_type},
        1,
        {{:operation, operation_type}, 0}
      )

      :ets.update_counter(
        @metrics_table,
        :total_duration_us,
        duration_us,
        {:total_duration_us, 0}
      )

      :ok
    rescue
      ArgumentError -> :ok
    end
  end

  @doc """
  Get performance metrics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    try do
      total_ops = get_counter(:total_operations)
      total_duration = get_counter(:total_duration_us)
      start_time = get_start_time()

      uptime_seconds = DateTime.diff(DateTime.utc_now(), start_time, :second)
      ops_per_second = if uptime_seconds > 0, do: total_ops / uptime_seconds, else: 0.0
      avg_response_time_ms = if total_ops > 0, do: total_duration / total_ops / 1000.0, else: 0.0

      %{
        uptime_seconds: uptime_seconds,
        total_operations: total_ops,
        operations_per_second: Float.round(ops_per_second, 2),
        avg_response_time_ms: Float.round(avg_response_time_ms, 3)
      }
    rescue
      _ ->
        %{
          uptime_seconds: 0,
          total_operations: 0,
          operations_per_second: 0.0,
          avg_response_time_ms: 0.0
        }
    end
  end

  @doc """
  Graceful shutdown of storage components.
  """
  @spec graceful_shutdown() :: :ok
  def graceful_shutdown do
    Logger.info("PrismaticBlackboard.Storage.Supervisor: Initiating graceful shutdown")

    # Allow Memory processes to complete pending operations
    case default_memory() do
      nil ->
        :ok

      pid ->
        try do
          # Trigger a final breathing cycle to persist any pending data
          PrismaticBlackboard.Memory.trigger_breathing_cycle(pid)
        rescue
          _ -> :ok
        end
    end

    :ok
  end

  # Private functions

  defp init_metrics_table do
    if :ets.whereis(@metrics_table) == :undefined do
      :ets.new(@metrics_table, [:named_table, :public, :set, write_concurrency: true])
      :ets.insert(@metrics_table, {:start_time, DateTime.utc_now()})
    end
  rescue
    ArgumentError -> :ok
  end

  defp get_counter(key) do
    case :ets.lookup(@metrics_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  rescue
    _ -> 0
  end

  defp get_start_time do
    case :ets.lookup(@metrics_table, :start_time) do
      [{:start_time, time}] -> time
      [] -> DateTime.utc_now()
    end
  rescue
    _ -> DateTime.utc_now()
  end
end
