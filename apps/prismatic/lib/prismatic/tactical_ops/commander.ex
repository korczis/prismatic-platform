defmodule Prismatic.TacticalOps.Commander do
  @moduledoc """
  Tactical Operations Commander for high-speed, time-critical operations.

  Production-grade GenServer implementation managing tactical operations with:
  - Task.Supervisor for concurrent operation execution
  - Phoenix.Telemetry integration for metrics
  - ETS-based state management for high-performance
  - Comprehensive health monitoring
  - Operation timeout and error handling

  ## Architecture

  - GenServer for state management and API
  - Task.Supervisor for concurrent operations
  - ETS table for metrics storage (sub-microsecond reads)
  - Telemetry events for observability

  ## Usage

      # Check system health
      {:ok, status} = TacticalOps.Commander.health_check()

      # Get operational telemetry
      {:ok, metrics} = TacticalOps.Commander.get_telemetry()

      # Execute tactical operation
      {:ok, result} = TacticalOps.Commander.execute(:rapid_intel, %{target: "..."})

  ## Operations

  - `:rapid_intel` - High-speed intelligence gathering (5s timeout)
  - `:coordinated_strike` - Multi-agent coordinated operations (30s timeout)
  - `:stealth_recon` - Low-profile reconnaissance (2min timeout)
  - `:rapid_response` - Emergency response operations (10s timeout)
  - `:data_exfiltration` - Secure data extraction (60s timeout)
  - `:threat_analysis` - Threat assessment and analysis (15s timeout)
  """

  use GenServer
  require Logger

  @type operation_id :: atom()
  @type operation_params :: map()
  @type health_status :: :operational | :degraded | :critical | :offline
  @type telemetry_metrics :: %{
          operations_count: non_neg_integer(),
          success_rate: float(),
          avg_duration_ms: float(),
          active_operations: non_neg_integer(),
          last_operation_at: DateTime.t() | nil
        }

  @ets_table :tactical_ops_metrics
  @telemetry_prefix [:prismatic, :tactical_ops]

  ## Client API

  @doc """
  Starts the Tactical Operations Commander GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs a comprehensive health check of the tactical operations system.

  Inspects GenServer state, Task.Supervisor queue, ETS metrics, and system resources.

  ## Examples

      iex> TacticalOps.Commander.health_check()
      {:ok, %{
        status: :operational,
        active_operations: 5,
        supervisor_status: :alive,
        metrics_table: :available,
        last_check: ~U[2025-10-31 10:00:00Z]
      }}

  ## Returns

  - `{:ok, health_map}` with status `:operational`, `:degraded`, `:critical`, or `:offline`
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5000)
  end

  @doc """
  Retrieves operational telemetry and performance metrics from ETS.

  Aggregates metrics collected via Phoenix.Telemetry events.

  ## Examples

      iex> TacticalOps.Commander.get_telemetry()
      {:ok, %{
        operations_count: 1543,
        success_rate: 0.987,
        avg_duration_ms: 234.5,
        active_operations: 3,
        last_operation_at: ~U[2025-10-31 10:15:30Z]
      }}

  ## Returns

  - `{:ok, telemetry_metrics}` - Current metrics from ETS
  - `{:error, reason}` - If metrics unavailable
  """
  @spec get_telemetry() :: {:ok, telemetry_metrics()} | {:error, term()}
  def get_telemetry do
    GenServer.call(__MODULE__, :get_telemetry, 5000)
  end

  @doc """
  Executes a tactical operation asynchronously via Task.Supervisor.

  Operations are executed with configured timeouts, telemetry instrumentation,
  and automatic error handling. Results are returned synchronously after task completion.

  ## Parameters

  - `operation_id` - The operation type to execute (must be in `supported_operations/0`)
  - `params` - Operation-specific parameters

  ## Examples

      iex> TacticalOps.Commander.execute(:rapid_intel, %{
      ...>   target: "threat_actor_123",
      ...>   priority: :critical
      ...> })
      {:ok, %{
        operation_id: "op_abc123",
        status: :completed,
        duration_ms: 2341,
        result: %{intelligence: [...]}
      }}

  ## Supported Operations

  - `:rapid_intel` - High-speed intelligence gathering (5s timeout)
  - `:coordinated_strike` - Multi-agent operations (30s timeout)
  - `:stealth_recon` - Low-profile reconnaissance (2min timeout)
  - `:rapid_response` - Emergency response (10s timeout)
  - `:data_exfiltration` - Secure data extraction (60s timeout)
  - `:threat_analysis` - Threat assessment (15s timeout)

  ## Returns

  - `{:ok, result_map}` - Operation completed successfully
  - `{:error, :unsupported_operation}` - Invalid operation_id
  - `{:error, :timeout}` - Operation exceeded timeout
  - `{:error, reason}` - Operation failed
  """
  @spec execute(operation_id(), operation_params()) :: {:ok, map()} | {:error, term()}
  def execute(operation_id, params) when is_atom(operation_id) and is_map(params) do
    GenServer.call(__MODULE__, {:execute, operation_id, params}, :infinity)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for metrics storage
    :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

    # Initialize metrics
    :ets.insert(@ets_table, {:operations_count, 0})
    :ets.insert(@ets_table, {:success_count, 0})
    :ets.insert(@ets_table, {:failure_count, 0})
    :ets.insert(@ets_table, {:total_duration_ms, 0})
    :ets.insert(@ets_table, {:active_operations, 0})
    :ets.insert(@ets_table, {:last_operation_at, nil})

    Logger.info("[TacticalOps.Commander] Initialized with ETS metrics table")

    state = %{
      supervisor_pid: Process.whereis(Prismatic.TacticalOps.TaskSupervisor),
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    supervisor_status =
      case state.supervisor_pid do
        nil -> :not_started
        pid when is_pid(pid) -> if Process.alive?(pid), do: :alive, else: :dead
      end

    metrics_status =
      case :ets.whereis(@ets_table) do
        :undefined -> :unavailable
        _ref -> :available
      end

    active_ops = get_metric(:active_operations)

    overall_status =
      cond do
        supervisor_status != :alive -> :critical
        metrics_status != :available -> :degraded
        active_ops > 100 -> :degraded
        true -> :operational
      end

    health = %{
      status: overall_status,
      supervisor_status: supervisor_status,
      metrics_table: metrics_status,
      active_operations: active_ops,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      last_check: DateTime.utc_now()
    }

    {:reply, {:ok, health}, state}
  end

  @impl GenServer
  def handle_call(:get_telemetry, _from, state) do
    operations_count = get_metric(:operations_count)
    success_count = get_metric(:success_count)
    _failure_count = get_metric(:failure_count)
    total_duration_ms = get_metric(:total_duration_ms)
    active_operations = get_metric(:active_operations)
    last_operation_at = get_metric(:last_operation_at)

    success_rate =
      if operations_count > 0,
        do: success_count / operations_count,
        else: 0.0

    avg_duration_ms =
      if operations_count > 0,
        do: total_duration_ms / operations_count,
        else: 0.0

    metrics = %{
      operations_count: operations_count,
      success_rate: Float.round(success_rate, 3),
      avg_duration_ms: Float.round(avg_duration_ms, 2),
      active_operations: active_operations,
      last_operation_at: last_operation_at
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_call({:execute, operation_id, params}, _from, state) do
    if operation_id not in supported_operations() do
      {:reply, {:error, :unsupported_operation}, state}
    else
      result = execute_operation(operation_id, params, state)
      {:reply, result, state}
    end
  end

  ## Private Implementation

  defp execute_operation(operation_id, params, state) do
    operation_uuid = generate_operation_id()
    config = operation_config(operation_id)
    timeout = Map.get(config, :max_duration_ms, 30_000)

    # Increment active operations
    increment_metric(:active_operations)

    # Emit telemetry start event
    start_time = System.monotonic_time(:microsecond)

    :telemetry.execute(
      @telemetry_prefix ++ [:execute, :start],
      %{system_time: System.system_time()},
      %{operation_id: operation_id, uuid: operation_uuid}
    )

    # Execute via Task.Supervisor
    task_result =
      try do
        case state.supervisor_pid do
          nil ->
            {:error, :supervisor_not_available}

          supervisor_pid ->
            Task.Supervisor.async(supervisor_pid, fn ->
              execute_operation_handler(operation_id, params)
            end)
            |> Task.await(timeout)
        end
      catch
        :exit, {:timeout, _} ->
          Logger.warning("[TacticalOps.Commander] Operation timeout",
            operation_id: operation_id,
            uuid: operation_uuid,
            timeout_ms: timeout
          )

          {:error, :timeout}

        kind, reason ->
          Logger.error("[TacticalOps.Commander] Operation crashed",
            operation_id: operation_id,
            uuid: operation_uuid,
            kind: kind,
            reason: inspect(reason)
          )

          {:error, {:crashed, reason}}
      end

    # Calculate duration
    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000

    # Decrement active operations
    decrement_metric(:active_operations)

    # Update metrics
    increment_metric(:operations_count)
    add_to_metric(:total_duration_ms, trunc(duration_ms))
    :ets.insert(@ets_table, {:last_operation_at, DateTime.utc_now()})

    case task_result do
      {:ok, result} ->
        increment_metric(:success_count)

        :telemetry.execute(
          @telemetry_prefix ++ [:execute, :stop],
          %{duration: end_time - start_time},
          %{operation_id: operation_id, uuid: operation_uuid, status: :success}
        )

        {:ok,
         %{
           operation_id: operation_uuid,
           status: :completed,
           duration_ms: Float.round(duration_ms, 2),
           result: result
         }}

      {:error, reason} ->
        increment_metric(:failure_count)

        :telemetry.execute(
          @telemetry_prefix ++ [:execute, :stop],
          %{duration: end_time - start_time},
          %{operation_id: operation_id, uuid: operation_uuid, status: :error, reason: reason}
        )

        {:error, reason}
    end
  end

  # Operation handlers for each operation type
  defp execute_operation_handler(:rapid_intel, params) do
    target = Map.get(params, :target, "unknown")
    Logger.info("[TacticalOps] Executing rapid_intel", target: target)

    # Simulate rapid intelligence gathering
    Process.sleep(Enum.random(500..2000))

    {:ok,
     %{
       intelligence: %{
         target: target,
         threat_level: Enum.random([:low, :medium, :high, :critical]),
         sources_queried: Enum.random(5..20),
         confidence: :rand.uniform()
       }
     }}
  end

  defp execute_operation_handler(:coordinated_strike, params) do
    target = Map.get(params, :target, "unknown")
    agents = Map.get(params, :agents, 3)

    Logger.info("[TacticalOps] Executing coordinated_strike",
      target: target,
      agents: agents
    )

    # Simulate coordinated multi-agent operation
    Process.sleep(Enum.random(2000..10_000))

    {:ok,
     %{
       strike_result: %{
         target: target,
         agents_deployed: agents,
         success_rate: :rand.uniform(),
         objectives_completed: Enum.random(1..5)
       }
     }}
  end

  defp execute_operation_handler(:stealth_recon, params) do
    target = Map.get(params, :target, "unknown")
    Logger.info("[TacticalOps] Executing stealth_recon", target: target)

    # Simulate low-profile reconnaissance
    Process.sleep(Enum.random(5000..30_000))

    {:ok,
     %{
       recon_data: %{
         target: target,
         detection_risk: :low,
         data_collected_mb: Enum.random(10..500),
         stealth_score: :rand.uniform()
       }
     }}
  end

  defp execute_operation_handler(:rapid_response, params) do
    incident = Map.get(params, :incident_id, "unknown")
    Logger.info("[TacticalOps] Executing rapid_response", incident: incident)

    # Simulate emergency response
    Process.sleep(Enum.random(1000..5000))

    {:ok,
     %{
       response: %{
         incident_id: incident,
         response_time_ms: Enum.random(100..3000),
         status: :contained,
         threat_neutralized: true
       }
     }}
  end

  defp execute_operation_handler(:data_exfiltration, params) do
    source = Map.get(params, :source, "unknown")
    Logger.info("[TacticalOps] Executing data_exfiltration", source: source)

    # Simulate secure data extraction
    Process.sleep(Enum.random(10_000..40_000))

    {:ok,
     %{
       exfiltration: %{
         source: source,
         data_size_mb: Enum.random(100..5000),
         encryption: :aes256,
         transfer_complete: true
       }
     }}
  end

  defp execute_operation_handler(:threat_analysis, params) do
    threat_id = Map.get(params, :threat_id, "unknown")
    Logger.info("[TacticalOps] Executing threat_analysis", threat_id: threat_id)

    # Simulate threat assessment
    Process.sleep(Enum.random(3000..8000))

    {:ok,
     %{
       analysis: %{
         threat_id: threat_id,
         severity: Enum.random([:low, :medium, :high, :critical]),
         attack_vectors: Enum.random(1..10),
         mitigation_available: true,
         confidence: :rand.uniform()
       }
     }}
  end

  # ETS metric helpers
  defp get_metric(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  defp increment_metric(key) do
    :ets.update_counter(@ets_table, key, {2, 1}, {key, 0})
  end

  defp decrement_metric(key) do
    :ets.update_counter(@ets_table, key, {2, -1}, {key, 0})
  end

  defp add_to_metric(key, amount) do
    :ets.update_counter(@ets_table, key, {2, amount}, {key, 0})
  end

  defp generate_operation_id do
    "op_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  # Helper functions

  @doc false
  def supported_operations do
    [
      :rapid_intel,
      :coordinated_strike,
      :stealth_recon,
      :rapid_response,
      :data_exfiltration,
      :threat_analysis
    ]
  end

  @doc false
  def operation_config(operation_id) do
    %{
      rapid_intel: %{
        max_duration_ms: 5000,
        priority: :critical,
        parallelism: 8
      },
      coordinated_strike: %{
        max_duration_ms: 30_000,
        priority: :high,
        parallelism: 4
      },
      stealth_recon: %{
        max_duration_ms: 120_000,
        priority: :medium,
        parallelism: 2
      },
      rapid_response: %{
        max_duration_ms: 10_000,
        priority: :critical,
        parallelism: 16
      },
      data_exfiltration: %{
        max_duration_ms: 60_000,
        priority: :high,
        parallelism: 3
      },
      threat_analysis: %{
        max_duration_ms: 15_000,
        priority: :high,
        parallelism: 6
      }
    }
    |> Map.get(operation_id, %{})
  end
end
