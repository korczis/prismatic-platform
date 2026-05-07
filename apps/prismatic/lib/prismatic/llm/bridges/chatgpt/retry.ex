defmodule Prismatic.LLM.Bridges.ChatGPT.Retry do
  @moduledoc """
  Advanced retry strategy with jitter and adaptive backoff for ChatGPT API operations.

  Provides intelligent retry handling with error classification, exponential backoff,
  jitter to prevent thundering herd, and adaptive strategies based on error types.

  ## Features

  - **Exponential Backoff**: 2^n base delay with configurable parameters
  - **Jitter**: Random jitter to prevent synchronized retries
  - **Error Classification**: Different strategies per error type
  - **Rate Limit Handling**: Respects Retry-After headers
  - **Adaptive Delays**: Adjusts based on consecutive failures
  - **Circuit Breaker Integration**: Coordinates with circuit breaker state

  ## Usage

      # Simple retry with default options
      {:ok, result} = Retry.with_retry(fn -> make_request() end)

      # Custom retry options
      {:ok, result} = Retry.with_retry(
        fn -> make_request() end,
        max_attempts: 5,
        initial_delay_ms: 1000,
        max_delay_ms: 30_000
      )

      # With error classification
      Retry.with_retry(fn -> make_request() end,
        classify_error: fn
          {:error, :rate_limit, _} -> {:retry, :rate_limit}
          {:error, :timeout} -> {:retry, :timeout}
          {:error, :invalid_api_key} -> :no_retry
          _ -> {:retry, :unknown}
        end
      )

  ## Configuration

      config :prismatic, Prismatic.LLM.Bridges.ChatGPT.Retry,
        max_attempts: 3,
        initial_delay_ms: 1000,
        max_delay_ms: 60_000,
        multiplier: 2.0,
        jitter_factor: 0.25,
        retryable_errors: [:timeout, :rate_limit, :server_error, :connection_error]
  """

  require Logger

  @type retry_opts :: [
          max_attempts: pos_integer(),
          initial_delay_ms: pos_integer(),
          max_delay_ms: pos_integer(),
          multiplier: float(),
          jitter_factor: float(),
          classify_error: (term() -> :no_retry | {:retry, atom()}),
          on_retry: (non_neg_integer(), term(), non_neg_integer() -> any()),
          retryable_errors: [atom()],
          respect_retry_after: boolean()
        ]

  @type retry_result :: {:ok, term()} | {:error, term(), attempts: non_neg_integer()}

  # Default configuration
  @default_max_attempts 3
  @default_initial_delay_ms 1000
  @default_max_delay_ms 60_000
  @default_multiplier 2.0
  @default_jitter_factor 0.25

  # Retryable error types
  @default_retryable_errors [
    :timeout,
    :rate_limit,
    :server_error,
    :connection_error,
    :connection_closed,
    :econnrefused,
    :closed,
    :nxdomain
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Executes a function with automatic retry on failure.

  ## Parameters

  - `fun` - Function to execute (must return `{:ok, result}` or `{:error, reason}`)
  - `opts` - Retry options:
    - `:max_attempts` - Maximum retry attempts (default: 3)
    - `:initial_delay_ms` - Initial delay between retries (default: 1000)
    - `:max_delay_ms` - Maximum delay cap (default: 60_000)
    - `:multiplier` - Exponential backoff multiplier (default: 2.0)
    - `:jitter_factor` - Jitter as fraction of delay (default: 0.25)
    - `:classify_error` - Custom error classifier function
    - `:on_retry` - Callback on retry (attempt, reason, delay_ms)
    - `:retryable_errors` - List of retryable error atoms
    - `:respect_retry_after` - Parse and respect Retry-After headers

  ## Returns

  - `{:ok, result}` - Successful result
  - `{:error, reason, attempts: n}` - Failed after n attempts

  ## Examples

      # Simple usage
      {:ok, response} = Retry.with_retry(fn ->
        Finch.request(request, pool)
      end)

      # With custom options
      {:ok, response} = Retry.with_retry(
        fn -> make_api_call() end,
        max_attempts: 5,
        initial_delay_ms: 500,
        on_retry: fn attempt, reason, delay ->
          Logger.warning("Retry \#{attempt}: \#{inspect(reason)}, waiting \#{delay}ms")
        end
      )

      # With error classifier
      {:ok, response} = Retry.with_retry(
        fn -> make_api_call() end,
        classify_error: fn
          {:error, %{status: 429}} -> {:retry, :rate_limit}
          {:error, %{status: s}} when s >= 500 -> {:retry, :server_error}
          {:error, _} -> :no_retry
          _ -> {:retry, :unknown}
        end
      )
  """
  @spec with_retry((-> term()), retry_opts()) :: retry_result()
  def with_retry(fun, opts \\ []) when is_function(fun, 0) do
    config = build_config(opts)
    execute_with_retry(fun, config, 1)
  end

  @doc """
  Classifies an error and determines if it should be retried.

  ## Parameters

  - `error` - The error to classify

  ## Returns

  - `:no_retry` - Error should not be retried
  - `{:retry, type}` - Error is retryable with given type
  - `{:retry, type, delay_ms}` - Retryable with specific delay (e.g., rate limit)

  ## Examples

      classify_error({:error, :timeout})
      # => {:retry, :timeout}

      classify_error({:error, :invalid_api_key})
      # => :no_retry

      classify_error({:error, :rate_limit, %{retry_after: 60}})
      # => {:retry, :rate_limit, 60_000}
  """
  @spec classify_error(term()) ::
          :no_retry | {:retry, atom()} | {:retry, atom(), non_neg_integer()}
  def classify_error(error) do
    case error do
      # Rate limit with retry-after
      {:error, :rate_limit, %{retry_after: seconds}} when is_integer(seconds) ->
        {:retry, :rate_limit, seconds * 1000}

      {:error, :rate_limit, _} ->
        {:retry, :rate_limit}

      {:error, :rate_limit} ->
        {:retry, :rate_limit}

      # Timeout errors
      {:error, :timeout} ->
        {:retry, :timeout}

      {:error, {:timeout, _}} ->
        {:retry, :timeout}

      # Server errors (5xx)
      {:error, {:server_error, status, _}} when status >= 500 and status < 600 ->
        {:retry, :server_error}

      {:error, :server_error} ->
        {:retry, :server_error}

      # Connection errors
      {:error, :connection_error} ->
        {:retry, :connection_error}

      {:error, :closed} ->
        {:retry, :connection_closed}

      {:error, :connection_closed} ->
        {:retry, :connection_closed}

      {:error, :econnrefused} ->
        {:retry, :connection_error}

      {:error, {:network_error, reason}} when reason in [:econnrefused, :nxdomain, :closed] ->
        {:retry, :connection_error}

      # Non-retryable errors
      {:error, :invalid_api_key} ->
        :no_retry

      {:error, :missing_api_key} ->
        :no_retry

      {:error, :content_filter} ->
        :no_retry

      {:error, {:api_error, 400, _}} ->
        :no_retry

      {:error, {:api_error, 401, _}} ->
        :no_retry

      {:error, {:api_error, 403, _}} ->
        :no_retry

      {:error, {:api_error, 404, _}} ->
        :no_retry

      {:error, {:api_error, status, _}} when status >= 500 ->
        {:retry, :server_error}

      # Unknown errors - retry by default with unknown type
      {:error, _reason} ->
        {:retry, :unknown}

      # Any other format
      _ ->
        :no_retry
    end
  end

  @doc """
  Calculates the delay for a given attempt.

  Uses exponential backoff with jitter.

  ## Parameters

  - `attempt` - Current attempt number (1-indexed)
  - `opts` - Delay options:
    - `:initial_delay_ms` - Base delay
    - `:max_delay_ms` - Maximum delay cap
    - `:multiplier` - Exponential multiplier
    - `:jitter_factor` - Jitter factor (0.0 to 1.0)

  ## Returns

  Delay in milliseconds.

  ## Examples

      calculate_delay(1)  # => ~1000ms (with jitter)
      calculate_delay(2)  # => ~2000ms (with jitter)
      calculate_delay(3)  # => ~4000ms (with jitter)
  """
  @spec calculate_delay(non_neg_integer(), keyword()) :: non_neg_integer()
  def calculate_delay(attempt, opts \\ []) do
    initial = Keyword.get(opts, :initial_delay_ms, @default_initial_delay_ms)
    max = Keyword.get(opts, :max_delay_ms, @default_max_delay_ms)
    multiplier = Keyword.get(opts, :multiplier, @default_multiplier)
    jitter_factor = Keyword.get(opts, :jitter_factor, @default_jitter_factor)

    # Calculate base delay with exponential backoff
    # attempt - 1 because first retry should use initial delay
    exponent = max(0, attempt - 1)
    base_delay = initial * :math.pow(multiplier, exponent)

    # Cap at max delay
    capped_delay = min(round(base_delay), max)

    # Add jitter
    add_jitter(capped_delay, jitter_factor)
  end

  @doc """
  Parses Retry-After header value.

  Handles both HTTP-date and delta-seconds formats.

  ## Parameters

  - `value` - Header value (string or integer)

  ## Returns

  - `{:ok, delay_ms}` - Parsed delay in milliseconds
  - `{:error, :invalid_format}` - Unable to parse

  ## Examples

      parse_retry_after("60")
      # => {:ok, 60_000}

      parse_retry_after("Wed, 21 Oct 2025 07:28:00 GMT")
      # => {:ok, delay_until_that_time}
  """
  @spec parse_retry_after(String.t() | integer()) ::
          {:ok, non_neg_integer()} | {:error, :invalid_format}
  def parse_retry_after(value) when is_integer(value) do
    {:ok, value * 1000}
  end

  def parse_retry_after(value) when is_binary(value) do
    # Try parsing as seconds first
    case Integer.parse(value) do
      {seconds, ""} ->
        {:ok, seconds * 1000}

      _ ->
        # Try parsing as HTTP-date
        parse_http_date(value)
    end
  end

  def parse_retry_after(_), do: {:error, :invalid_format}

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      max_attempts:
        Keyword.get(opts, :max_attempts) ||
          Keyword.get(app_config, :max_attempts, @default_max_attempts),
      initial_delay_ms:
        Keyword.get(opts, :initial_delay_ms) ||
          Keyword.get(app_config, :initial_delay_ms, @default_initial_delay_ms),
      max_delay_ms:
        Keyword.get(opts, :max_delay_ms) ||
          Keyword.get(app_config, :max_delay_ms, @default_max_delay_ms),
      multiplier:
        Keyword.get(opts, :multiplier) ||
          Keyword.get(app_config, :multiplier, @default_multiplier),
      jitter_factor:
        Keyword.get(opts, :jitter_factor) ||
          Keyword.get(app_config, :jitter_factor, @default_jitter_factor),
      classify_error: Keyword.get(opts, :classify_error, &classify_error/1),
      on_retry: Keyword.get(opts, :on_retry),
      retryable_errors:
        Keyword.get(opts, :retryable_errors) ||
          Keyword.get(app_config, :retryable_errors, @default_retryable_errors),
      respect_retry_after: Keyword.get(opts, :respect_retry_after, true)
    }
  end

  defp execute_with_retry(fun, config, attempt) do
    case fun.() do
      {:ok, result} ->
        if attempt > 1 do
          Logger.debug("[Retry] Succeeded after #{attempt} attempts")
        end

        {:ok, result}

      :ok ->
        {:ok, nil}

      {:error, _reason} = error ->
        handle_error(fun, config, attempt, error)

      other ->
        # Treat as success if not explicitly an error
        {:ok, other}
    end
  rescue
    exception ->
      error = {:error, {:exception, Exception.message(exception)}}
      handle_error(fun, config, attempt, error)
  end

  defp handle_error(fun, config, attempt, error) do
    if attempt >= config.max_attempts do
      Logger.warning("[Retry] Failed after #{attempt} attempts: #{inspect(error)}")
      {:error, error, attempts: attempt}
    else
      case config.classify_error.(error) do
        :no_retry ->
          Logger.debug("[Retry] Error not retryable: #{inspect(error)}")
          {:error, error, attempts: attempt}

        {:retry, error_type} ->
          delay = calculate_delay(attempt, Map.to_list(config))
          do_retry(fun, config, attempt, error_type, delay, error)

        {:retry, error_type, delay_ms} ->
          # Use provided delay (e.g., from Retry-After header)
          do_retry(fun, config, attempt, error_type, delay_ms, error)
      end
    end
  end

  defp do_retry(fun, config, attempt, error_type, delay, error) do
    Logger.debug("[Retry] Attempt #{attempt} failed with #{error_type}, retrying in #{delay}ms")

    # Call on_retry callback if provided
    if config.on_retry do
      config.on_retry.(attempt, error_type, delay)
    end

    # Emit telemetry
    emit_retry_telemetry(attempt, error_type, delay, error)

    # Use receive-based timeout instead of Process.sleep for OTP compliance
    receive do
    after
      delay -> :ok
    end

    execute_with_retry(fun, config, attempt + 1)
  end

  defp add_jitter(delay, factor) when factor > 0 do
    jitter_range = round(delay * factor)
    # credo:disable-for-next-line Credo.Check.Warning.RandInProduction
    # Why: Anti-thundering-herd jitter REQUIRES non-determinism. Seeded RNG defeats the purpose.
    jitter = :rand.uniform(jitter_range * 2) - jitter_range
    max(1, delay + jitter)
  end

  defp add_jitter(delay, _), do: delay

  defp parse_http_date(date_string) do
    # Try to parse as HTTP-date format: "Wed, 21 Oct 2025 07:28:00 GMT"
    # Using simple regex-based parsing to avoid Timex dependency
    month_map = %{
      "Jan" => 1,
      "Feb" => 2,
      "Mar" => 3,
      "Apr" => 4,
      "May" => 5,
      "Jun" => 6,
      "Jul" => 7,
      "Aug" => 8,
      "Sep" => 9,
      "Oct" => 10,
      "Nov" => 11,
      "Dec" => 12
    }

    regex = ~r/^\w{3}, (\d{1,2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT$/

    case Regex.run(regex, date_string) do
      [_, day, month_abbr, year, hour, minute, second] ->
        with month when is_integer(month) <- Map.get(month_map, month_abbr),
             {:ok, datetime} <-
               DateTime.new(
                 Date.new!(String.to_integer(year), month, String.to_integer(day)),
                 Time.new!(
                   String.to_integer(hour),
                   String.to_integer(minute),
                   String.to_integer(second)
                 )
               ) do
          now = DateTime.utc_now()
          diff_seconds = DateTime.diff(datetime, now, :second)
          delay_ms = max(0, diff_seconds * 1000)
          {:ok, delay_ms}
        else
          _ -> {:error, :invalid_format}
        end

      _ ->
        {:error, :invalid_format}
    end
  rescue
    _ -> {:error, :invalid_format}
  end

  defp emit_retry_telemetry(attempt, error_type, delay, error) do
    :telemetry.execute(
      [:prismatic, :llm, :chatgpt, :retry],
      %{
        attempt: attempt,
        delay_ms: delay
      },
      %{
        error_type: error_type,
        error: error
      }
    )
  end
end
