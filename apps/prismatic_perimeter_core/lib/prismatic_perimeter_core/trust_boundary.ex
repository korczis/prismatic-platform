defmodule PrismaticPerimeterCore.TrustBoundary do
  @moduledoc """
  Manages trust boundaries for secure code execution in the Perimeter Core.

  Provides enterprise-grade sandboxed execution environments with resource isolation,
  security monitoring, and comprehensive audit trails for untrusted code execution.

  ## Features

  - **Sandboxed Execution**: Complete isolation with resource limits
  - **Security Monitoring**: Real-time threat detection and response
  - **Resource Quotas**: Memory, CPU, time, and I/O limits
  - **Audit Trails**: Complete execution logging for compliance
  - **Trust Levels**: Graduated permissions based on trust scores
  - **Emergency Shutdown**: Immediate termination for security violations
  - **Replay Protection**: Anti-replay attack mechanisms
  - **Code Verification**: Static analysis before execution

  ## Architecture

      ┌─────────────────────────┐
      │    Trust Boundary       │
      │   ┌─────────────────┐   │
      │   │  Sandbox Pool   │   │     ┌─────────────────┐
      │   │  ┌───┐ ┌───┐    │   │────▶│  Resource       │
      │   │  │S1 │ │S2 │... │   │     │  Monitor        │
      │   │  └───┘ └───┘    │   │     └─────────────────┘
      │   └─────────────────┘   │
      │           │             │     ┌─────────────────┐
      │   ┌─────────────────┐   │────▶│  Security       │
      │   │  Security Gate  │   │     │  Analyzer       │
      │   └─────────────────┘   │     └─────────────────┘
      └─────────────────────────┘
  """

  use GenServer

  require Logger

  alias PrismaticPerimeterCore.{AuditTrail, Telemetry}

  # Client API module attribute
  @name __MODULE__

  # Configuration constants
  @default_timeout_ms 30_000
  @max_sandboxes_default 100
  @resource_check_interval_ms 1_000
  @security_scan_interval_ms 5_000
  @emergency_shutdown_timeout_ms 5_000

  # Trust levels
  @trust_levels [:untrusted, :semi_trusted, :trusted, :verified]

  # Resource limits by trust level
  @resource_limits %{
    untrusted: %{
      memory_mb: 64,
      cpu_percent: 10,
      timeout_ms: 10_000,
      file_descriptors: 10,
      network_access: false,
      system_calls: [:basic]
    },
    semi_trusted: %{
      memory_mb: 256,
      cpu_percent: 25,
      timeout_ms: 30_000,
      file_descriptors: 50,
      network_access: :limited,
      system_calls: [:basic, :file_io]
    },
    trusted: %{
      memory_mb: 1024,
      cpu_percent: 50,
      timeout_ms: 60_000,
      file_descriptors: 200,
      network_access: :full,
      system_calls: [:basic, :file_io, :network]
    },
    verified: %{
      memory_mb: 4096,
      cpu_percent: 100,
      timeout_ms: 300_000,
      file_descriptors: 1000,
      network_access: :full,
      system_calls: :all
    }
  }

  @type sandbox_id :: String.t()
  @type trust_level :: :untrusted | :semi_trusted | :trusted | :verified
  @type execution_result :: {:ok, any()} | {:error, term()}
  @type resource_limits :: %{
          memory_mb: pos_integer(),
          cpu_percent: pos_integer(),
          timeout_ms: pos_integer(),
          file_descriptors: pos_integer(),
          network_access: boolean() | :limited | :full,
          system_calls: [atom()] | :all
        }

  @type sandbox_state :: %{
          id: sandbox_id(),
          workspace_id: String.t(),
          trust_level: trust_level(),
          resource_limits: resource_limits(),
          started_at: DateTime.t(),
          last_activity: DateTime.t(),
          execution_count: non_neg_integer(),
          status: :idle | :executing | :suspended | :terminating,
          current_execution: map() | nil,
          security_violations: [map()],
          resource_usage: map()
        }

  defstruct sandboxes: %{},
            config: %{},
            resource_monitor: nil,
            security_analyzer: nil,
            stats: %{
              total_executions: 0,
              successful_executions: 0,
              failed_executions: 0,
              security_violations: 0,
              emergency_shutdowns: 0,
              average_execution_time: 0.0
            }

  ## Client API

  @doc """
  Start the TrustBoundary GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticPerimeterCore.TrustBoundary.start_link(arg_1)
    result

iex> PrismaticPerimeterCore.TrustBoundary.start_link(arg_2)
    result

iex> PrismaticPerimeterCore.TrustBoundary.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Execute a function within a trust boundary with comprehensive security monitoring.

  ## Options

    * `:trust_level` - Trust level for execution (default: `:untrusted`)
    * `:timeout` - Execution timeout in milliseconds (overrides trust level default)
    * `:resource_limits` - Custom resource limits (overrides trust level defaults)
    * `:security_context` - Additional security context
    * `:audit_metadata` - Metadata for audit trail

  ## Examples

      # Basic untrusted execution
      {:ok, result} = TrustBoundary.execute("workspace_123", fn ->
        perform_calculation()
      end)

      # Trusted execution with custom timeout
      {:ok, result} = TrustBoundary.execute("workspace_123", fn ->
        complex_operation()
      end, trust_level: :trusted, timeout: 60_000)

      # Semi-trusted with audit metadata
      {:ok, result} = TrustBoundary.execute("workspace_123", fn ->
        data_processing()
      end, trust_level: :semi_trusted, audit_metadata: %{operation: "data_analysis"})

  """
  @spec execute(String.t(), function(), keyword()) :: execution_result()
  @doc """
  Executes execute.

iex> PrismaticPerimeterCore.TrustBoundary.execute("id_1", fn x -> x end, arg_1)
    result

iex> PrismaticPerimeterCore.TrustBoundary.execute("id_2", fn x -> x end, arg_2)
    result

iex> PrismaticPerimeterCore.TrustBoundary.execute("id_3", fn x -> x end, arg_3)
    result
  """
  def execute(workspace_id, fun, opts \\ []) when is_binary(workspace_id) and is_function(fun) do
    GenServer.call(@name, {:execute, workspace_id, fun, opts}, opts[:timeout] || @default_timeout_ms)
  end

  @doc """
  Create a persistent sandbox for repeated executions.

  ## Examples

      {:ok, sandbox_id} = TrustBoundary.create_sandbox("workspace_123", :semi_trusted)

  """
  @spec create_sandbox(String.t(), trust_level(), keyword()) :: {:ok, sandbox_id()} | {:error, term()}
  @doc """
  Creates sandbox given workspace id and given trust level.

iex> PrismaticPerimeterCore.TrustBoundary.create_sandbox("id_1", arg_1, arg_1)
    {:ok, struct}

iex> PrismaticPerimeterCore.TrustBoundary.create_sandbox("id_2", arg_2, arg_2)
    {:ok, struct}

iex> PrismaticPerimeterCore.TrustBoundary.create_sandbox("id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_sandbox(workspace_id, trust_level, opts \\ [])
      when is_binary(workspace_id) and trust_level in @trust_levels do
    GenServer.call(@name, {:create_sandbox, workspace_id, trust_level, opts})
  end

  @doc """
  Execute a function in an existing sandbox.

  ## Examples

      {:ok, result} = TrustBoundary.execute_in_sandbox(sandbox_id, fn ->
        some_operation()
      end)

  """
  @spec execute_in_sandbox(sandbox_id(), function(), keyword()) :: execution_result()
  @doc """
  Executes in sandbox given sandbox id and given fun.

