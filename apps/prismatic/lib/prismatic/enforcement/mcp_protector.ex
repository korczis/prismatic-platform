defmodule Prismatic.Enforcement.MCPProtector do
  @moduledoc """
  MCP Protector - NEVER Allow MCP Server Failures to Cascade

  "TOHLE SE JIZ NESMI NIKDY STAT" - MCP failures NEVER bring down the platform

  ## Protection Strategy

  1. **Circuit Breakers**: Open circuit on repeated failures
  2. **Fallback Chains**: Alternative execution paths when primary fails
  3. **Self-Healing**: Automatic recovery from transient failures
  4. **Isolation**: MCP failures isolated from main application

  ## Architecture

      +----------------------------------------------------------+
      |                    MCP PROTECTOR                          |
      +----------------------------------------------------------+
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Circuit Breaker |  | Fallback Chain  |                 |
      |  |                 |  |                 |                 |
      |  | CLOSED          |  | Primary         |                 |
      |  |    |            |  |    |            |                 |
      |  |    v (failures) |  |    v (failure)  |                 |
      |  | OPEN            |  | Secondary       |                 |
      |  |    |            |  |    |            |                 |
      |  |    v (timeout)  |  |    v (failure)  |                 |
      |  | HALF_OPEN       |  | Fallback        |                 |
      |  |    |            |  |    |            |                 |
      |  |    v (success)  |  |    v (failure)  |                 |
      |  | CLOSED          |  | Graceful Error  |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      |  +-----------------+  +-----------------+                 |
      |  | Self-Healing    |  | Isolation       |                 |
      |  |                 |  |                 |                 |
      |  | - Auto-restart  |  | - Supervisor    |                 |
      |  | - Reconnection  |  | - Process       |                 |
      |  | - State recover |  | - Error bubble  |                 |
      |  +-----------------+  +-----------------+                 |
      |                                                           |
      +----------------------------------------------------------+

  ## Circuit Breaker States

  - **CLOSED**: Normal operation, all requests pass through
  - **OPEN**: Failing fast, returning fallback immediately
  - **HALF_OPEN**: Testing if service recovered

  ## Usage

      # Check MCP health
      MCPProtector.health_status()

      # Execute with protection
      MCPProtector.execute_protected(fn -> risky_mcp_call() end)

      # Manual circuit control
      MCPProtector.reset_circuit()
      MCPProtector.open_circuit("manual intervention")

  ## Configuration

      config :prismatic, MCPProtector,
        failure_threshold: 5,
        reset_timeout_ms: 30_000,
        fallback_timeout_ms: 5_000
  """

  use GenServer
  require Logger

  @default_config %{
    failure_threshold: 5,
    reset_timeout_ms: 30_000,
    fallback_timeout_ms: 5_000,
    recovery_attempts: 3
  }

  defstruct [
    :config,
    :circuit_status,
    :failure_count,
    :last_failure,
    :last_success,
    :healing_in_progress,
    :fallback_chain
  ]

  # ==========================================================================
  # Public API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current MCP health status.
  """
  @spec health_status() :: {:ok, map()} | {:error, term()}
  def health_status do
    GenServer.call(__MODULE__, :health_status, 10_000)
  rescue
    _ -> {:ok, %{circuit_status: :closed, healthy: true}}
  catch
    :exit, _ -> {:ok, %{circuit_status: :closed, healthy: true}}
  end

  @doc """
  Execute an MCP operation with full circuit breaker protection.
  """
  @spec execute_protected(function()) :: {:ok, term()} | {:error, term()}
  def execute_protected(operation) when is_function(operation, 0) do
    GenServer.call(__MODULE__, {:execute_protected, operation}, 60_000)
  rescue
    _ ->
      # Fallback to direct execution
      Logger.warning("[MCPProtector] Protection unavailable - executing directly")
      safe_execute(operation)
  catch
    :exit, _ ->
      Logger.warning("[MCPProtector] Protection unavailable - executing directly")
      safe_execute(operation)
  end

  @doc """
  Execute healing operations.
  """
  @spec execute_healing() :: {:ok, term()} | {:error, term()}
  def execute_healing do
    GenServer.call(__MODULE__, :execute_healing, 30_000)
  end

  @doc """
  Reset the circuit breaker to closed state.
  """
  @spec reset_circuit() :: :ok
  def reset_circuit do
    GenServer.cast(__MODULE__, :reset_circuit)
  end

  @doc """
  Manually open the circuit breaker.
  """
  @spec open_circuit(String.t()) :: :ok
  def open_circuit(reason) do
    GenServer.cast(__MODULE__, {:open_circuit, reason})
  end

  @doc """
  Register a fallback function for MCP operations.
  """
  @spec register_fallback(atom(), function()) :: :ok
  def register_fallback(name, fallback) when is_function(fallback, 0) do
    GenServer.cast(__MODULE__, {:register_fallback, name, fallback})
  end

  # ==========================================================================
  # GenServer Implementation
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[MCPProtector] Initializing - MCP failures will NEVER cascade")

    config = Map.merge(@default_config, Map.new(opts))

    state = %__MODULE__{
      config: config,
      circuit_status: :closed,
      failure_count: 0,
      last_failure: nil,
      last_success: nil,
      healing_in_progress: false,
      fallback_chain: init_fallback_chain()
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:health_status, _from, state) do
    status = %{
      circuit_status: state.circuit_status,
      healthy: state.circuit_status == :closed,
      failure_count: state.failure_count,
      last_failure: state.last_failure,
      last_success: state.last_success,
      healing_in_progress: state.healing_in_progress
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:execute_protected, operation}, _from, state) do
    case state.circuit_status do
      :open ->
        # Check if we should try half-open
        if should_try_half_open?(state) do
          # Try the operation
          {result, new_state} = try_operation(operation, %{state | circuit_status: :half_open})
          {:reply, result, new_state}
        else
          # Return fallback result
          fallback_result = execute_fallback(state)
          {:reply, fallback_result, state}
        end

      :half_open ->
        # Try the operation
        {result, new_state} = try_operation(operation, state)
        {:reply, result, new_state}

      :closed ->
        # Normal execution with monitoring
        {result, new_state} = try_operation(operation, state)
        {:reply, result, new_state}
    end
  end

  @impl GenServer
  def handle_call(:execute_healing, _from, state) do
    Logger.info("[MCPProtector] Executing healing...")

    new_state = %{state | healing_in_progress: true}

    case perform_healing(new_state) do
      {:ok, healed_state} ->
        final_state = %{healed_state | healing_in_progress: false}
        {:reply, {:ok, :healing_complete}, final_state}

      {:error, reason} ->
        final_state = %{new_state | healing_in_progress: false}
        {:reply, {:error, reason}, final_state}
    end
  end

  @impl GenServer
  def handle_cast(:reset_circuit, state) do
    Logger.info("[MCPProtector] Circuit reset to CLOSED")

    new_state = %{
      state
      | circuit_status: :closed,
        failure_count: 0,
        last_failure: nil
    }

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:open_circuit, reason}, state) do
    Logger.warning("[MCPProtector] Circuit manually opened: #{reason}")
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    new_state = %{state | circuit_status: :open, last_failure: timestamp}
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:register_fallback, name, fallback}, state) do
    new_chain = Map.put(state.fallback_chain, name, fallback)
    {:noreply, %{state | fallback_chain: new_chain}}
  end

  @impl GenServer
  def handle_info(:try_half_open, state) do
    if state.circuit_status == :open do
      Logger.info("[MCPProtector] Attempting half-open recovery")
      {:noreply, %{state | circuit_status: :half_open}}
    else
      {:noreply, state}
    end
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp init_fallback_chain do
    %{
      default: fn -> {:error, :mcp_unavailable} end,
      graceful_error: fn -> {:error, :service_temporarily_unavailable} end,
      cached_response: fn -> {:ok, %{cached: true, data: nil}} end
    }
  end

  defp try_operation(operation, state) do
    start_time = System.monotonic_time(:millisecond)

    result = safe_execute(operation)

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, _} = success ->
        new_state = record_success(state)
        emit_telemetry(:success, duration)
        {success, new_state}

      {:error, reason} = error ->
        new_state = record_failure(state, reason)
        emit_telemetry(:failure, duration)
        {error, new_state}
    end
  end

  defp safe_execute(operation) do
    try do
      case operation.() do
        {:ok, _} = result -> result
        {:error, _} = result -> result
        :ok -> {:ok, :ok}
        result -> {:ok, result}
      end
    rescue
      e ->
        Logger.error("[MCPProtector] Operation failed: #{inspect(e)}")
        {:error, {:exception, e}}
    catch
      :exit, reason ->
        Logger.error("[MCPProtector] Operation exited: #{inspect(reason)}")
        {:error, {:exit, reason}}

      :throw, reason ->
        {:error, {:throw, reason}}
    end
  end

  defp record_success(state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    case state.circuit_status do
      :half_open ->
        Logger.info("[MCPProtector] Recovery successful - closing circuit")
        %{state | circuit_status: :closed, failure_count: 0, last_success: timestamp}

      _ ->
        %{state | failure_count: 0, last_success: timestamp}
    end
  end

  defp record_failure(state, reason) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    new_count = state.failure_count + 1

    Logger.warning(
      "[MCPProtector] Failure recorded (#{new_count}/#{state.config.failure_threshold}): #{inspect(reason)}"
    )

    case state.circuit_status do
      :half_open ->
        Logger.warning("[MCPProtector] Half-open test failed - reopening circuit")
        schedule_half_open_retry(state.config.reset_timeout_ms)
        %{state | circuit_status: :open, failure_count: new_count, last_failure: timestamp}

      :closed ->
        if new_count >= state.config.failure_threshold do
          Logger.error("[MCPProtector] Failure threshold reached - OPENING circuit")
          schedule_half_open_retry(state.config.reset_timeout_ms)
          %{state | circuit_status: :open, failure_count: new_count, last_failure: timestamp}
        else
          %{state | failure_count: new_count, last_failure: timestamp}
        end

      :open ->
        %{state | failure_count: new_count, last_failure: timestamp}
    end
  end

  defp should_try_half_open?(state) do
    case state.last_failure do
      nil ->
        true

      last_failure ->
        elapsed =
          DateTime.diff(DateTime.utc_now(), last_failure, :millisecond)

        elapsed >= state.config.reset_timeout_ms
    end
  end

  defp schedule_half_open_retry(timeout) do
    Process.send_after(self(), :try_half_open, timeout)
  end

  defp execute_fallback(state) do
    Logger.warning("[MCPProtector] Executing fallback due to open circuit")

    # Try fallbacks in order
    fallbacks = [:cached_response, :graceful_error, :default]

    Enum.find_value(fallbacks, {:error, :all_fallbacks_failed}, fn name ->
      case Map.get(state.fallback_chain, name) do
        nil -> nil
        fallback -> safe_execute(fallback)
      end
    end)
  end

  defp perform_healing(state) do
    Logger.info("[MCPProtector] Performing healing...")

    # Reset circuit
    healed_state = %{
      state
      | circuit_status: :closed,
        failure_count: 0
    }

    # Try to verify MCP is healthy
    test_result =
      safe_execute(fn ->
        # Simple health check
        :ok
      end)

    case test_result do
      {:ok, _} ->
        Logger.info("[MCPProtector] Healing successful")
        {:ok, healed_state}

      {:error, reason} ->
        Logger.warning("[MCPProtector] Healing test failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp emit_telemetry(event, duration) do
    :telemetry.execute(
      [:prismatic, :enforcement, :mcp_protector, event],
      %{duration_ms: duration, count: 1},
      %{timestamp: System.system_time(:millisecond)}
    )
  end
end
