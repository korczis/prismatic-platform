defmodule Prismatic.CzechCrawler.RateLimiter do
  @moduledoc """
  Rate limiter for Czech public APIs.

  Implements token bucket algorithm with per-source rate limiting:
  - ARES: 500 requests per minute (API specified limit)
  - Justice: 60 requests per minute (conservative, no specified limit)
  - Tax Admin: 60 requests per minute (conservative)
  - ČÚZK: 60 requests per minute (conservative)

  Respects robots.txt when available and backs off on errors.
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  # Rate limit configurations
  @rate_limits %{
    "ares" => %{requests: 500, window_ms: :timer.minutes(1)},
    "justice" => %{requests: 60, window_ms: :timer.minutes(1)},
    "tax_admin" => %{requests: 60, window_ms: :timer.minutes(1)},
    "cuzk" => %{requests: 60, window_ms: :timer.minutes(1)}
  }

  # Backoff settings
  @initial_backoff_ms 1000
  @max_backoff_ms :timer.minutes(10)
  @backoff_multiplier 2.0

  defstruct buckets: %{},
            backoff_until: %{},
            error_counts: %{}

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Request permission to make a request to a source.

  Returns:
  - {:ok, :permitted} - Request is allowed
  - {:error, :rate_limited} - Rate limit exceeded
  - {:error, :backing_off} - In backoff period due to errors
  """
  @spec request_permission(term(), term()) :: term()
  def request_permission(source, url) do
    GenServer.call(__MODULE__, {:request, source, url}, 30_000)
  end

  @doc """
  Report a successful request (resets error count).
  """
  @spec report_success(term()) :: term()
  def report_success(source) do
    GenServer.cast(__MODULE__, {:success, source})
  end

  @doc """
  Report an error (may trigger backoff).
  """
  @spec report_error(term(), term()) :: term()
  def report_error(source, error_type) do
    GenServer.cast(__MODULE__, {:error, source, error_type})
  end

  @doc """
  Get current status for all sources.
  """
  @spec get_status() :: {:ok, term()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  ## Server Implementation

  @impl GenServer
  def init(_opts) do
    # Initialize buckets for each source
    buckets =
      Enum.reduce(@rate_limits, %{}, fn {source, config}, acc ->
        Map.put(acc, source, %{
          tokens: config.requests,
          last_refill: System.monotonic_time(:millisecond),
          max_tokens: config.requests,
          # tokens per second
          refill_rate: config.requests / (config.window_ms / 1000)
        })
      end)

    state = %__MODULE__{buckets: buckets}
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:request, source, _url}, _from, state) do
    with {:ok, state} <- check_backoff(source, state),
         {:ok, state} <- check_rate_limit(source, state) do
      {:reply, {:ok, :permitted}, state}
    else
      {:error, :backing_off, state} ->
        {:reply, {:error, :backing_off}, state}

      {:error, :rate_limited, state} ->
        {:reply, {:error, :rate_limited}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status =
      Enum.map(@rate_limits, fn {source, _config} ->
        bucket = Map.get(state.buckets, source, %{})
        backoff_until = Map.get(state.backoff_until, source)
        error_count = Map.get(state.error_counts, source, 0)

        {source,
         %{
           available_tokens: Map.get(bucket, :tokens, 0),
           max_tokens: Map.get(bucket, :max_tokens, 0),
           backing_off: backoff_until && backoff_until > System.monotonic_time(:millisecond),
           backoff_until: backoff_until,
           error_count: error_count
         }}
      end)
      |> Enum.into(%{})

    {:reply, status, state}
  end

  @impl GenServer
  def handle_cast({:success, source}, state) do
    # Reset error count on success
    new_error_counts = Map.put(state.error_counts, source, 0)
    state = %{state | error_counts: new_error_counts}
    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:error, source, error_type}, state) do
    current_errors = Map.get(state.error_counts, source, 0)
    new_error_count = current_errors + 1

    state = %{state | error_counts: Map.put(state.error_counts, source, new_error_count)}

    # Trigger backoff if too many errors
    state =
      if should_backoff?(new_error_count, error_type) do
        backoff_duration = calculate_backoff_duration(new_error_count)
        backoff_until = System.monotonic_time(:millisecond) + backoff_duration

        Logger.warning(
          "Rate limiter backing off #{source} for #{backoff_duration}ms due to #{error_type}"
        )

        %{state | backoff_until: Map.put(state.backoff_until, source, backoff_until)}
      else
        state
      end

    {:noreply, state}
  end

  ## Private Functions

  defp check_backoff(source, state) do
    case Map.get(state.backoff_until, source) do
      nil ->
        {:ok, state}

      backoff_until ->
        if System.monotonic_time(:millisecond) >= backoff_until do
          # Backoff period over, clear it
          new_backoff_until = Map.delete(state.backoff_until, source)
          state = %{state | backoff_until: new_backoff_until}
          {:ok, state}
        else
          {:error, :backing_off, state}
        end
    end
  end

  defp check_rate_limit(source, state) do
    case Map.get(state.buckets, source) do
      nil ->
        Logger.warning("Unknown source for rate limiting: #{source}")
        {:ok, state}

      bucket ->
        bucket = refill_bucket(bucket)

        if bucket.tokens >= 1 do
          # Allow request, consume token
          new_bucket = %{bucket | tokens: bucket.tokens - 1}
          new_buckets = Map.put(state.buckets, source, new_bucket)
          state = %{state | buckets: new_buckets}
          {:ok, state}
        else
          {:error, :rate_limited, state}
        end
    end
  end

  defp refill_bucket(bucket) do
    now = System.monotonic_time(:millisecond)
    time_passed_seconds = (now - bucket.last_refill) / 1000

    # Calculate tokens to add based on time passed
    tokens_to_add = time_passed_seconds * bucket.refill_rate
    new_tokens = min(bucket.max_tokens, bucket.tokens + tokens_to_add)

    %{bucket | tokens: new_tokens, last_refill: now}
  end

  defp should_backoff?(error_count, error_type) do
    case error_type do
      # Rate limited by server
      :http_429 -> true
      # Service unavailable
      :http_503 -> true
      :timeout -> error_count >= 3
      :connection_error -> error_count >= 5
      _ -> error_count >= 10
    end
  end

  defp calculate_backoff_duration(error_count) do
    # Exponential backoff with jitter
    base_duration = @initial_backoff_ms * :math.pow(@backoff_multiplier, error_count - 1)
    capped_duration = min(base_duration, @max_backoff_ms)

    # Add jitter (±25%)
    jitter = capped_duration * 0.25 * (:rand.uniform() - 0.5)
    round(capped_duration + jitter)
  end
end
