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

  alias PrismaticBlackboard.{Memory, Query, ProductionErrorHandling, Telemetry, HealthCheck}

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

  @doc """
  Start a Blackboard instance.

  ## Parameters
  - `opts` - Configuration options

  ## Returns
  - `{:ok, pid}` - Successfully started
  - `{:error, reason}` - Failed to start

  ## Examples

      {:ok, pid} = PrismaticBlackboard.start_link(
        name: :investigations_blackboard,
        memory_config: %{hot_limit: 50_000},
        telemetry_enabled: true
      )
  """
  @spec start_link(start_options()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticBlackboard.start_link(arg_1)
    result

iex> PrismaticBlackboard.start_link(arg_2)
    result

iex> PrismaticBlackboard.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    Memory.start_link(opts)
  end

  @doc """
  Child specification for use in supervision trees.

  ## Parameters
  - `opts` - Start options passed to start_link/1

  ## Returns
  - Child specification map

  ## Examples

      # In a supervisor
      children = [
        {PrismaticBlackboard, name: :investigations_blackboard}
      ]
  """
  @spec child_spec(start_options()) :: Supervisor.child_spec()
  @doc """
  Executes child spec.

iex> PrismaticBlackboard.child_spec([])
    result

iex> PrismaticBlackboard.child_spec([])
    result

iex> PrismaticBlackboard.child_spec([])
    result
  """
  def child_spec(opts) do
    %{
      id: Keyword.get(opts, :name, __MODULE__),
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 5000
    }
  end

  @doc """
  Store a memory frame in the blackboard.

  ## Parameters
  - `blackboard` - Blackboard PID or name
  - `frame` - Memory frame to store

  ## Returns
  - `:ok` - Successfully stored
  - `{:error, reason}` - Storage failed

  ## Examples

      frame = %{
        id: "inv-123",
        type: "investigation",
        content: %{target: "example.com", status: "active"},
        metadata: %{priority: "high", created_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      }

      :ok = PrismaticBlackboard.put(blackboard, frame)
  """
  @spec put(blackboard_pid(), memory_frame()) :: :ok | {:error, term()}
  @doc """
  Executes put.

iex> PrismaticBlackboard.put(arg_1, arg_1)
    result

iex> PrismaticBlackboard.put(arg_2, arg_2)
    result

iex> PrismaticBlackboard.put(arg_3, arg_3)
    result
  """
  def put(blackboard, frame) do
    with_circuit_protection(blackboard, :put, fn ->
      Memory.put(blackboard, frame)
    end)
  end

  @doc """
  Retrieve a memory frame by ID.

  ## Parameters
  - `blackboard` - Blackboard PID or name
  - `frame_id` - ID of the frame to retrieve

  ## Returns
  - `{:ok, frame}` - Frame found
  - `{:error, :not_found}` - Frame not found
  - `{:error, reason}` - Retrieval failed

  ## Examples

      {:ok, frame} = PrismaticBlackboard.get(blackboard, "inv-123")
  """
  @spec get(blackboard_pid(), String.t()) :: {:ok, memory_frame()} | {:error, term()}
  @doc """
  Executes get.

iex> PrismaticBlackboard.get(arg_1, "id_1")
    result

iex> PrismaticBlackboard.get(arg_2, "id_2")
    result

iex> PrismaticBlackboard.get(arg_3, "id_3")
    result
  """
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

  @doc """
  Get health status of the blackboard system.

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Returns
  - Health status map with detailed metrics

  ## Examples

      health = PrismaticBlackboard.health(blackboard)
      # %{
      #   status: :healthy,
      #   memory_usage: %{hot: 45000, warm: 120000, cold: 800000},
      #   query_performance: %{avg_duration_ms: 15.5, success_rate: 0.99},
      #   error_metrics: %{circuit_breakers_open: 0, recent_errors: 2}
      # }
  """
  @spec health(blackboard_pid()) :: map()
  @doc """
  Executes health.

iex> PrismaticBlackboard.health(arg_1)
    result

iex> PrismaticBlackboard.health(arg_2)
    result

iex> PrismaticBlackboard.health(arg_3)
    result
  """
  def health(blackboard) do
    HealthCheck.comprehensive_health_check(blackboard)
  end

  @doc """
  Get memory statistics and usage metrics.

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Returns
  - Memory statistics map

  ## Examples

      stats = PrismaticBlackboard.memory_stats(blackboard)
      # %{
      #   total_frames: 965000,
      #   memory_tiers: %{hot: 45000, warm: 120000, cold: 800000},
      #   memory_usage_bytes: 456789012,
      #   breathing_cycles_completed: 145,
      #   last_cleanup_at: ~U[2024-11-16 10:30:00Z]
      # }
  """
  @spec memory_stats(blackboard_pid()) :: map()
  @doc """
  Executes memory stats.

iex> PrismaticBlackboard.memory_stats(arg_1)
    result

iex> PrismaticBlackboard.memory_stats(arg_2)
    result

iex> PrismaticBlackboard.memory_stats(arg_3)
    result
  """
  def memory_stats(blackboard) do
    Memory.get_statistics(blackboard)
  end

  @doc """
  Trigger manual memory breathing cycle (tier transitions).

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Returns
  - `:ok` - Breathing cycle completed
  - `{:error, reason}` - Breathing cycle failed

  ## Examples

      :ok = PrismaticBlackboard.breathe(blackboard)
  """
  @spec breathe(blackboard_pid()) :: :ok | {:error, term()}
  @doc """
  Executes breathe.

iex> PrismaticBlackboard.breathe(arg_1)
    result

iex> PrismaticBlackboard.breathe(arg_2)
    result

iex> PrismaticBlackboard.breathe(arg_3)
    result
  """
  def breathe(blackboard) do
    Memory.trigger_breathing_cycle(blackboard)
  end

  @doc """
  Enable degraded mode for the blackboard (reduced functionality).

  ## Parameters
  - `blackboard` - Blackboard PID or name
  - `reason` - Reason for degradation

  ## Examples

      PrismaticBlackboard.enable_degraded_mode(blackboard, "High memory usage detected")
  """
  @spec enable_degraded_mode(blackboard_pid(), String.t()) :: :ok
  @doc """
  Executes enable degraded mode.

iex> PrismaticBlackboard.enable_degraded_mode(arg_1, arg_1)
    result

iex> PrismaticBlackboard.enable_degraded_mode(arg_2, arg_2)
    result

iex> PrismaticBlackboard.enable_degraded_mode(arg_3, arg_3)
    result
  """
  def enable_degraded_mode(blackboard, reason) do
    ProductionErrorHandling.enable_degraded_mode(blackboard, reason)
  end

  @doc """
  Disable degraded mode and return to normal operation.

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Examples

      PrismaticBlackboard.disable_degraded_mode(blackboard)
  """
  @spec disable_degraded_mode(blackboard_pid()) :: :ok
  @doc """
  Executes disable degraded mode.

iex> PrismaticBlackboard.disable_degraded_mode(arg_1)
    result

iex> PrismaticBlackboard.disable_degraded_mode(arg_2)
    result

iex> PrismaticBlackboard.disable_degraded_mode(arg_3)
    result
  """
  def disable_degraded_mode(blackboard) do
    ProductionErrorHandling.disable_degraded_mode(blackboard)
  end

  @doc """
  Get comprehensive system metrics and telemetry data.

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Returns
  - Comprehensive metrics map

  ## Examples

      metrics = PrismaticBlackboard.metrics(blackboard)
      # %{
      #   memory: %{...},
      #   query: %{...},
      #   errors: %{...},
      #   performance: %{...},
      #   telemetry: %{...}
      # }
  """
  @spec metrics(blackboard_pid()) :: map()
  @doc """
  Executes metrics.

iex> PrismaticBlackboard.metrics(arg_1)
    result

iex> PrismaticBlackboard.metrics(arg_2)
    result

iex> PrismaticBlackboard.metrics(arg_3)
    result
  """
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

  defp get_performance_summary(blackboard) do
    %{
      uptime_seconds: get_uptime(blackboard),
      total_operations: get_total_operations(blackboard),
      operations_per_second: get_operations_per_second(blackboard),
      avg_response_time_ms: get_avg_response_time(blackboard)
    }
  end

  # Performance metrics helpers (placeholders for real implementation)
  defp get_uptime(_blackboard), do: 0
  defp get_total_operations(_blackboard), do: 0
  defp get_operations_per_second(_blackboard), do: 0.0
  defp get_avg_response_time(_blackboard), do: 0.0
end