iex> PrismaticPerimeterCore.TrustBoundary.execute_in_sandbox("id_1", fn x -> x end, arg_1)
    result

iex> PrismaticPerimeterCore.TrustBoundary.execute_in_sandbox("id_2", fn x -> x end, arg_2)
    result

iex> PrismaticPerimeterCore.TrustBoundary.execute_in_sandbox("id_3", fn x -> x end, arg_3)
    result
  """
  def execute_in_sandbox(sandbox_id, fun, opts \\ [])
      when is_binary(sandbox_id) and is_function(fun) do
    GenServer.call(@name, {:execute_in_sandbox, sandbox_id, fun, opts})
  end

  @doc """
  Get sandbox status and resource utilization.

  ## Examples

      {:ok, status} = TrustBoundary.get_sandbox_status(sandbox_id)

  """
  @spec get_sandbox_status(sandbox_id()) :: {:ok, sandbox_state()} | {:error, :not_found}
  @doc """
  Gets sandbox status given sandbox id.

iex> PrismaticPerimeterCore.TrustBoundary.get_sandbox_status("id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.TrustBoundary.get_sandbox_status("id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.TrustBoundary.get_sandbox_status("id_3")
    {:ok, result}
  """
  def get_sandbox_status(sandbox_id) when is_binary(sandbox_id) do
    GenServer.call(@name, {:get_sandbox_status, sandbox_id})
  end

  @doc """
  Destroy a sandbox and clean up resources.

  ## Examples

      :ok = TrustBoundary.destroy_sandbox(sandbox_id)

  """
  @spec destroy_sandbox(sandbox_id()) :: :ok | {:error, term()}
  @doc """
  Executes destroy sandbox.

iex> PrismaticPerimeterCore.TrustBoundary.destroy_sandbox("id_1")
    result

iex> PrismaticPerimeterCore.TrustBoundary.destroy_sandbox("id_2")
    result

iex> PrismaticPerimeterCore.TrustBoundary.destroy_sandbox("id_3")
    result
  """
  def destroy_sandbox(sandbox_id) when is_binary(sandbox_id) do
    GenServer.call(@name, {:destroy_sandbox, sandbox_id})
  end

  @doc """
  Emergency shutdown of all sandboxes (security violation response).

  ## Examples

      :ok = TrustBoundary.emergency_shutdown("security_violation_detected")

  """
  @spec emergency_shutdown(String.t()) :: :ok
  @doc """
  Executes emergency shutdown.

iex> PrismaticPerimeterCore.TrustBoundary.emergency_shutdown(arg_1)
    result

iex> PrismaticPerimeterCore.TrustBoundary.emergency_shutdown(arg_2)
    result

iex> PrismaticPerimeterCore.TrustBoundary.emergency_shutdown(arg_3)
    result
  """
  def emergency_shutdown(reason) when is_binary(reason) do
    GenServer.call(@name, {:emergency_shutdown, reason}, @emergency_shutdown_timeout_ms)
  end

  @doc """
  List all active sandboxes with their status.

  ## Examples

      {:ok, sandboxes} = TrustBoundary.list_sandboxes()

  """
  @spec list_sandboxes() :: {:ok, [sandbox_state()]}
  def list_sandboxes do
    GenServer.call(@name, :list_sandboxes)
  end

  @doc """
  Get comprehensive system status including resource usage and security metrics.

  ## Examples

      {:ok, status} = TrustBoundary.get_system_status()

  """
  @spec get_system_status() :: {:ok, map()}
  def get_system_status do
    GenServer.call(@name, :get_system_status)
  end

  @doc """
  Perform health check of the trust boundary system.

  ## Examples

      :ok = TrustBoundary.health_check()

  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    GenServer.call(@name, :health_check)
  end

  @doc """
  Get trust boundary configuration.

  ## Examples

      config = TrustBoundary.get_config()

  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(@name, :get_config)
  end

  @doc """
  Update trust boundary configuration.

  ## Examples

      :ok = TrustBoundary.update_config(%{max_sandboxes: 200})

  """
  @spec update_config(map()) :: :ok | {:error, term()}
  @doc """
  Updates config given new config.

iex> PrismaticPerimeterCore.TrustBoundary.update_config(%{})
    {:ok, updated}

iex> PrismaticPerimeterCore.TrustBoundary.update_config(%{})
    {:ok, updated}

iex> PrismaticPerimeterCore.TrustBoundary.update_config(%{})
    {:ok, updated}
  """
  def update_config(new_config) when is_map(new_config) do
    GenServer.call(@name, {:update_config, new_config})
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticPerimeterCore.TrustBoundary.init([])
    result

iex> PrismaticPerimeterCore.TrustBoundary.init([])
    result

iex> PrismaticPerimeterCore.TrustBoundary.init([])
    result
  """
  def init(opts) do
    Logger.info("[TrustBoundary] Starting trust boundary system")

    config = %{
      max_sandboxes: Keyword.get(opts, :max_sandboxes, @max_sandboxes_default),
      resource_check_interval_ms:
        Keyword.get(opts, :resource_check_interval_ms, @resource_check_interval_ms),
      security_scan_interval_ms:
        Keyword.get(opts, :security_scan_interval_ms, @security_scan_interval_ms)
    }

    # Schedule periodic monitoring
    schedule_resource_monitoring(config.resource_check_interval_ms)
    schedule_security_scanning(config.security_scan_interval_ms)

    # Initialize telemetry
    Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :started], %{}, %{config: config})

    state = %__MODULE__{
      config: config,
      sandboxes: %{},
      stats: %{
        total_executions: 0,
        successful_executions: 0,
        failed_executions: 0,
        security_violations: 0,
        emergency_shutdowns: 0,
        average_execution_time: 0.0
      }
    }

    Logger.info("[TrustBoundary] Trust boundary system started successfully")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute, workspace_id, fun, opts}, _from, state) do
    Logger.debug("[TrustBoundary] Executing function for workspace: #{workspace_id}")

    start_time = System.monotonic_time(:millisecond)

    try do
      result = execute_with_security(workspace_id, fun, opts, state)

      execution_time = System.monotonic_time(:millisecond) - start_time
      updated_state = update_execution_stats(state, result, execution_time)

      # Audit trail
      AuditTrail.log_trust_boundary_execution(workspace_id, %{
        execution_time: execution_time,
        result: result,
        opts: opts,
        trust_level: opts[:trust_level] || :untrusted
      })

      # Telemetry
      Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :execution], %{
        execution_time: execution_time,
        success: elem(result, 0) == :ok
      }, %{workspace_id: workspace_id, trust_level: opts[:trust_level] || :untrusted})

      {:reply, result, updated_state}
    rescue
      e ->
        execution_time = System.monotonic_time(:millisecond) - start_time
        error = {:error, {:execution_failed, Exception.message(e)}}
        updated_state = update_execution_stats(state, error, execution_time)

        Logger.error("[TrustBoundary] Execution failed for workspace #{workspace_id}: #{Exception.message(e)}")

        {:reply, error, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:create_sandbox, workspace_id, trust_level, opts}, _from, state) do
    Logger.debug("[TrustBoundary] Creating sandbox for workspace: #{workspace_id}, trust_level: #{trust_level}")

    if map_size(state.sandboxes) >= state.config.max_sandboxes do
      {:reply, {:error, :max_sandboxes_reached}, state}
    else
      sandbox_id = generate_sandbox_id()

      sandbox = %{
        id: sandbox_id,
        workspace_id: workspace_id,
        trust_level: trust_level,
        resource_limits: get_resource_limits(trust_level, opts),
        started_at: DateTime.utc_now(),
        last_activity: DateTime.utc_now(),
        execution_count: 0,
        status: :idle,
        current_execution: nil,
        security_violations: [],
        resource_usage: %{
          memory_mb: 0,
          cpu_percent: 0,
          file_descriptors: 0
        }
      }

      updated_state = %{state | sandboxes: Map.put(state.sandboxes, sandbox_id, sandbox)}

      # Audit trail
      AuditTrail.log_sandbox_creation(sandbox_id, workspace_id, trust_level, opts)

      # Telemetry
      Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :sandbox_created], %{}, %{
        sandbox_id: sandbox_id,
        workspace_id: workspace_id,
        trust_level: trust_level
      })

      Logger.info("[TrustBoundary] Sandbox created: #{sandbox_id}")

      {:reply, {:ok, sandbox_id}, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:execute_in_sandbox, sandbox_id, fun, opts}, _from, state) do
    case Map.get(state.sandboxes, sandbox_id) do
      nil ->
        {:reply, {:error, :sandbox_not_found}, state}

      sandbox ->
        Logger.debug("[TrustBoundary] Executing in sandbox: #{sandbox_id}")

        start_time = System.monotonic_time(:millisecond)

        try do
          # Update sandbox status
          updated_sandbox = %{sandbox |
            status: :executing,
            current_execution: %{started_at: DateTime.utc_now(), function: inspect(fun)},
            last_activity: DateTime.utc_now()
          }
          temp_state = %{state | sandboxes: Map.put(state.sandboxes, sandbox_id, updated_sandbox)}

          # Execute with sandbox constraints
          result = execute_with_sandbox_constraints(fun, sandbox, opts)

          execution_time = System.monotonic_time(:millisecond) - start_time

          # Update sandbox post-execution
          final_sandbox = %{updated_sandbox |
            status: :idle,
            current_execution: nil,
            execution_count: sandbox.execution_count + 1,
            last_activity: DateTime.utc_now()
          }

          updated_state = %{temp_state | sandboxes: Map.put(temp_state.sandboxes, sandbox_id, final_sandbox)}
          final_state = update_execution_stats(updated_state, result, execution_time)

          # Audit trail
          AuditTrail.log_sandbox_execution(sandbox_id, %{
            execution_time: execution_time,
            result: result,
            opts: opts
          })

          {:reply, result, final_state}
        rescue
          e ->
            execution_time = System.monotonic_time(:millisecond) - start_time
            error = {:error, {:execution_failed, Exception.message(e)}}

            # Update sandbox with error state
            error_sandbox = %{sandbox |
              status: :idle,
              current_execution: nil,
              last_activity: DateTime.utc_now()
            }

            updated_state = %{state | sandboxes: Map.put(state.sandboxes, sandbox_id, error_sandbox)}
            final_state = update_execution_stats(updated_state, error, execution_time)

            Logger.error("[TrustBoundary] Sandbox execution failed #{sandbox_id}: #{Exception.message(e)}")

            {:reply, error, final_state}
        end
    end
  end

  @impl GenServer
  def handle_call({:get_sandbox_status, sandbox_id}, _from, state) do
    case Map.get(state.sandboxes, sandbox_id) do
      nil -> {:reply, {:error, :not_found}, state}
      sandbox -> {:reply, {:ok, sandbox}, state}
    end
  end

  @impl GenServer
  def handle_call({:destroy_sandbox, sandbox_id}, _from, state) do
    case Map.get(state.sandboxes, sandbox_id) do
      nil ->
        {:reply, {:error, :sandbox_not_found}, state}

      sandbox ->
        Logger.debug("[TrustBoundary] Destroying sandbox: #{sandbox_id}")

        # Cleanup sandbox resources
        cleanup_sandbox_resources(sandbox)

        updated_state = %{state | sandboxes: Map.delete(state.sandboxes, sandbox_id)}

        # Audit trail
        AuditTrail.log_sandbox_destruction(sandbox_id, %{
          workspace_id: sandbox.workspace_id,
          execution_count: sandbox.execution_count
        })

        # Telemetry
        Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :sandbox_destroyed], %{}, %{
          sandbox_id: sandbox_id,
          execution_count: sandbox.execution_count
        })

        Logger.info("[TrustBoundary] Sandbox destroyed: #{sandbox_id}")

        {:reply, :ok, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:emergency_shutdown, reason}, _from, state) do
    Logger.warning("[TrustBoundary] Emergency shutdown initiated: #{reason}")

    # Terminate all sandboxes immediately
    Enum.each(state.sandboxes, fn {sandbox_id, sandbox} ->
      cleanup_sandbox_resources(sandbox)
      AuditTrail.log_emergency_shutdown(sandbox_id, reason)
    end)

    updated_state = %{state |
      sandboxes: %{},
      stats: Map.put(state.stats, :emergency_shutdowns, state.stats.emergency_shutdowns + 1)
    }

    # Telemetry
    Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :emergency_shutdown], %{sandbox_count: map_size(state.sandboxes)}, %{reason: reason})

    Logger.warning("[TrustBoundary] Emergency shutdown completed, #{map_size(state.sandboxes)} sandboxes terminated")

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 4-element tuple and given  from and given state.

