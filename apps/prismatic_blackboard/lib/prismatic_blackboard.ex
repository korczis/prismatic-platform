defmodule PrismaticBlackboard do
  @moduledoc """
  Prismatic Blackboard - Biological Memory Architecture System.

  A sophisticated memory system inspired by biological neural networks, providing
  multi-tier memory storage, advanced querying, and production-grade reliability.

  ## Core Concepts

  ### Biological Memory Architecture
  - **Hot Memory**: Frequently accessed, high-speed ETS storage
  - **Warm Memory**: Moderately accessed, balanced performance
  - **Cold Memory**: Infrequently accessed, optimized for space
  - **Pattern Memory**: Extracted patterns and relationships
  - **Statistical Memory**: Aggregated metrics and trends

  ### Advanced Features
  - MongoDB/Elasticsearch-inspired query language
  - Circuit breaker protection and exponential backoff
  - Comprehensive telemetry and monitoring
  - Production error handling and graceful degradation
  - Real-time coordination and synchronization

  ## Usage Examples

      # Start a blackboard instance
      {:ok, pid} = PrismaticBlackboard.start_link(name: :my_blackboard)

      # Store memory frames
      frame = %{
        id: "frame-1",
        type: "investigation",
        content: %{entity: "target.com", findings: ["active", "responsive"]},
        metadata: %{priority: "high", source: "osint"}
      }
      :ok = PrismaticBlackboard.put(pid, frame)

      # Query with advanced language
      import PrismaticBlackboard.Query.Builder

      query = new()
      |> where(:type, "investigation")
      |> where(:priority, :gte, "high")
      |> memory_tier(:hot)
      |> within_hours(24)
      |> limit(50)

      {:ok, results} = PrismaticBlackboard.query(pid, query)

      # Check system health
      health = PrismaticBlackboard.health(pid)
      # %{status: :healthy, memory_usage: ..., query_performance: ...}

  ## Architecture

  The Blackboard follows the Streamlined Architecture pattern with clear separation:

  - **Core API**: This module - public interface
  - **Storage Layer**: Memory management and persistence
  - **Query System**: Advanced query processing
  - **Production Features**: Error handling, monitoring, health checks

  ## Configuration

      config :prismatic_blackboard,
        memory_tiers: [:hot, :warm, :cold, :pattern, :stats],
        memory_limits: %{
          hot: 100_000,      # max frames in hot memory
          warm: 500_000,     # max frames in warm memory
          cold: 2_000_000    # max frames in cold memory
        },
        breathing_cycle_ms: 30_000,  # memory tier transitions
        health_check_interval_ms: 5_000,
        circuit_breaker: %{
          failure_threshold: 5,
          recovery_time_ms: 30_000
        }

  """

  alias PrismaticBlackboard.{HealthCheck, Memory, ProductionErrorHandling, Query, Telemetry}

  @type blackboard_pid :: pid() | atom()
  @type memory_frame :: map()
  @type query_builder :: Query.Builder.t()
  @type health_status :: :healthy | :degraded | :unhealthy

  @type start_options :: [
          name: atom(),
          memory_config: map(),
          telemetry_enabled: boolean(),
          circuit_breaker_config: map()
        ]

  @spec start_link(start_options()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Memory.start_link(opts)
  end

  @doc """
  Returns a child specification for starting under a supervisor.

  ## Examples

      iex> spec = PrismaticBlackboard.child_spec([])
      iex> spec.type
      :worker

      iex> spec = PrismaticBlackboard.child_spec(name: :my_blackboard)
      iex> spec.id
      :my_blackboard

  """
  @spec child_spec(list()) :: term()
  def child_spec(opts) do
    %{
      id: Keyword.get(opts, :name, __MODULE__),
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 5000
    }
  end

  @spec put(blackboard_pid(), memory_frame()) :: :ok | {:error, term()}
  def put(blackboard, frame) do
    with_circuit_protection(blackboard, :put, fn ->
      Memory.put(blackboard, frame)
    end)
  end

  @spec get(blackboard_pid(), String.t()) :: {:ok, memory_frame()} | {:error, term()}
  def get(blackboard, frame_id) do
    with_circuit_protection(blackboard, :get, fn ->
      Memory.get(blackboard, frame_id)
    end)
  end

  @doc """
  Query the blackboard using advanced query language.

  ## Parameters
  - `blackboard` - Blackboard PID or name
  - `query` - QueryBuilder instance or compiled query
  - `opts` - Query options

  ## Returns
  - `{:ok, query_result}` - Query executed successfully
  - `{:error, reason}` - Query failed

  ## Examples

      import PrismaticBlackboard.Query.Builder

      query = new()
      |> where(:type, "investigation")
      |> where(:priority, :in, ["high", "critical"])
      |> memory_tier(:hot)
      |> order_by(:created_at, :desc)
      |> limit(100)

      {:ok, results} = PrismaticBlackboard.query(blackboard, query)
  """
  @spec query(blackboard_pid(), query_builder() | map(), keyword()) ::
          {:ok, Query.Language.query_result()} | {:error, term()}
  def query(blackboard, query, opts \\ []) do
    with_circuit_protection(blackboard, :query, fn ->
      Query.Language.execute(blackboard, query, opts)
    end)
  end

  @spec health(blackboard_pid()) :: map()
  def health(blackboard) do
    HealthCheck.comprehensive_health_check(blackboard)
  end

  @spec memory_stats(blackboard_pid()) :: map()
  def memory_stats(blackboard) do
    raw = Memory.get_statistics(blackboard)

    %{
      total_count: raw.total_count,
      memory_tiers: %{
        hot: raw.hot_count,
        warm: raw.warm_count,
        cold: raw.cold_count,
        pattern: raw.pattern_count,
        stats: raw.stats_count
      },
      memory_usage_bytes: raw.total_memory_bytes,
      breathing_cycles_completed: raw.breathing_cycles,
      last_breathing_cycle: raw.last_breathing_cycle
    }
  end

  @spec breathe(blackboard_pid()) :: :ok | {:error, term()}
  def breathe(blackboard) do
    Memory.trigger_breathing_cycle(blackboard)
  end

  @spec enable_degraded_mode(blackboard_pid(), String.t()) :: :ok
  def enable_degraded_mode(blackboard, reason) do
    ProductionErrorHandling.enable_degraded_mode(blackboard, reason)
  end

  @spec disable_degraded_mode(blackboard_pid()) :: :ok
  def disable_degraded_mode(blackboard) do
    ProductionErrorHandling.disable_degraded_mode(blackboard)
  end

  @spec metrics(blackboard_pid()) :: map()
  def metrics(blackboard) do
    %{
      memory: memory_stats(blackboard),
      query: PrismaticBlackboard.Query.Supervisor.get_performance_metrics(blackboard),
      errors: ProductionErrorHandling.get_error_stats(),
      performance: get_performance_summary(blackboard),
      telemetry: Telemetry.get_stats()
    }
  end

  # Private Implementation

  defp with_circuit_protection(blackboard, operation, fun) do
    circuit_name = circuit_breaker_name(blackboard, operation)
    ensure_circuit_breaker_started(circuit_name)

    case ProductionErrorHandling.call_with_circuit_breaker(circuit_name, fun) do
      {:ok, result} ->
        result

      {:error, :circuit_open} ->
        Telemetry.execute([:blackboard, :circuit_breaker, :blocked], %{operation: operation})
        {:error, :circuit_breaker_open}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      Telemetry.execute([:blackboard, :error, :unexpected], %{
        operation: operation,
        error: inspect(e)
      })

      {:error, {:unexpected_error, e}}
  end

  defp circuit_breaker_name(blackboard, operation) when is_atom(blackboard) do
    :"#{blackboard}_#{operation}_circuit"
  end

  defp circuit_breaker_name(blackboard, operation) when is_pid(blackboard) do
    :"blackboard_#{:erlang.pid_to_list(blackboard)}_#{operation}_circuit"
  end

  # Circuit breakers are named per (blackboard, operation) pair but nothing
  # else in the supervision tree starts them ahead of time, so the first
  # caller for a given name lazily starts (and registers) it.
  defp ensure_circuit_breaker_started(circuit_name) do
    case Process.whereis(circuit_name) do
      nil ->
        case ProductionErrorHandling.start_circuit_breaker(circuit_name, name: circuit_name) do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
        end

      _pid ->
        :ok
    end
  end

  defp get_performance_summary(_blackboard) do
    # Use real metrics from Storage.Supervisor
    PrismaticBlackboard.Storage.Supervisor.get_metrics()
  end
end
