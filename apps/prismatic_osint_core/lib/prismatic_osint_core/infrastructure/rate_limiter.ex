defmodule PrismaticOsintCore.Infrastructure.RateLimiter do
  @moduledoc """
  Production-grade rate limiter for external API calls using token bucket algorithm.

  Ensures compliance with API rate limits and prevents excessive requests that could
  lead to API bans or degraded service.

  ## Features

  - **Token Bucket Algorithm** - Smooth rate limiting with burst capacity
  - **Per-Source Limits** - Different limits for each data source
  - **ETS Storage** - High-performance concurrent access
  - **Automatic Refill** - Background process refills tokens periodically
  - **Graceful Degradation** - Returns `:rate_limited` instead of crashing

  ## Configuration

  Rate limits are configured per source with three parameters:

  - `max_tokens` - Maximum burst capacity (requests that can be made immediately)
  - `refill_rate` - Tokens added per second
  - `refill_interval` - How often to refill (milliseconds)

  ## Usage

      # Check if request is allowed
      case RateLimiter.check_rate_limit("czech_ares") do
        :ok ->
          # Proceed with API call
          make_api_call()
        {:error, :rate_limited} ->
          # Wait or skip
          {:error, :rate_limited}
      end

      # Wait for rate limit to clear
      RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)

  ## Architecture

  Uses ETS table for O(1) token lookups with atomic operations.
  Background GenServer refills tokens periodically based on configured rates.

  **Phase 3 - Mission Bravo**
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

  @table_name :osint_rate_limits
  # Refill every 1 second
  @refill_interval 1_000

  # Rate limit configurations per source (requests per second)
  @source_limits %{
    # Czech sources - conservative limits
    "czech_ares" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},
    "czech_justice" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},
    "czech_media" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},
    "cuzk" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},

    # Email validation - moderate limits
    "email_validator" => %{max_tokens: 20, refill_rate: 5, refill_interval: @refill_interval},
    "breach_database" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},

    # Social sources - strict limits (often have aggressive rate limiting)
    "linkedin" => %{max_tokens: 5, refill_rate: 1, refill_interval: @refill_interval},
    "twitter" => %{max_tokens: 15, refill_rate: 3, refill_interval: @refill_interval},
    "facebook" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval},

    # Default for unknown sources
    "default" => %{max_tokens: 10, refill_rate: 2, refill_interval: @refill_interval}
  }

  defstruct [:source_name, :current_tokens, :max_tokens, :refill_rate, :last_refill]

  @type t :: %__MODULE__{
          source_name: String.t(),
          current_tokens: float(),
          max_tokens: non_neg_integer(),
          refill_rate: non_neg_integer(),
          last_refill: integer()
        }

  ## Client API

  @doc """
  Starts the rate limiter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request to the given source is allowed under current rate limits.

  Returns `:ok` if allowed, or `{:error, :rate_limited}` if limit exceeded.

  ## Examples

      iex> RateLimiter.check_rate_limit("czech_ares")
      :ok

      iex> RateLimiter.check_rate_limit("czech_ares")
      {:error, :rate_limited}
  """
  @spec check_rate_limit(String.t()) :: :ok | {:error, :rate_limited}
  def check_rate_limit(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        # First request for this source - initialize
        initialize_source(source_name)
        :ok

      [{^source_name, current_tokens, _max_tokens, _refill_rate, _last_refill}] ->
        if current_tokens >= 1.0 do
          # Consume 1 token
          new_tokens = current_tokens - 1.0
          :ets.update_element(@table_name, source_name, {2, new_tokens})
          :ok
        else
          {:error, :rate_limited}
        end
    end
  end

  @doc """
  Waits for rate limit to clear for the given source.

  Polls every 100ms until tokens are available or timeout is reached.

  ## Options

  - `:timeout` - Maximum time to wait in milliseconds (default: 5000)
  - `:poll_interval` - How often to check in milliseconds (default: 100)

  ## Examples

      # Wait for rate limit with 5 second timeout
      PrismaticOsintCore.Infrastructure.RateLimiter.wait_for_rate_limit("czech_ares", timeout: 5_000)
      #=> :ok

      # Timeout if rate limit doesn't clear
      PrismaticOsintCore.Infrastructure.RateLimiter.wait_for_rate_limit("exhausted_source", timeout: 100)
      #=> {:error, :timeout}
  """
  @spec wait_for_rate_limit(String.t(), keyword()) :: :ok | {:error, :timeout}
  def wait_for_rate_limit(source_name, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    poll_interval = Keyword.get(opts, :poll_interval, 100)

    wait_for_rate_limit_loop(
      source_name,
      timeout,
      poll_interval,
      System.monotonic_time(:millisecond)
    )
  end

  # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
  defp wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time) do
    case check_rate_limit(source_name) do
      :ok ->
        :ok

      {:error, :rate_limited} ->
        elapsed = System.monotonic_time(:millisecond) - start_time

        if elapsed >= timeout do
          {:error, :timeout}
        else
          # ARCHER SUPREME: Use receive/after instead of blocking Process.sleep
          receive do
            :retry_now ->
              wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time)
          after
            poll_interval ->
              wait_for_rate_limit_loop(source_name, timeout, poll_interval, start_time)
          end
        end
    end
  end

  @doc """
  Gets current rate limit status for a source.

  Returns a map with current tokens, max tokens, and refill rate.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.get_status("czech_ares")
      #=> %{source: "czech_ares", current_tokens: 8.5, max_tokens: 10, refill_rate: 2, last_refill: ...}
  """
  @spec get_status(String.t()) :: map() | nil
  def get_status(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        nil

      [{^source_name, current_tokens, max_tokens, refill_rate, last_refill}] ->
        %{
          source: source_name,
          current_tokens: current_tokens,
          max_tokens: max_tokens,
          refill_rate: refill_rate,
          last_refill: last_refill
        }
    end
  end

  @doc """
  Resets rate limit for a source (sets tokens to maximum).

  Useful for testing or manual intervention.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.reset("czech_ares")
      #=> :ok
  """
  @spec reset(String.t()) :: :ok
  def reset(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        initialize_source(source_name)

      [{^source_name, _current, max_tokens, refill_rate, _last}] ->
        :ets.insert(
          @table_name,
          {source_name, max_tokens, max_tokens, refill_rate, System.monotonic_time(:millisecond)}
        )

        :ok
    end
  end

  @doc """
  Lists all sources and their current rate limit status.

  Returns a list of maps with status for each source.

  ## Examples

      PrismaticOsintCore.Infrastructure.RateLimiter.list_all()
      #=> [%{source: "czech_ares", current_tokens: 8, max_tokens: 10, refill_rate: 2}, ...]
  """
  @spec list_all() :: [map()]
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {source_name, current_tokens, max_tokens, refill_rate, last_refill} ->
      %{
        source: source_name,
        current_tokens: current_tokens,
        max_tokens: max_tokens,
        refill_rate: refill_rate,
        last_refill: last_refill
      }
    end)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for rate limit state (idempotent - check existence first).
    # Use try/rescue to handle TOCTOU race between whereis and new.
    case :ets.whereis(@table_name) do
      :undefined ->
        try do
          :ets.new(@table_name, [
            :named_table,
            :set,
            :public,
            read_concurrency: true,
            write_concurrency: true
          ])
        rescue
          # Table was created by another process between check and create
          ArgumentError -> :ok
        end

      _existing_tid ->
        # Table already exists (e.g., from previous GenServer start in tests)
        :ok
    end

    # Initialize all configured sources
    Enum.each(@source_limits, fn {source_name, config} ->
      initialize_source(source_name, config)
    end)

    # Schedule periodic refill
    schedule_refill()

    Logger.debug("Rate limiter started with #{map_size(@source_limits)} configured sources")

    {:ok, %{}}
  end

  @impl true
  def handle_info(:refill_tokens, state) do
    refill_all_sources()
    schedule_refill()
    {:noreply, state}
  end

  ## Private Functions

  defp initialize_source(source_name, config \\ nil) do
    config = config || Map.get(@source_limits, source_name, @source_limits["default"])

    :ets.insert(@table_name, {
      source_name,
      config.max_tokens,
      config.max_tokens,
      config.refill_rate,
      System.monotonic_time(:millisecond)
    })
  end

  defp refill_all_sources do
    current_time = System.monotonic_time(:millisecond)

    :ets.tab2list(@table_name)
    |> Enum.each(fn {source_name, current_tokens, max_tokens, refill_rate, last_refill} ->
      # Calculate time elapsed since last refill
      elapsed_ms = current_time - last_refill
      elapsed_seconds = elapsed_ms / 1000.0

      # Calculate tokens to add (refill_rate per second)
      tokens_to_add = refill_rate * elapsed_seconds

      # Add tokens but cap at max_tokens
      new_tokens = min(current_tokens + tokens_to_add, max_tokens)

      # Update ETS
      :ets.insert(@table_name, {
        source_name,
        new_tokens,
        max_tokens,
        refill_rate,
        current_time
      })
    end)
  end

  defp schedule_refill do
    Process.send_after(self(), :refill_tokens, @refill_interval)
  end
end
