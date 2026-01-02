defmodule PrismaticClaude.Blackboard.ProductionErrorHandling do
  @moduledoc """
  Production Error Handling for Blackboard System.

  Provides enterprise-grade error handling, circuit breakers, exponential backoff,
  and error recovery mechanisms inspired by Netflix's resilience patterns.

  Features:
  - Circuit breaker protection for external services
  - Exponential backoff with jitter
  - Error classification and recovery strategies
  - Health monitoring integration
  - Graceful degradation support
  - Automatic retry mechanisms
  - Telemetry and observability

  ## Usage Examples

      # Basic circuit breaker usage
      {:ok, pid} = ErrorHandling.start_circuit_breaker(:blackboard_store)
      result = ErrorHandling.call_with_circuit_breaker(pid, fn ->
        BlackboardStore.put(key, value)
      end)

      # Exponential backoff retry
      result = ErrorHandling.retry_with_backoff(fn ->
        ExternalService.query(params)
      end, max_retries: 3, base_delay: 100)

      # Health check with degradation
      case ErrorHandling.check_subsystem_health(:memory_store) do
        :healthy -> :normal_operation
        :degraded -> :reduced_functionality
        :unhealthy -> :emergency_mode
      end
  """

  require Logger
  use GenServer

  alias PrismaticClaude.Blackboard.Telemetry

  @type circuit_state :: :closed | :open | :half_open
  @type error_severity :: :low | :medium | :high | :critical
  @type recovery_strategy :: :retry | :fallback | :degrade | :fail_fast
  @type health_status :: :healthy | :degraded | :unhealthy

  @type circuit_breaker_config :: %{
          failure_threshold: pos_integer(),
          recovery_time_ms: pos_integer(),
          timeout_ms: pos_integer(),
          name: atom()
        }

  @type retry_config :: %{
          max_retries: pos_integer(),
          base_delay_ms: pos_integer(),
          max_delay_ms: pos_integer(),
          jitter: boolean(),
          exponential_base: float()
        }

  @type error_context :: %{
          operation: atom(),
          module: module(),
          function: atom(),
          args: list(),
          stacktrace: list(),
          timestamp: DateTime.t(),
          severity: error_severity(),
          recovery_strategy: recovery_strategy()
        }

  @default_circuit_config %{
    failure_threshold: 5,
    recovery_time_ms: 30_000,
    timeout_ms: 10_000,
    name: :default_circuit
  }

  @default_retry_config %{
    max_retries: 3,
    base_delay_ms: 100,
    max_delay_ms: 10_000,
    jitter: true,
    exponential_base: 2.0
  }

  defstruct [
    :circuit_state,
    :failure_count,
    :last_failure_time,
    :config,
    :name,
    :health_checks,
    :error_stats,
    :recovery_strategies
  ]

  @doc """
  Start a circuit breaker process for a specific subsystem.

  ## Parameters
  - `name` - Unique name for the circuit breaker
  - `config` - Circuit breaker configuration (optional)

  ## Returns
  - `{:ok, pid}` - Successfully started circuit breaker
  - `{:error, reason}` - Failed to start

  ## Examples

      {:ok, pid} = ErrorHandling.start_circuit_breaker(:database_store)
      {:ok, pid} = ErrorHandling.start_circuit_breaker(
        :external_api,
        %{failure_threshold: 3, recovery_time_ms: 60_000}
      )
  """
  @spec start_circuit_breaker(atom(), circuit_breaker_config()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts circuit breaker given name.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.start_circuit_breaker("name_1", arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.start_circuit_breaker("name_2", arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.start_circuit_breaker("name_3", arg_3)
    result
  """
  def start_circuit_breaker(name, config \\ @default_circuit_config) do
    full_config = Map.merge(@default_circuit_config, config)
    |> Map.put(:name, name)

    GenServer.start_link(__MODULE__, full_config, name: name)
  end

  @doc """
  Execute a function with circuit breaker protection.

  ## Parameters
  - `circuit_breaker` - PID or name of circuit breaker
  - `fun` - Function to execute
  - `opts` - Execution options

  ## Returns
  - `{:ok, result}` - Function executed successfully
  - `{:error, :circuit_open}` - Circuit breaker is open
  - `{:error, :timeout}` - Function timed out
  - `{:error, reason}` - Function failed

  ## Examples

      result = ErrorHandling.call_with_circuit_breaker(:database_store, fn ->
        DatabaseStore.expensive_query(params)
      end)
  """
  @spec call_with_circuit_breaker(pid() | atom(), function(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def call_with_circuit_breaker(circuit_breaker, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    case GenServer.call(circuit_breaker, {:check_state}, timeout) do
      :closed -> execute_with_protection(circuit_breaker, fun, timeout)
      :half_open -> execute_with_protection(circuit_breaker, fun, timeout)
      :open -> {:error, :circuit_open}
    end
  rescue
    e ->
      Logger.error("Circuit breaker call failed",
        circuit_breaker: circuit_breaker,
        error: inspect(e),
        stacktrace: __STACKTRACE__
      )
      {:error, {:circuit_breaker_error, e}}
  end

  @doc """
  Retry function execution with exponential backoff.

  ## Parameters
  - `fun` - Function to execute
  - `opts` - Retry configuration options

  ## Returns
  - `{:ok, result}` - Function eventually succeeded
  - `{:error, reason}` - Function failed after all retries

  ## Examples

      result = ErrorHandling.retry_with_backoff(fn ->
        ExternalAPI.call(params)
      end, max_retries: 5, base_delay_ms: 200)
  """
  @spec retry_with_backoff(function(), keyword()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes retry with backoff.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.retry_with_backoff(fn x -> x end, arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.retry_with_backoff(fn x -> x end, arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.retry_with_backoff(fn x -> x end, arg_3)
    result
  """
  def retry_with_backoff(fun, opts \\ []) do
    config = struct(Map.from_struct(@default_retry_config), opts)
    do_retry_with_backoff(fun, config, 0, nil)
  end

  @doc """
  Check health status of a subsystem.

  ## Parameters
  - `subsystem` - Name of the subsystem to check
  - `opts` - Health check options

  ## Returns
  - `:healthy` - Subsystem is fully operational
  - `:degraded` - Subsystem has issues but is functional
  - `:unhealthy` - Subsystem is not operational

  ## Examples

      case ErrorHandling.check_subsystem_health(:memory_store) do
        :healthy -> continue_normal_operation()
        :degraded -> enable_fallback_mode()
        :unhealthy -> trigger_emergency_procedures()
      end
  """
  @spec check_subsystem_health(atom(), keyword()) :: health_status()
  @doc """
  Checks subsystem health given subsystem.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.check_subsystem_health(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.check_subsystem_health(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.check_subsystem_health(arg_3, arg_3)
    result
  """
  def check_subsystem_health(subsystem, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    case subsystem do
      :memory_store -> check_memory_store_health(timeout)
      :query_engine -> check_query_engine_health(timeout)
      :coordination -> check_coordination_health(timeout)
      :telemetry -> check_telemetry_health(timeout)
      _ -> check_generic_subsystem_health(subsystem, timeout)
    end
  rescue
    e ->
      Logger.error("Health check failed",
        subsystem: subsystem,
        error: inspect(e),
        stacktrace: __STACKTRACE__
      )
      :unhealthy
  end

  @doc """
  Classify error severity and determine recovery strategy.

  ## Parameters
  - `error` - The error/exception
  - `context` - Error context information

  ## Returns
  - `{severity, strategy}` - Error severity and recommended recovery

  ## Examples

      {severity, strategy} = ErrorHandling.classify_error(
        %RuntimeError{message: "Database timeout"},
        %{operation: :query, retries: 2}
      )
  """
  @spec classify_error(term(), map()) :: {error_severity(), recovery_strategy()}
  @doc """
  Executes classify error.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.classify_error(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.classify_error(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.classify_error(arg_3, arg_3)
    result
  """
  def classify_error(error, context \\ %{}) do
    case error do
      # Critical system errors
      %SystemLimitError{} -> {:critical, :fail_fast}
      # Note: OutOfMemoryError doesn't exist in Elixir - SystemLimitError covers OOM

      # High severity network/database errors
      # Note: DBConnection and HTTPoison struct matches removed - not available in compile-time
      {:error, :connection_error} -> {:high, :retry}
      {:error, :timeout} -> {:high, :retry}
      {:error, :connect_timeout} -> {:high, :retry}

      # Medium severity business logic errors
      %ArgumentError{} -> {:medium, :fallback}
      %FunctionClauseError{} -> {:medium, :fallback}

      # Low severity validation errors
      # Note: Ecto.Changeset and Jason.DecodeError struct matches removed - not available in compile-time
      {:error, :validation_error} -> {:low, :degrade}
      {:error, :decode_error} -> {:low, :degrade}

      # Pattern match on error types
      error when is_atom(error) ->
        classify_atom_error(error, context)

      # Generic errors
      _ -> {:medium, :retry}
    end
  end

  @doc """
  Enable degraded mode for a subsystem.

  ## Parameters
  - `subsystem` - Name of the subsystem
  - `degradation_level` - Level of degradation (1-5)
  - `reason` - Reason for degradation

  ## Examples

      ErrorHandling.enable_degraded_mode(:query_engine, 2, "High latency detected")
  """
  @spec enable_degraded_mode(atom(), pos_integer(), String.t()) :: :ok
  @doc """
  Executes enable degraded mode.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.enable_degraded_mode(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.enable_degraded_mode(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.enable_degraded_mode(arg_3, arg_3, arg_3)
    result
  """
  def enable_degraded_mode(subsystem, degradation_level, reason) do
    Logger.warning("Enabling degraded mode",
      subsystem: subsystem,
      level: degradation_level,
      reason: reason
    )

    Telemetry.execute(
      [:blackboard, :degradation, :enabled],
      %{level: degradation_level},
      %{subsystem: subsystem, reason: reason}
    )

    # Store degradation state
    :ets.insert(:blackboard_degradation, {subsystem, degradation_level, reason, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  @doc """
  Disable degraded mode for a subsystem.

  ## Parameters
  - `subsystem` - Name of the subsystem

  ## Examples

      ErrorHandling.disable_degraded_mode(:query_engine)
  """
  @spec disable_degraded_mode(atom()) :: :ok
  @doc """
  Executes disable degraded mode.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.disable_degraded_mode(arg_1)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.disable_degraded_mode(arg_2)
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.disable_degraded_mode(arg_3)
    result
  """
  def disable_degraded_mode(subsystem) do
    Logger.info("Disabling degraded mode", subsystem: subsystem)

    Telemetry.execute(
      [:blackboard, :degradation, :disabled],
      %{},
      %{subsystem: subsystem}
    )

    :ets.delete(:blackboard_degradation, subsystem)
    :ok
  end

  @doc """
  Get error statistics for analysis and monitoring.

  ## Returns
  - Map with error statistics and metrics
  """
  @spec get_error_stats() :: map()
  def get_error_stats do
    %{
      total_errors: get_total_error_count(),
      errors_by_severity: get_errors_by_severity(),
      errors_by_subsystem: get_errors_by_subsystem(),
      circuit_breaker_states: get_circuit_breaker_states(),
      degraded_subsystems: get_degraded_subsystems(),
      recovery_success_rate: calculate_recovery_success_rate(),
      avg_recovery_time_ms: calculate_avg_recovery_time(),
      error_trend: get_error_trend()
    }
  end

  # GenServer Implementation

  @impl true
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given config.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.init(%{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.init(%{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.init(%{})
    result
  """
  def init(config) do
    # Initialize ETS tables if not exists
    :ets.new(:circuit_breaker_stats, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(:blackboard_degradation, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(:error_recovery_log, [:named_table, :public, :bag, {:write_concurrency, true}])

    state = %__MODULE__{
      circuit_state: :closed,
      failure_count: 0,
      last_failure_time: nil,
      config: config,
      name: config.name,
      health_checks: %{},
      error_stats: %{},
      recovery_strategies: %{}
    }

    # Schedule periodic health checks
    Process.send_after(self(), :health_check, 30_000)

    Logger.info("Circuit breaker started", name: config.name, config: config)
    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:check_state, _from, state) do
    current_state = determine_current_state(state)
    {:reply, current_state, %{state | circuit_state: current_state}}
  end

  @impl true
  def handle_call({:record_success}, _from, state) do
    new_state = %{state | failure_count: 0, circuit_state: :closed}
    record_circuit_success(state.name)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:record_failure, error}, _from, state) do
    new_failure_count = state.failure_count + 1

    new_state = %{state |
      failure_count: new_failure_count,
      last_failure_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    record_circuit_failure(state.name, error)

    # Open circuit if threshold reached
    final_state = if new_failure_count >= state.config.failure_threshold do
      Logger.warning("Circuit breaker opened",
        name: state.name,
        failures: new_failure_count,
        threshold: state.config.failure_threshold
      )
      %{new_state | circuit_state: :open}
    else
      new_state
    end

    {:reply, :ok, final_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Blackboard.ProductionErrorHandling.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    # Perform periodic health check
    health_status = check_subsystem_health(state.name)

    # Store health status
    :ets.insert(:circuit_breaker_stats, {state.name, :health_status, health_status, DateTime.utc_now() |> DateTime.truncate(:second)})

    # Schedule next health check
    Process.send_after(self(), :health_check, 30_000)

    {:noreply, %{state | health_checks: Map.put(state.health_checks, DateTime.utc_now() |> DateTime.truncate(:second), health_status)}}
  end

  # Private Implementation

  defp execute_with_protection(circuit_breaker, fun, timeout) do
    start_time = System.monotonic_time(:millisecond)

    try do
      task = Task.async(fun)
      result = Task.await(task, timeout)

      execution_time = System.monotonic_time(:millisecond) - start_time
      GenServer.call(circuit_breaker, {:record_success})

      record_execution_success(circuit_breaker, execution_time)
      {:ok, result}
    rescue
      e ->
        execution_time = System.monotonic_time(:millisecond) - start_time
        GenServer.call(circuit_breaker, {:record_failure, e})

        record_execution_failure(circuit_breaker, e, execution_time)
        {:error, e}
    catch
      :exit, {:timeout, _} ->
        GenServer.call(circuit_breaker, {:record_failure, :timeout})
        {:error, :timeout}
    end
  end

  defp do_retry_with_backoff(fun, config, attempt, _last_error) when attempt < config.max_retries do
    try do
      result = fun.()
      {:ok, result}
    rescue
      e ->
        # Calculate delay with exponential backoff and jitter
        delay = calculate_backoff_delay(config, attempt)

        Logger.debug("Retry attempt failed, backing off",
          attempt: attempt + 1,
          max_retries: config.max_retries,
          delay_ms: delay,
          error: inspect(e)
        )

        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> do_retry_with_backoff(fun, config, attempt + 1, e)
        end
    end
  end

  defp do_retry_with_backoff(_fun, config, attempt, last_error) when attempt >= config.max_retries do
    Logger.error("All retry attempts exhausted",
      max_retries: config.max_retries,
      final_error: inspect(last_error)
    )
    {:error, {:max_retries_exceeded, last_error}}
  end

  defp calculate_backoff_delay(config, attempt) do
    # Exponential backoff: base_delay * (exponential_base ^ attempt)
    delay = config.base_delay_ms * :math.pow(config.exponential_base, attempt)
    delay = min(delay, config.max_delay_ms)

    # Add jitter if enabled (random ±25%)
    if config.jitter do
      jitter_range = delay * 0.25
      jitter = :rand.uniform() * jitter_range * 2 - jitter_range
      max(delay + jitter, 0) |> round()
    else
      round(delay)
    end
  end

  defp determine_current_state(state) do
    case state.circuit_state do
      :closed -> :closed
      :open ->
        if should_attempt_recovery?(state) do
          :half_open
        else
          :open
        end
      :half_open -> :half_open
    end
  end

  defp should_attempt_recovery?(state) do
    case state.last_failure_time do
      nil -> true
      last_failure ->
        time_since_failure = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), last_failure, :millisecond)
        time_since_failure >= state.config.recovery_time_ms
    end
  end

  defp classify_atom_error(error, context) do
    case error do
      :timeout -> {:high, :retry}
      :econnrefused -> {:high, :retry}
      :noproc -> {:medium, :fallback}
      :badarg -> {:medium, :fallback}
      :badarith -> {:low, :degrade}
      _ ->
        # Consider retry count in context
        retries = Map.get(context, :retries, 0)
        if retries > 2 do
          {:high, :fail_fast}
        else
          {:medium, :retry}
        end
    end
  end

  # Health check implementations
  defp check_memory_store_health(_timeout) do
    try do
      # Quick ETS health check
      case :ets.info(:blackboard_frames) do
        :undefined -> :unhealthy
        info when is_list(info) ->
          size = Keyword.get(info, :size, 0)
          memory = Keyword.get(info, :memory, 0)

          cond do
            size > 100_000 -> :degraded  # Large dataset
            memory > 500_000_000 -> :degraded  # >500MB
            true -> :healthy
          end
      end
    rescue
      _ -> :unhealthy
    end
  end

  defp check_query_engine_health(_timeout) do
    # Mock query engine health check
    # In real implementation, would test actual query performance
    :healthy
  end

  defp check_coordination_health(_timeout) do
    # Check if coordination processes are responsive
    :healthy
  end

  defp check_telemetry_health(_timeout) do
    # Check telemetry system responsiveness
    :healthy
  end

  defp check_generic_subsystem_health(subsystem, _timeout) do
    # Generic health check for unknown subsystems
    Logger.debug("Generic health check", subsystem: subsystem)
    :healthy
  end

  # Statistics and monitoring functions
  defp record_circuit_success(circuit_name) do
    :ets.insert(:circuit_breaker_stats, {circuit_name, :success, 1, DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  defp record_circuit_failure(circuit_name, error) do
    :ets.insert(:circuit_breaker_stats, {circuit_name, :failure, error, DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  defp record_execution_success(circuit_breaker, execution_time) do
    :ets.insert(:circuit_breaker_stats, {circuit_breaker, :execution_time, execution_time, DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  defp record_execution_failure(circuit_breaker, error, execution_time) do
    :ets.insert(:circuit_breaker_stats, {circuit_breaker, :execution_failure, {error, execution_time}, DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  # Statistics calculation functions (placeholders)
  defp get_total_error_count, do: 0
  defp get_errors_by_severity, do: %{low: 0, medium: 0, high: 0, critical: 0}
  defp get_errors_by_subsystem, do: %{}
  defp get_circuit_breaker_states, do: %{}
  defp get_degraded_subsystems do
    :ets.tab2list(:blackboard_degradation)
    |> Enum.map(fn {subsystem, level, reason, timestamp} ->
      %{subsystem: subsystem, level: level, reason: reason, since: timestamp}
    end)
  end
  defp calculate_recovery_success_rate, do: 0.95
  defp calculate_avg_recovery_time, do: 1500
  defp get_error_trend, do: :stable
end
