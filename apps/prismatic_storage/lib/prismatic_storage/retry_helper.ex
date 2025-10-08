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

      iex> PrismaticStorage.RetryHelper.retry(fn -> {:ok, "success"} end)
      {:ok, "success"}

      iex> PrismaticStorage.RetryHelper.retry(fn -> {:error, :temporary_failure} end, max_attempts: 1)
      {:error, :max_retries_exceeded}

  """

  require Logger
  import Retry, only: [retry: 2]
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
        case HTTPoison.get(url) do
          {:ok, response} -> {:ok, response.body}
          {:error, %HTTPoison.Error{reason: :timeout}} -> {:error, :timeout}
        end
      end)

  """
  @spec retry_op(retry_fun(), retry_opts()) :: result()
  def retry_op(fun, opts \\ []) when is_function(fun, 0) do
    config = get_config(opts)
    start_time = System.monotonic_time(:microsecond)

    retry with:
            DelayStreams.exponential_backoff(config.base_delay_ms)
            |> DelayStreams.randomize()
            |> DelayStreams.cap(config.max_delay_ms)
            |> Stream.take(config.max_attempts - 1),
          atoms: config.retryable_errors do
      execute_with_telemetry(fun, config, start_time)
    after
      result ->
        emit_success_telemetry(result, start_time)
        result
    else
      error ->
        emit_failure_telemetry(error, start_time, config.max_attempts)
        {:error, :max_retries_exceeded}
    end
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

    # Add jitter (±10% by default)
    jitter = round(capped_delay * jitter_factor * (2 * :rand.uniform() - 1))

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

  defp execute_with_telemetry(fun, config, start_time) do
    attempt = System.monotonic_time(:microsecond) - start_time

    # Execute function and handle results
    result =
      try do
        fun.()
      rescue
        # Catch exceptions and convert to error tuples
        exception ->
          Logger.error("""
          Exception during retry attempt:
          Exception: #{inspect(exception)}
          Stacktrace: #{Exception.format_stacktrace(__STACKTRACE__)}
          """)

          :telemetry.execute(
            [:prismatic_storage, :retry, :exception],
            %{attempt_duration_us: attempt},
            %{exception: exception}
          )

          {:error, {:exception, exception}}
      catch
        # Catch thrown atoms and convert to error tuples for Retry library
        # Retry library's atoms: option matches on RETURN VALUES, not thrown values
        thrown_atom when is_atom(thrown_atom) ->
          {:error, thrown_atom}
      end

    # Check if error is retryable and emit telemetry
    case result do
      {:ok, _value} = success ->
        success

      {:error, reason} ->
        if reason in config.retryable_errors do
          Logger.debug("Retryable error encountered: #{inspect(reason)}")

          :telemetry.execute(
            [:prismatic_storage, :retry, :attempt],
            %{attempt_duration_us: attempt},
            %{error: reason, retryable: true}
          )

          # Return just the atom so Retry library can match it against atoms list
          reason
        else
          Logger.warning("Non-retryable error encountered: #{inspect(reason)}")

          :telemetry.execute(
            [:prismatic_storage, :retry, :attempt],
            %{attempt_duration_us: attempt},
            %{error: reason, retryable: false}
          )

          {:error, reason}
        end
    end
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
