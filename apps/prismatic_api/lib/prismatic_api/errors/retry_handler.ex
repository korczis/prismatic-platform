defmodule PrismaticApi.Errors.RetryHandler do
  @moduledoc """
  Intelligent retry handler for transient failures.

  Provides configurable retry strategies with:
  - Exponential backoff
  - Jitter for thundering herd prevention
  - Circuit breaker integration
  - Error classification for retryability

  ## Retry Strategies

  - `:exponential` - Exponential backoff with jitter
  - `:linear` - Linear backoff
  - `:constant` - Fixed delay between retries
  - `:fibonacci` - Fibonacci sequence delays

  ## Usage

      # Simple retry
      RetryHandler.with_retry(fn -> dangerous_operation() end)

      # Custom options
      RetryHandler.with_retry(
        fn -> dangerous_operation() end,
        max_attempts: 5,
        strategy: :exponential,
        base_delay: 1000
      )

      # Async retry with callback
      RetryHandler.with_retry_async(
        fn -> dangerous_operation() end,
        on_success: fn result -> handle_success(result) end,
        on_failure: fn error -> handle_failure(error) end
      )
  """

  require Logger

  alias PrismaticApi.Errors.ErrorCatalog

  @type retry_strategy :: :exponential | :linear | :constant | :fibonacci
  @type retry_opts :: [
          max_attempts: pos_integer(),
          base_delay: pos_integer(),
          max_delay: pos_integer(),
          strategy: retry_strategy(),
          jitter: boolean(),
          jitter_factor: float(),
          retryable_errors: [term()],
          on_retry: (integer(), term() -> :ok)
        ]

  @type retry_result :: {:ok, term()} | {:error, term(), [term()]}

  @default_opts [
    max_attempts: 3,
    base_delay: 1000,
    max_delay: 30_000,
    strategy: :exponential,
    jitter: true,
    jitter_factor: 0.1,
    retryable_errors: [],
    on_retry: nil
  ]

  @doc """
  Executes a function with automatic retry on failure.

  ## Options

  - `:max_attempts` - Maximum number of attempts (default: 3)
  - `:base_delay` - Base delay in milliseconds (default: 1000)
  - `:max_delay` - Maximum delay cap (default: 30000)
  - `:strategy` - Retry strategy (default: :exponential)
  - `:jitter` - Add random jitter to delays (default: true)
  - `:jitter_factor` - Jitter factor 0-1 (default: 0.1)
  - `:retryable_errors` - List of error reasons to retry (default: all transient)
  - `:on_retry` - Callback function called on each retry

  ## Examples

      iex> with_retry(fn -> {:ok, "success"} end)
      {:ok, "success"}

      iex> with_retry(fn -> {:error, :timeout} end, max_attempts: 2)
      {:error, :timeout, [:timeout]}
  """
  @spec with_retry((-> term()), retry_opts()) :: retry_result()
  def with_retry(fun, opts \\ []) when is_function(fun, 0) do
    opts = Keyword.merge(@default_opts, opts)
    do_retry(fun, opts, 1, [])
  end

  @doc """
  Executes a function with retry asynchronously.

  Returns immediately with a reference. Results are delivered via callbacks
  or can be awaited.

  ## Options

  All options from `with_retry/2` plus:
  - `:on_success` - Callback on successful completion
  - `:on_failure` - Callback on final failure

  ## Examples

      ref = with_retry_async(fn -> http_request() end,
        on_success: fn result -> process_result(result) end,
        on_failure: fn error -> log_error(error) end
      )
  """
  @spec with_retry_async((-> term()), retry_opts()) :: Task.t()
  def with_retry_async(fun, opts \\ []) when is_function(fun, 0) do
    on_success = Keyword.get(opts, :on_success, & &1)
    on_failure = Keyword.get(opts, :on_failure, & &1)

    Task.async(fn ->
      case with_retry(fun, opts) do
        {:ok, result} ->
          on_success.(result)
          {:ok, result}

        {:error, reason, attempts} ->
          on_failure.({reason, attempts})
          {:error, reason, attempts}
      end
    end)
  end

  @doc """
  Wraps a function to automatically retry on failure.

  Returns a new function with retry behavior baked in.

  ## Examples

      retryable_fetch = wrap_with_retry(&fetch_data/1, max_attempts: 5)
      {:ok, data} = retryable_fetch.("url")
  """
  @spec wrap_with_retry((... -> term()), retry_opts()) :: (... -> retry_result())
  def wrap_with_retry(fun, opts \\ []) do
    fn args ->
      with_retry(fn -> apply(fun, List.wrap(args)) end, opts)
    end
  end

  @doc """
  Calculates the delay for a given attempt number.

  ## Examples

      iex> calculate_delay(1, :exponential, 1000, 30000)
      1000

      iex> calculate_delay(3, :exponential, 1000, 30000)
      4000
  """
  @spec calculate_delay(pos_integer(), retry_strategy(), pos_integer(), pos_integer()) ::
          pos_integer()
  def calculate_delay(attempt, strategy, base_delay, max_delay) do
    delay = raw_delay(attempt, strategy, base_delay)
    min(delay, max_delay)
  end

  @doc """
  Calculates delay with jitter applied.
  """
  @spec calculate_delay_with_jitter(
          pos_integer(),
          retry_strategy(),
          pos_integer(),
          pos_integer(),
          float()
        ) :: pos_integer()
  def calculate_delay_with_jitter(attempt, strategy, base_delay, max_delay, jitter_factor) do
    base = calculate_delay(attempt, strategy, base_delay, max_delay)
    jitter_range = round(base * jitter_factor)
    # credo:disable-for-next-line Credo.Check.Warning.RandInProduction
    # Why: Anti-thundering-herd jitter REQUIRES non-determinism. Seeded RNG defeats the purpose.
    jitter = :rand.uniform(jitter_range * 2 + 1) - jitter_range - 1
    max(0, base + jitter)
  end

  @doc """
  Checks if an error is retryable based on error code or classification.

  ## Examples

      iex> retryable?({:error, :timeout})
      true

      iex> retryable?({:error, :invalid_credentials})
      false

      iex> retryable?("API-003")  # Timeout error code
      true
  """
  @spec retryable?(term()) :: boolean()
  def retryable?({:error, reason}), do: retryable_reason?(reason)
  def retryable?(error_code) when is_binary(error_code), do: ErrorCatalog.retryable?(error_code)
  def retryable?(_), do: false

  @doc """
  Returns the list of default retryable error reasons.
  """
  @spec default_retryable_reasons() :: [atom()]
  def default_retryable_reasons do
    [
      :timeout,
      :connect_timeout,
      :closed,
      :econnrefused,
      :econnreset,
      :ehostunreach,
      :etimedout,
      :temporary_failure,
      :service_unavailable,
      :too_many_requests,
      :rate_limited,
      :overloaded
    ]
  end

  # Private functions

  defp do_retry(fun, opts, attempt, errors) do
    max_attempts = Keyword.fetch!(opts, :max_attempts)

    case execute_attempt(fun, attempt, opts) do
      {:ok, result} ->
        if attempt > 1 do
          emit_retry_success_telemetry(attempt, errors)
        end

        {:ok, result}

      {:error, reason} ->
        all_errors = [reason | errors]

        if attempt >= max_attempts do
          emit_retry_exhausted_telemetry(max_attempts, all_errors)
          {:error, reason, Enum.reverse(all_errors)}
        else
          if should_retry?(reason, opts) do
            delay = get_delay(attempt, opts)
            invoke_on_retry(Map.get(opts, :on_retry), attempt, reason)
            emit_retry_telemetry(attempt, reason, delay)

            Logger.debug(
              "Retry attempt #{attempt}/#{max_attempts} after #{delay}ms: #{inspect(reason)}"
            )

            # Non-blocking delay using receive pattern
            receive do
            after
              delay -> :ok
            end

            do_retry(fun, opts, attempt + 1, all_errors)
          else
            emit_retry_not_retryable_telemetry(reason)
            {:error, reason, Enum.reverse(all_errors)}
          end
        end
    end
  end

  defp execute_attempt(fun, attempt, _opts) do
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        case fun.() do
          {:ok, _} = success -> success
          {:error, _} = error -> error
          :ok -> {:ok, :ok}
          :error -> {:error, :error}
          other -> {:ok, other}
        end
      rescue
        e in [RuntimeError, ArgumentError, ErlangError] ->
          {:error, {:exception, Exception.message(e)}}
      catch
        :exit, reason ->
          {:error, {:exit, reason}}

        :throw, value ->
          {:error, {:throw, value}}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :retry, :attempt],
      %{duration: duration, attempt: attempt},
      %{success: match?({:ok, _}, result)}
    )

    result
  end

  defp should_retry?(reason, opts) do
    custom_retryable = Keyword.get(opts, :retryable_errors, [])

    if Enum.empty?(custom_retryable) do
      retryable_reason?(reason)
    else
      reason in custom_retryable or retryable_reason?(reason)
    end
  end

  defp retryable_reason?(reason) when is_atom(reason) do
    reason in default_retryable_reasons()
  end

  defp retryable_reason?({:exception, _}), do: true
  defp retryable_reason?({:exit, _}), do: true
  defp retryable_reason?({reason, _}) when is_atom(reason), do: retryable_reason?(reason)
  defp retryable_reason?(%{code: code}) when is_binary(code), do: ErrorCatalog.retryable?(code)
  defp retryable_reason?(_), do: false

  defp get_delay(attempt, opts) do
    strategy = Keyword.fetch!(opts, :strategy)
    base_delay = Keyword.fetch!(opts, :base_delay)
    max_delay = Keyword.fetch!(opts, :max_delay)
    jitter = Keyword.fetch!(opts, :jitter)
    jitter_factor = Keyword.fetch!(opts, :jitter_factor)

    if jitter do
      calculate_delay_with_jitter(attempt, strategy, base_delay, max_delay, jitter_factor)
    else
      calculate_delay(attempt, strategy, base_delay, max_delay)
    end
  end

  defp raw_delay(attempt, :exponential, base_delay) do
    round(base_delay * :math.pow(2, attempt - 1))
  end

  defp raw_delay(attempt, :linear, base_delay) do
    base_delay * attempt
  end

  defp raw_delay(_attempt, :constant, base_delay) do
    base_delay
  end

  defp raw_delay(attempt, :fibonacci, base_delay) do
    base_delay * fibonacci(attempt)
  end

  defp fibonacci(1), do: 1
  defp fibonacci(2), do: 1
  defp fibonacci(n) when n > 2, do: fibonacci(n - 1) + fibonacci(n - 2)

  defp invoke_on_retry(nil, _attempt, _reason), do: :ok

  defp invoke_on_retry(callback, attempt, reason) when is_function(callback, 2) do
    callback.(attempt, reason)
  end

  defp emit_retry_telemetry(attempt, reason, delay) do
    :telemetry.execute(
      [:prismatic_api, :retry, :retry],
      %{attempt: attempt, delay: delay},
      %{reason: inspect(reason)}
    )
  end

  defp emit_retry_success_telemetry(attempt, errors) do
    :telemetry.execute(
      [:prismatic_api, :retry, :success],
      %{attempts: attempt, error_count: length(errors)},
      %{}
    )
  end

  defp emit_retry_exhausted_telemetry(max_attempts, errors) do
    :telemetry.execute(
      [:prismatic_api, :retry, :exhausted],
      %{attempts: max_attempts, error_count: length(errors)},
      %{}
    )
  end

  defp emit_retry_not_retryable_telemetry(reason) do
    :telemetry.execute(
      [:prismatic_api, :retry, :not_retryable],
      %{count: 1},
      %{reason: inspect(reason)}
    )
  end
end
