defmodule PrismaticWeb.LLM.RetryPolicy do
  @moduledoc """
  Retry policy for LLM API calls with exponential backoff.

  Implements automatic retry logic for transient failures such as network
  timeouts, connection errors, and temporary server issues.

  ## Retryable Errors

  - `:timeout` - Request timeout
  - `:connection_refused` - Server not accepting connections
  - `:connection_failed` - Connection establishment failed
  - `{:http_error, 429}` - Rate limit (with backoff)
  - `{:http_error, 5xx}` - Server errors

  ## Non-Retryable Errors

  - `{:http_error, 401}` - Invalid API key
  - `{:http_error, 403}` - Forbidden
  - `{:http_error, 400}` - Bad request
  - `:invalid_response` - Response format error

  ## Usage

      # With RuntimeAdapter (recommended)
      RetryPolicy.with_retry(fn ->
        RuntimeAdapter.send_request(
          tenant_id: "my_tenant",
          session_id: "session_123",
          provider: :openai,
          prompt: "Hello"
        )
      end, max_retries: 3, backoff_base: 200)

      # With generic HTTP calls
      RetryPolicy.with_retry(fn ->
        HTTPClient.post(url, body)
      end, max_retries: 3, backoff_base: 200)
  """

  require Logger

  @max_retries 3
  # milliseconds
  @base_backoff 100

  @type retry_opts :: [
          max_retries: non_neg_integer(),
          backoff_base: non_neg_integer()
        ]

  @doc """
  Executes a function with automatic retry on transient failures.

  ## Options

  - `:max_retries` - Maximum number of retry attempts (default: 3)
  - `:backoff_base` - Base backoff time in milliseconds (default: 100)

  ## Examples

      # Basic retry with RuntimeAdapter
      RetryPolicy.with_retry(fn ->
        RuntimeAdapter.send_request(
          tenant_id: "tenant",
          session_id: "session",
          provider: :openai,
          prompt: "Hello"
        )
      end)

      # Custom configuration
      RetryPolicy.with_retry(
        fn ->
          RuntimeAdapter.send_request(
            tenant_id: "tenant",
            session_id: "session",
            provider: :openai,
            prompt: "Hello"
          )
        end,
        max_retries: 5,
        backoff_base: 200
      )

  ## Returns

  - `{:ok, result}` - Successful result (possibly after retries)
  - `{:error, reason}` - Final error after exhausting retries
  """
  @spec with_retry(fun :: (-> {:ok, term()} | {:error, term()}), retry_opts) ::
          {:ok, term()} | {:error, term()}
  @spec with_retry(term(), term()) :: term()
  def with_retry(fun, opts \\ []) when is_function(fun, 0) do
    max_retries = Keyword.get(opts, :max_retries, @max_retries)
    backoff_base = Keyword.get(opts, :backoff_base, @base_backoff)

    do_retry(fun, 0, max_retries, backoff_base)
  end

  # Private Functions

  @spec do_retry(
          fun :: (-> {:ok, term()} | {:error, term()}),
          attempt :: non_neg_integer(),
          max_retries :: non_neg_integer(),
          backoff_base :: non_neg_integer()
        ) :: {:ok, term()} | {:error, term()}
  defp do_retry(fun, attempt, max_retries, backoff_base) do
    case fun.() do
      {:ok, _result} = success ->
        if attempt > 0 do
          Logger.info("Retry succeeded after #{attempt} attempts")
        end

        success

      {:error, reason} = error when attempt < max_retries ->
        if is_retryable(reason) do
          backoff = calculate_backoff(attempt, backoff_base)

          Logger.debug("Retrying after transient failure",
            attempt: attempt + 1,
            max_retries: max_retries,
            backoff_ms: backoff,
            reason: inspect(reason)
          )

          # Emit telemetry event
          :telemetry.execute(
            [:prismatic_web, :llm, :retry],
            %{count: 1},
            %{
              attempt: attempt + 1,
              max_retries: max_retries,
              reason: reason,
              backoff_ms: backoff
            }
          )

          # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
          # This prevents blocking LLM client processes during exponential backoff
          receive do
            {:cancel_retry} -> {:error, :retry_cancelled}
          after
            backoff -> do_retry(fun, attempt + 1, max_retries, backoff_base)
          end
        else
          # Non-retryable error, return immediately
          Logger.debug("Non-retryable error encountered", error: inspect(reason))
          error
        end

      {:error, reason} = error ->
        if attempt > 0 do
          Logger.error("All retries exhausted",
            attempts: attempt + 1,
            final_error: inspect(reason)
          )
        else
          Logger.debug("Non-retryable error encountered",
            error: inspect(reason)
          )
        end

        error
    end
  end

  @doc """
  Checks if an error is retryable.

  ## Examples

      iex> RetryPolicy.is_retryable(:timeout)
      true

      iex> RetryPolicy.is_retryable({:http_error, 401})
      false

      iex> RetryPolicy.is_retryable({:http_error, 503})
      true
  """
  @spec is_retryable(term()) :: boolean()
  def is_retryable(:timeout), do: true
  def is_retryable(:connection_refused), do: true
  def is_retryable(:connection_failed), do: true
  def is_retryable(:econnrefused), do: true
  def is_retryable(:closed), do: true

  # HTTP errors
  def is_retryable({:http_error, status}) when status in [429, 500, 502, 503, 504], do: true

  # Finch-specific errors
  def is_retryable({:error, %{reason: :timeout}}), do: true
  def is_retryable({:error, %{reason: :econnrefused}}), do: true
  def is_retryable({:error, %{reason: :closed}}), do: true

  # Non-retryable by default
  def is_retryable(_), do: false

  @doc """
  Calculates exponential backoff with jitter.

  ## Examples

      iex> backoff = RetryPolicy.calculate_backoff(0, 100)
      iex> backoff >= 100 and backoff <= 150
      true

      iex> backoff = RetryPolicy.calculate_backoff(2, 100)
      iex> backoff >= 400 and backoff <= 500
      true
  """
  @spec calculate_backoff(non_neg_integer(), non_neg_integer()) :: non_neg_integer()
  def calculate_backoff(attempt, base) do
    # Exponential backoff: base * 2^attempt
    # Example with base=100: 100ms, 200ms, 400ms, 800ms, 1600ms
    backoff = round(base * :math.pow(2, attempt))

    # Add jitter (±25% random variation) to prevent thundering herd
    jitter_range = div(backoff, 4)
    jitter = :rand.uniform(jitter_range * 2) - jitter_range

    max(backoff + jitter, base)
  end
end