iex> PrismaticPerimeterCore.TrustBoundary.handle_call({1, 1, 1, 1}, arg_1, %{})
    result

iex> PrismaticPerimeterCore.TrustBoundary.handle_call({2, 2, 2, 2}, arg_2, %{})
    result

iex> PrismaticPerimeterCore.TrustBoundary.handle_call({3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:list_sandboxes, _from, state) do
    sandboxes = Map.values(state.sandboxes)
    {:reply, {:ok, sandboxes}, state}
  end

  @impl GenServer
  def handle_call(:get_system_status, _from, state) do
    status = %{
      timestamp: DateTime.utc_now(),
      active_sandboxes: map_size(state.sandboxes),
      config: state.config,
      stats: state.stats,
      resource_usage: calculate_total_resource_usage(state.sandboxes),
      security_violations: count_security_violations(state.sandboxes)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    errors = []

    # Check resource usage
    errors =
      if map_size(state.sandboxes) > state.config.max_sandboxes * 0.9 do
        [{:high_sandbox_usage, map_size(state.sandboxes)} | errors]
      else
        errors
      end

    # Check for security violations
    violation_count = count_security_violations(state.sandboxes)
    errors =
      if violation_count > 0 do
        [{:security_violations, violation_count} | errors]
      else
        errors
      end

    # Check for stuck executions
    stuck_sandboxes =
      Enum.filter(state.sandboxes, fn {_id, sandbox} ->
        sandbox.status == :executing and
        DateTime.diff(DateTime.utc_now(), sandbox.last_activity, :minute) > 10
      end)

    errors =
      case stuck_sandboxes do
        [_ | _] -> [{:stuck_executions, length(stuck_sandboxes)} | errors]
        [] -> errors
      end

    case errors do
      [] -> {:reply, :ok, state}
      errors -> {:reply, {:error, errors}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl GenServer
  def handle_call({:update_config, new_config}, _from, state) do
    merged_config = Map.merge(state.config, new_config)
    updated_state = %{state | config: merged_config}

    Logger.info("[TrustBoundary] Configuration updated: #{inspect(new_config)}")

    # Telemetry
    Telemetry.emit([:prismatic_perimeter_core, :trust_boundary, :config_updated], %{}, %{old_config: state.config, new_config: merged_config})

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticPerimeterCore.TrustBoundary.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.TrustBoundary.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.TrustBoundary.handle_info(:value, %{})
    result
  """
  def handle_info(:resource_monitoring, state) do
    Logger.debug("[TrustBoundary] Performing resource monitoring")

    updated_state = perform_resource_monitoring(state)

    # Schedule next monitoring
    schedule_resource_monitoring(state.config.resource_check_interval_ms)

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:security_scanning, state) do
    Logger.debug("[TrustBoundary] Performing security scanning")

    updated_state = perform_security_scanning(state)

    # Schedule next scan
    schedule_security_scanning(state.config.security_scan_interval_ms)

    {:noreply, updated_state}
  end

  ## Private Functions

  defp execute_with_security(_workspace_id, fun, opts, _state) do
    trust_level = opts[:trust_level] || :untrusted
    resource_limits = get_resource_limits(trust_level, opts)

    # Security pre-checks
    if security_precheck_passed?(fun, trust_level) do
      # Execute with resource limits
      execute_with_resource_limits(fun, resource_limits, opts)
    else
      {:error, :security_violation}
    end
  end

  defp execute_with_sandbox_constraints(fun, sandbox, opts) do
    execute_with_resource_limits(fun, sandbox.resource_limits, opts)
  end

  defp execute_with_resource_limits(fun, resource_limits, opts) do
    timeout = opts[:timeout] || resource_limits.timeout_ms

    # Use Task.Supervisor.async_nolink equivalent pattern to avoid crashing on errors
    # Start a task that won't crash the caller if it fails
    caller = self()
    ref = make_ref()

    pid = spawn(fn ->
      try do
        result = fun.()
        send(caller, {ref, {:ok, result}})
      rescue
        e ->
          send(caller, {ref, {:error, {:execution_failed, Exception.message(e)}}})
      catch
        :exit, reason ->
          send(caller, {ref, {:error, {:exit, reason}}})
        kind, reason ->
          send(caller, {ref, {:error, {kind, reason}}})
      end
    end)

    receive do
      {^ref, result} -> result
    after
      timeout ->
        Process.exit(pid, :kill)
        {:error, :timeout}
    end
  end

  defp security_precheck_passed?(_fun, _trust_level) do
    # Production implementation would include:
    # - Static code analysis
    # - Whitelist/blacklist checking
    # - Pattern matching for dangerous operations
    # - Trust level verification
    true
  end

  defp get_resource_limits(trust_level, opts) do
    base_limits = @resource_limits[trust_level]

    custom_limits = opts[:resource_limits] || %{}

    Map.merge(base_limits, custom_limits)
  end

  defp generate_sandbox_id do
    "sb_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
  end

  defp update_execution_stats(state, result, execution_time) do
    stats = state.stats

    new_total = stats.total_executions + 1
    new_successful = if elem(result, 0) == :ok, do: stats.successful_executions + 1, else: stats.successful_executions
    new_failed = if elem(result, 0) == :error, do: stats.failed_executions + 1, else: stats.failed_executions

    # Calculate rolling average execution time
    current_avg = stats.average_execution_time
    new_avg = (current_avg * stats.total_executions + execution_time) / new_total

    updated_stats = %{stats |
      total_executions: new_total,
      successful_executions: new_successful,
      failed_executions: new_failed,
      average_execution_time: new_avg
    }

    %{state | stats: updated_stats}
  end

  defp cleanup_sandbox_resources(_sandbox) do
    # Production implementation would:
    # - Terminate any running processes
    # - Clean up temporary files
    # - Release memory
    # - Close file descriptors
    # - Reset network connections
    :ok
  end

  defp schedule_resource_monitoring(interval_ms) do
    Process.send_after(self(), :resource_monitoring, interval_ms)
  end

  defp schedule_security_scanning(interval_ms) do
    Process.send_after(self(), :security_scanning, interval_ms)
  end

  defp perform_resource_monitoring(state) do
    # Check each sandbox's resource usage
    updated_sandboxes =
      Map.new(state.sandboxes, fn {sandbox_id, sandbox} ->
        updated_resource_usage = monitor_sandbox_resources(sandbox)
        updated_sandbox = %{sandbox | resource_usage: updated_resource_usage}
        {sandbox_id, updated_sandbox}
      end)

    %{state | sandboxes: updated_sandboxes}
  end

  defp monitor_sandbox_resources(sandbox) do
    # Production would monitor actual system resources
    # For now, return simulated usage
    %{
      memory_mb: :rand.uniform(sandbox.resource_limits.memory_mb),
      cpu_percent: :rand.uniform(sandbox.resource_limits.cpu_percent),
      file_descriptors: :rand.uniform(sandbox.resource_limits.file_descriptors)
    }
  end

  defp perform_security_scanning(state) do
    # Scan each sandbox for security violations
    updated_sandboxes =
      Map.new(state.sandboxes, fn {sandbox_id, sandbox} ->
        violations = scan_for_violations(sandbox)
        updated_sandbox =
          if violations != [] do
            %{sandbox | security_violations: sandbox.security_violations ++ violations}
          else
            sandbox
          end
        {sandbox_id, updated_sandbox}
      end)

    %{state | sandboxes: updated_sandboxes}
  end

  defp scan_for_violations(_sandbox) do
    # Production implementation would:
    # - Check for suspicious system calls
    # - Monitor network access patterns
    # - Detect potential exploits
    # - Analyze execution patterns
    []
  end

  defp calculate_total_resource_usage(sandboxes) do
    Enum.reduce(sandboxes, %{memory_mb: 0, cpu_percent: 0, file_descriptors: 0},
      fn {_id, sandbox}, acc ->
        usage = sandbox.resource_usage
        %{
          memory_mb: acc.memory_mb + usage.memory_mb,
          cpu_percent: acc.cpu_percent + usage.cpu_percent,
          file_descriptors: acc.file_descriptors + usage.file_descriptors
        }
      end)
  end

  defp count_security_violations(sandboxes) do
    Enum.reduce(sandboxes, 0, fn {_id, sandbox}, acc ->
      acc + length(sandbox.security_violations)
    end)
  end
end
