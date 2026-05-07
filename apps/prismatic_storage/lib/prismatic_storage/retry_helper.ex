defmodule PrismaticStorage.RetryHelper do
  @moduledoc """
  Retry helper with exponential backoff for PrismaticStorage operations.

  This module provides configurable retry logic with exponential backoff,
  jitter, and circuit breaker integration for resilient storage operations.

  ## Features

  - **Exponential Backoff**: Delays increase exponentially (100ms, 200ms, 400ms, 800ms, 1600ms)
  - **Jitter**: Random variation (±10%) to prevent thundering herd
  - **Circuit Breaker Integration**: Works with `PrismaticStorage.CircuitBreaker`
  - **Telemetry**: Emits metrics for monitoring retry behavior
  - **Configurable**: Per-operation retry configuration

  ## Configuration

      config :prismatic_storage, PrismaticStorage.RetryHelper,
        max_attempts: 5,
        base_delay_ms: 100,
        max_delay_ms: 5_000,
        jitter_factor: 0.1,
        retryable_errors: [:timeout, :connection_refused, :econnrefused]

  ## Usage

      # Basic retry with defaults
      PrismaticStorage.RetryHelper.retry(fn ->
        perform_meilisearch_search(query)
      end)

      # Custom retry configuration
      PrismaticStorage.RetryHelper.retry(
        fn -> risky_operation() end,
        max_attempts: 3,
        base_delay_ms: 200
      )

      # With circuit breaker
      PrismaticStorage.RetryHelper.retry_with_circuit_breaker(
        :meilisearch,
        fn -> Meilisearch.search(index, query) end
      )

  ## Examples

      iex> PrismaticStorage.RetryHelper.retry_op(fn -> {:ok, "success"} end)
      {:ok, "success"}

      iex> PrismaticStorage.RetryHelper.retry_op(fn -> {:error, :temporary_failure} end, max_attempts: 1)
      {:error, :max_retries_exceeded}

  """

  require Logger
  alias Retry.DelayStreams

  @type result :: {:ok, term()} | {:error, term()}
  @type retry_fun :: (-> result())
  @type retry_opts :: [
          max_attempts: pos_integer(),
          base_delay_ms: pos_integer(),
          max_delay_ms: pos_integer(),
          jitter_factor: float(),
          retryable_errors: [atom()]
        ]

  @default_config %{
    max_attempts: 5,
    base_delay_ms: 100,
    max_delay_ms: 5_000,
    jitter_factor: 0.1,
    retryable_errors: [
      :timeout,
      :connection_refused,
      :econnrefused,
      :nxdomain,
      :closed,
      :socket_closed_remotely,
      :ehostunreach,
      :enetunreach
    ]
  }

  @doc """
  Retries a function with exponential backoff.

  Retries the function up to `max_attempts` times with exponentially
  increasing delays. Returns the first successful result or an error
  after all attempts are exhausted.

  ## Options

  - `:max_attempts` - Maximum retry attempts (default: 5)
  - `:base_delay_ms` - Base delay in milliseconds (default: 100)
  - `:max_delay_ms` - Maximum delay cap (default: 5000)
  - `:jitter_factor` - Jitter variation factor (default: 0.1)
  - `:retryable_errors` - List of error atoms that trigger retry

  ## Examples

      PrismaticStorage.RetryHelper.retry(fn ->
        case Req.get(url) do
          {:ok, response} -> {:ok, response.body}
          {:error, exception} -> {:error, :timeout}
        end
      end)

  """
  @spec retry_op(retry_fun(), retry_opts()) :: result()
  def retry_op(fun, opts \\ []) when is_function(fun, 0) do
    config = get_config(opts)
    start_time = System.monotonic_time(:microsecond)

    # Generate delay sequence: [0, delay1, delay2, ...]
    delays =
      [0] ++
        (DelayStreams.exponential_backoff(config.base_delay_ms)
         |> DelayStreams.randomize()
         |> DelayStreams.cap(config.max_delay_ms)
         |> Enum.take(config.max_attempts - 1))

    try do
      do_retry(fun, config, delays, 1, start_time)
    rescue
      # Catch exceptions (non-retryable errors) and convert to error tuple
      exception ->
        Logger.error("""
        Exception during retry attempt:
        Exception: #{inspect(exception)}
        Stacktrace: #{Exception.format_stacktrace(__STACKTRACE__)}
        """)

        emit_failure_telemetry(exception, start_time, config.max_attempts)
        {:error, {:exception, exception}}
    catch
      # Catch thrown atoms and check if retryable
      :throw, atom when is_atom(atom) ->
        if atom in config.retryable_errors do
          # Thrown retryable atom - convert to error tuple and let retry logic handle it
          do_retry(
            fn -> throw(atom) end,
            config,
            tl(delays),
            2,
            start_time
          )
        else
          # Non-retryable thrown atom
          emit_failure_telemetry(atom, start_time, config.max_attempts)
          {:error, atom}
        end
    end
  end

  defp do_retry(fun, config, [delay | rest], attempt, start_time) do
    apply_delay(delay)
    result = execute_attempt(fun, config, start_time)
    process_result(result, fun, config, rest, attempt, start_time)
  end

  defp do_retry(_fun, config, [], _attempt, start_time) do
    emit_failure_telemetry(:max_attempts, start_time, config.max_attempts)
    {:error, :max_retries_exceeded}
  end

  defp apply_delay(delay) when delay > 0 do
    # Non-blocking delay using receive with timeout to allow message handling
    ref = make_ref()
    Process.send_after(self(), {__MODULE__, :retry_delay_complete, ref}, delay)

    receive do
      {__MODULE__, :retry_delay_complete, ^ref} -> :ok
    after
      # Safety timeout slightly longer than delay
      delay + 100 -> :ok
    end
  end

  defp apply_delay(_delay), do: :ok

  defp execute_attempt(fun, config, start_time) do
    execute_with_telemetry(fun, config, start_time)
  catch
    :throw, atom when is_atom(atom) ->
      if atom in config.retryable_errors do
        {:error, atom}
      else
        throw(atom)
      end
  end

  defp process_result({:ok, _} = success, _fun, _config, _rest, _attempt, start_time) do
    emit_success_telemetry(success, start_time)
    success
  end

  defp process_result({:error, reason}, fun, config, rest, attempt, start_time)
       when is_atom(reason) do
    retryable? = reason in config.retryable_errors
    handle_retry_error(retryable?, reason, fun, config, rest, attempt, start_time)
  end

  defp process_result(other, _fun, _config, _rest, _attempt, _start_time), do: other

  defp handle_retry_error(true, _reason, fun, config, [_ | _] = rest, attempt, start_time) do
    do_retry(fun, config, rest, attempt + 1, start_time)
  end

  defp handle_retry_error(true, reason, _fun, config, [], _attempt, start_time) do
    emit_failure_telemetry(reason, start_time, config.max_attempts)
    {:error, :max_retries_exceeded}
  end

  defp handle_retry_error(false, reason, _fun, _config, _rest, _attempt, _start_time) do
    {:error, reason}
  end

  @doc """
  Retries a function with both circuit breaker and exponential backoff.

  Combines circuit breaker protection with retry logic for maximum resilience.
  If the circuit is open, immediately returns error without retrying.

  ## Examples

      PrismaticStorage.RetryHelper.retry_with_circuit_breaker(
        :meilisearch,
        fn -> Meilisearch.search(index, query) end
      )

  """
  @spec retry_with_circuit_breaker(atom(), retry_fun(), retry_opts()) :: result()
  def retry_with_circuit_breaker(circuit_name, fun, opts \\ [])
      when is_atom(circuit_name) and is_function(fun, 0) do
    # Check circuit breaker status first
    case PrismaticStorage.CircuitBreaker.status(circuit_name) do
      :ok ->
        # Circuit is closed/half-open, proceed with retry
        PrismaticStorage.RetryHelper.retry_op(
          fn ->
            PrismaticStorage.CircuitBreaker.call(circuit_name, fun)
          end,
          opts
        )

      :blown ->
        # Circuit is open, immediately return error
        Logger.warning("Circuit breaker OPEN for #{circuit_name}, skipping retry")

        :telemetry.execute(
          [:prismatic_storage, :retry, :circuit_open],
          %{timestamp: System.system_time()},
          %{circuit: circuit_name}
        )

        {:error, :circuit_open}

      {:error, :not_found} ->
        # Circuit breaker not installed, proceed with retry only
        Logger.warning("Circuit breaker not found for #{circuit_name}, using retry only")
        PrismaticStorage.RetryHelper.retry_op(fun, opts)
    end
  end

  @doc """
  Calculates exponential backoff delay with jitter.

  Returns delay in milliseconds for the given attempt number.

  ## Examples

      iex> PrismaticStorage.RetryHelper.backoff_delay(1, base: 100, jitter: 0.1)
      # Returns ~100ms ± 10%

      iex> PrismaticStorage.RetryHelper.backoff_delay(3, base: 100, jitter: 0.1)
      # Returns ~400ms ± 10%

  """
  @spec backoff_delay(pos_integer(), keyword()) :: pos_integer()
  def backoff_delay(attempt, opts \\ []) when attempt > 0 do
    base_delay = Keyword.get(opts, :base, 100)
    jitter_factor = Keyword.get(opts, :jitter, 0.1)
    max_delay = Keyword.get(opts, :max, 5_000)

    # Exponential backoff: base_delay * 2^(attempt-1)
    delay = (base_delay * :math.pow(2, attempt - 1)) |> round()

    # Cap at max delay
    capped_delay = min(delay, max_delay)

    # Add deterministic jitter based on system entropy (±10% by default)
    {_, entropy} = :erlang.statistics(:reductions)
    # -1.0 to 1.0
    normalized_entropy = rem(abs(entropy), 2000) / 1000.0 - 1.0
    jitter = round(capped_delay * jitter_factor * normalized_entropy)

    max(capped_delay + jitter, base_delay)
  end

  @doc """
  Checks if an error is retryable based on configuration.

  ## Examples

      iex> PrismaticStorage.RetryHelper.retryable_error?({:error, :timeout})
      true

      iex> PrismaticStorage.RetryHelper.retryable_error?({:error, :not_found})
      false

  """
  @spec retryable_error?(term()) :: boolean()
  def retryable_error?(error) do
    config = get_config([])

    case error do
      {:error, reason} when is_atom(reason) ->
        reason in config.retryable_errors

      _ ->
        false
    end
  end

  # Private Functions

  defp execute_with_telemetry(fun, _config, _start_time) do
    # Execute function directly and let everything pass through
    # The Retry library will catch throws of atoms in the retryable list
    # Exceptions will be caught by the outer try/catch in retry_op/2
    fun.()
  end

  defp emit_success_telemetry(result, start_time) do
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_storage, :retry, :success],
      %{total_duration_us: duration},
      %{result: result}
    )
  end

  defp emit_failure_telemetry(error, start_time, max_attempts) do
    duration = System.monotonic_time(:microsecond) - start_time

    Logger.error("Max retry attempts (#{max_attempts}) exceeded: #{inspect(error)}")

    :telemetry.execute(
      [:prismatic_storage, :retry, :failure],
      %{total_duration_us: duration},
      %{error: error, max_attempts: max_attempts}
    )
  end

  defp get_config(opts) do
    # Priority: opts > app config > defaults
    app_config = Application.get_env(:prismatic_storage, __MODULE__, %{})

    @default_config
    |> Map.merge(app_config)
    |> Map.merge(Map.new(opts))
  end
end
