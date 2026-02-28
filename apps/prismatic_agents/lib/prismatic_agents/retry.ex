defmodule PrismaticAgents.Retry do
  @moduledoc """
  Agent timeout and retry logic with exponential backoff for Prismatic Agents.

  Provides configurable timeout handling and retry logic with exponential backoff,
  jitter, and circuit breaker integration for resilient agent operations.

  ## Features

  - **Configurable Timeouts**: Per-agent-type timeout configuration
  - **Exponential Backoff**: Delays increase exponentially (1s, 2s, 4s, 8s, ...)
  - **Jitter**: Random variation (0-100%) to prevent thundering herd
  - **Circuit Breaker Integration**: Works with Prismatic.CircuitBreaker
  - **Telemetry Events**: Comprehensive metrics for monitoring retry behavior

  ## Configuration

      config :prismatic_agents, PrismaticAgents.Retry,
        default_timeout: 30_000,
        default_max_retries: 3,
        default_base_delay: 1_000,
        default_max_delay: 30_000,
        default_jitter: 0.5,
        agent_timeouts: %{
          "osint" => 60_000,
          "analysis" => 45_000,
          "intelligence" => 90_000
        }

  ## Usage

      # Basic retry with defaults
      PrismaticAgents.Retry.with_retry(fn ->
        {:ok, perform_agent_task()}
      end)

      # Custom retry configuration
      PrismaticAgents.Retry.with_retry(
        fn -> risky_operation() end,
        max_retries: 5,
        base_delay: 500,
        timeout: 60_000
      )

      # With circuit breaker integration
      PrismaticAgents.Retry.with_retry_and_circuit_breaker(
        :agent_service,
        fn -> agent_operation() end
      )

  ## Telemetry Events

  - `[:prismatic_agents, :retry, :attempt]` - Each retry attempt
  - `[:prismatic_agents, :retry, :success]` - Successful operation
  - `[:prismatic_agents, :retry, :failure]` - Operation failed after all retries
  - `[:prismatic_agents, :retry, :timeout]` - Operation timed out
  - `[:prismatic_agents, :retry, :circuit_open]` - Circuit breaker prevented operation

  ## Examples

      iex> PrismaticAgents.Retry.with_retry(fn -> {:ok, "success"} end)
      {:ok, "success"}

      iex> PrismaticAgents.Retry.with_retry(fn -> {:error, :temporary} end, max_retries: 1)
      {:error, :max_retries_exceeded}

  """

  require Logger

  @type result :: {:ok, term()} | {:error, term()}
  @type retry_fun :: (-> result())
  @type retry_opts :: [
          max_retries: non_neg_integer(),
          base_delay: pos_integer(),
          max_delay: pos_integer(),
          timeout: pos_integer(),
          jitter: float(),
          agent_type: String.t(),
          retryable_errors: [atom()]
        ]

  # Default configuration values
  @default_timeout 30_000
  @default_max_retries 3
  @default_base_delay 1_000
  @default_max_delay 30_000
  @default_jitter 0.5

  # Default retryable errors
  @default_retryable_errors [
    :timeout,
    :connection_refused,
    :econnrefused,
    :nxdomain,
    :closed,
    :socket_closed_remotely,
    :ehostunreach,
    :enetunreach,
    :temporary_failure,
    :service_unavailable,
    :agent_busy,
    :overloaded
  ]

  defmodule Config do
    @moduledoc """
    Retry configuration struct with validation.
    """

    @enforce_keys [:max_retries, :base_delay, :max_delay, :timeout, :jitter]
    defstruct [
      :max_retries,
      :base_delay,
      :max_delay,
      :timeout,
      :jitter,
      :agent_type,
      :retryable_errors
    ]

    @type t :: %__MODULE__{
            max_retries: non_neg_integer(),
            base_delay: pos_integer(),
            max_delay: pos_integer(),
            timeout: pos_integer(),
            jitter: float(),
            agent_type: String.t() | nil,
            retryable_errors: [atom()]
          }
  end

  @doc """
  Executes a function with retry logic and exponential backoff.

  Retries the function up to `max_retries` times with exponentially
  increasing delays and jitter. Returns the first successful result
  or an error after all attempts are exhausted.

  ## Options

  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:base_delay` - Base delay in milliseconds (default: 1000)
  - `:max_delay` - Maximum delay cap in milliseconds (default: 30000)
  - `:timeout` - Timeout per attempt in milliseconds (default: 30000)
  - `:jitter` - Jitter factor 0.0-1.0 (default: 0.5)
  - `:agent_type` - Agent type for type-specific timeouts
  - `:retryable_errors` - List of error atoms that trigger retry

  ## Examples

      PrismaticAgents.Retry.with_retry(fn ->
        case perform_operation() do
          {:ok, result} -> {:ok, result}
          {:error, :timeout} -> {:error, :timeout}
        end
      end, max_retries: 5, timeout: 60_000)

  """
  @spec with_retry(retry_fun(), retry_opts()) :: result()
  def with_retry(fun, opts \\ []) when is_function(fun, 0) do
    config = build_config(opts)
    start_time = System.monotonic_time(:millisecond)

    do_retry(fun, config, 0, start_time)
  end

  @doc """
  Executes a function with retry logic and circuit breaker protection.

  Combines circuit breaker protection with retry logic for maximum resilience.
  If the circuit is open, immediately returns error without retrying.

  ## Examples

      PrismaticAgents.Retry.with_retry_and_circuit_breaker(
        :agent_service,
        fn -> agent_operation() end,
        max_retries: 3
      )

  """
  @spec with_retry_and_circuit_breaker(atom(), retry_fun(), retry_opts()) :: result()
  def with_retry_and_circuit_breaker(circuit_name, fun, opts \\ [])
      when is_atom(circuit_name) and is_function(fun, 0) do
    # Check if circuit breaker module is available and started
    case check_circuit_breaker_status(circuit_name) do
      :closed ->
        # Circuit is closed, proceed with retry
        with_retry(
          fn ->
            execute_with_circuit_breaker(circuit_name, fun)
          end,
          opts
        )

      :open ->
        # Circuit is open, immediately return error
        Logger.warning("[AgentRetry] Circuit breaker OPEN for #{circuit_name}, skipping retry")

        emit_telemetry(:circuit_open, %{}, %{
          circuit: circuit_name,
          reason: :circuit_open
        })

        {:error, :circuit_open}

      :half_open ->
        # Circuit is half-open, allow single attempt
        Logger.info("[AgentRetry] Circuit breaker HALF-OPEN for #{circuit_name}, testing recovery")

        with_retry(
          fn ->
            execute_with_circuit_breaker(circuit_name, fun)
          end,
          Keyword.put(opts, :max_retries, 0)
        )

      {:error, :not_found} ->
        # Circuit breaker not installed, proceed with retry only
        Logger.debug("[AgentRetry] Circuit breaker not found for #{circuit_name}, using retry only")
        with_retry(fun, opts)
    end
  end

  @doc """
  Executes a function with timeout handling.

  Wraps the function execution with a timeout, returning `{:error, :timeout}`
  if the operation exceeds the specified timeout.

  ## Examples

      PrismaticAgents.Retry.execute_with_timeout(fn ->
        slow_operation()
      end, 5_000)

  """
  @spec execute_with_timeout(retry_fun(), pos_integer()) :: result()
  def execute_with_timeout(fun, timeout) when is_function(fun, 0) and timeout > 0 do
    task =
      Task.async(fn ->
        try do
          fun.()
        catch
          kind, reason ->
            {:error, {kind, reason, __STACKTRACE__}}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, result} ->
        result

      nil ->
        emit_telemetry(:timeout, %{timeout_ms: timeout}, %{})
        {:error, :timeout}
    end
  end

  @doc """
  Calculates exponential backoff delay with jitter.

  Returns delay in milliseconds for the given attempt number.
  Uses full jitter strategy (0 to 2 * base_delay * 2^attempt).

  ## Examples

      iex> PrismaticAgents.Retry.calculate_delay(%Config{base_delay: 1000, max_delay: 30000, jitter: 0.5}, 0)
      # Returns delay between 500-1500ms

      iex> PrismaticAgents.Retry.calculate_delay(%Config{base_delay: 1000, max_delay: 30000, jitter: 0.5}, 2)
      # Returns delay between 2000-6000ms (capped at max_delay)

  """
  @spec calculate_delay(Config.t(), non_neg_integer()) :: pos_integer()
  def calculate_delay(%Config{} = config, attempt) do
    # Exponential backoff: base_delay * 2^attempt
    base = config.base_delay * :math.pow(2, attempt)

    # Cap at max_delay
    capped = min(base, config.max_delay)

    # Apply jitter: random value between (1 - jitter) * capped and (1 + jitter) * capped
    jitter_range = capped * config.jitter
    min_delay = max(trunc(capped - jitter_range), 1)
    max_delay = trunc(capped + jitter_range)

    # Generate random delay within jitter range
    if min_delay >= max_delay do
      min_delay
    else
      min_delay + :rand.uniform(max_delay - min_delay)
    end
  end

  @doc """
  Checks if an error is retryable based on configuration.

  ## Examples

      iex> PrismaticAgents.Retry.retryable_error?(:timeout, [:timeout, :connection_refused])
      true

      iex> PrismaticAgents.Retry.retryable_error?(:not_found, [:timeout, :connection_refused])
      false

  """
  @spec retryable_error?(term(), [atom()]) :: boolean()
  def retryable_error?(error, retryable_errors) when is_list(retryable_errors) do
    case error do
      atom when is_atom(atom) ->
        atom in retryable_errors

      {:error, reason} when is_atom(reason) ->
        reason in retryable_errors

      _ ->
        false
    end
  end

  @doc """
  Gets the configured timeout for a specific agent type.

  Returns the type-specific timeout if configured, otherwise the default timeout.

  ## Examples

      iex> PrismaticAgents.Retry.get_agent_timeout("osint")
      60_000

      iex> PrismaticAgents.Retry.get_agent_timeout("unknown_type")
      30_000  # default

  """
  @spec get_agent_timeout(String.t() | nil) :: pos_integer()
  def get_agent_timeout(nil), do: get_default_timeout()

  def get_agent_timeout(agent_type) when is_binary(agent_type) do
    app_config = Application.get_env(:prismatic_agents, __MODULE__, [])
    agent_timeouts = Keyword.get(app_config, :agent_timeouts, %{})

    Map.get(agent_timeouts, agent_type, get_default_timeout())
  end

  # Private Functions

  defp do_retry(_fun, config, attempt, start_time) when attempt > config.max_retries do
    total_duration = System.monotonic_time(:millisecond) - start_time

    Logger.error(
      "[AgentRetry] Max retries (#{config.max_retries}) exceeded after #{total_duration}ms"
    )

    emit_telemetry(:failure, %{
      total_duration_ms: total_duration,
      attempts: attempt
    }, %{
      reason: :max_retries_exceeded,
      agent_type: config.agent_type
    })

    {:error, :max_retries_exceeded}
  end

  defp do_retry(fun, config, attempt, start_time) do
    # Apply delay for retries (not first attempt)
    if attempt > 0 do
      delay = calculate_delay(config, attempt - 1)

      Logger.debug("[AgentRetry] Retry attempt #{attempt}/#{config.max_retries}, waiting #{delay}ms")

      emit_telemetry(:attempt, %{
        attempt: attempt,
        delay_ms: delay
      }, %{
        agent_type: config.agent_type
      })

      # Use receive-based delay to allow message handling
      apply_delay(delay)
    end

    # Execute with timeout
    result = execute_with_timeout(fun, config.timeout)

    case result do
      {:ok, value} ->
        total_duration = System.monotonic_time(:millisecond) - start_time

        emit_telemetry(:success, %{
          total_duration_ms: total_duration,
          attempts: attempt + 1
        }, %{
          agent_type: config.agent_type
        })

        {:ok, value}

      {:error, reason} ->
        if retryable_error?(reason, config.retryable_errors) do
          Logger.warning(
            "[AgentRetry] Retryable error: #{inspect(reason)}, attempt #{attempt + 1}/#{config.max_retries + 1}"
          )

          do_retry(fun, config, attempt + 1, start_time)
        else
          total_duration = System.monotonic_time(:millisecond) - start_time

          Logger.warning("[AgentRetry] Non-retryable error: #{inspect(reason)}")

          emit_telemetry(:failure, %{
            total_duration_ms: total_duration,
            attempts: attempt + 1
          }, %{
            reason: reason,
            agent_type: config.agent_type
          })

          {:error, reason}
        end
    end
  end

  defp apply_delay(delay_ms) do
    # Use receive with timeout instead of Process.sleep to allow message handling
    ref = make_ref()
    Process.send_after(self(), {__MODULE__, :delay_complete, ref}, delay_ms)

    receive do
      {__MODULE__, :delay_complete, ^ref} -> :ok
    after
      # Safety timeout slightly longer than delay
      delay_ms + 100 -> :ok
    end
  end

  defp build_config(opts) do
    app_config = Application.get_env(:prismatic_agents, __MODULE__, [])
    agent_type = Keyword.get(opts, :agent_type)

    %Config{
      max_retries: Keyword.get(opts, :max_retries,
                     Keyword.get(app_config, :default_max_retries, @default_max_retries)),
      base_delay: Keyword.get(opts, :base_delay,
                    Keyword.get(app_config, :default_base_delay, @default_base_delay)),
      max_delay: Keyword.get(opts, :max_delay,
                   Keyword.get(app_config, :default_max_delay, @default_max_delay)),
      timeout: Keyword.get(opts, :timeout, get_agent_timeout(agent_type)),
      jitter: Keyword.get(opts, :jitter,
                Keyword.get(app_config, :default_jitter, @default_jitter)),
      agent_type: agent_type,
      retryable_errors: Keyword.get(opts, :retryable_errors,
                          Keyword.get(app_config, :retryable_errors, @default_retryable_errors))
    }
  end

  defp get_default_timeout do
    app_config = Application.get_env(:prismatic_agents, __MODULE__, [])
    Keyword.get(app_config, :default_timeout, @default_timeout)
  end

  defp check_circuit_breaker_status(circuit_name) do
    # Try to check circuit breaker status using dynamic module check
    if Code.ensure_loaded?(Prismatic.CircuitBreaker) and
       function_exported?(Prismatic.CircuitBreaker, :status, 1) do
      try do
        apply(Prismatic.CircuitBreaker, :status, [circuit_name])
      rescue
        _ -> {:error, :not_found}
      catch
        :exit, _ -> {:error, :not_found}
      end
    else
      {:error, :not_found}
    end
  end

  defp execute_with_circuit_breaker(circuit_name, fun) do
    # Execute through circuit breaker if available
    if Code.ensure_loaded?(Prismatic.CircuitBreaker) and
       function_exported?(Prismatic.CircuitBreaker, :call, 2) do
      try do
        apply(Prismatic.CircuitBreaker, :call, [circuit_name, fun])
      rescue
        e ->
          Logger.error("[AgentRetry] Circuit breaker call failed: #{inspect(e)}")
          {:error, :circuit_breaker_error}
      catch
        :exit, reason ->
          Logger.error("[AgentRetry] Circuit breaker exit: #{inspect(reason)}")
          {:error, :circuit_breaker_error}
      end
    else
      # Fallback: execute function directly when circuit breaker not available
      fun.()
    end
  end

  defp emit_telemetry(event_type, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_agents, :retry, event_type],
      Map.put(measurements, :timestamp, System.system_time()),
      metadata
    )
  end
end
