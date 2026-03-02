defmodule PrismaticTrinityNexus.OSINTEngine.RateLimiter do
  @moduledoc """
  Source-specific rate limiting coordinator for the OSINT Engine.

  Manages per-source rate limits to comply with API terms of service
  and avoid IP bans. Each OSINT source has its own token bucket with
  configurable request limits and time windows.

  Features:
  - Per-source token bucket rate limiting
  - Dynamic rate adjustment based on HTTP 429 responses
  - Source priority weighting (high-priority sources get faster refills)
  - Cooldown management after rate limit violations
  - Real-time rate limit status for dashboard display
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test

  invariant :token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test

  require Logger

  @source_limits %{
    "whois" => %{requests: 10, window_ms: 10_000, priority: :normal},
    "dns_records" => %{requests: 20, window_ms: 10_000, priority: :high},
    "certificate_transparency" => %{requests: 5, window_ms: 10_000, priority: :normal},
    "haveibeenpwned" => %{requests: 1, window_ms: 1_500, priority: :high},
    "dehashed" => %{requests: 5, window_ms: 10_000, priority: :normal},
    "hunter_io" => %{requests: 10, window_ms: 60_000, priority: :normal},
    "shodan" => %{requests: 1, window_ms: 1_000, priority: :high},
    "censys" => %{requests: 5, window_ms: 10_000, priority: :normal},
    "virustotal" => %{requests: 4, window_ms: 60_000, priority: :high},
    "ares_cz" => %{requests: 10, window_ms: 10_000, priority: :normal},
    "justice_cz" => %{requests: 5, window_ms: 10_000, priority: :normal},
    "isir_cz" => %{requests: 5, window_ms: 10_000, priority: :normal}
  }

  @default_limit %{requests: 5, window_ms: 10_000, priority: :normal}
  @cooldown_base_ms 5_000
  @max_cooldown_ms 300_000
  @cleanup_interval 120_000

  defstruct [
    :buckets,
    :cooldowns,
    :violation_counts,
    :statistics
  ]

  # --- Public API ---

  @doc """
  Requests permission to query a specific OSINT source.

  Returns `:ok` if allowed, or `{:wait, milliseconds}` if the caller
  should wait before retrying.
  """
  @spec request_permission(String.t()) :: :ok | {:wait, pos_integer()}
  def request_permission(source_name) do
    GenServer.call(__MODULE__, {:request_permission, source_name})
  end

  @doc """
  Reports that a source returned HTTP 429 (rate limited).

  Activates an exponential cooldown for the source.
  """
  @spec report_rate_limited(String.t()) :: :ok
  def report_rate_limited(source_name) do
    GenServer.cast(__MODULE__, {:rate_limited, source_name})
  end

  @doc """
  Reports a successful request to a source, resetting any cooldown escalation.
  """
  @spec report_success(String.t()) :: :ok
  def report_success(source_name) do
    GenServer.cast(__MODULE__, {:success, source_name})
  end

  @doc """
  Returns rate limit status for all tracked sources.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Returns rate limit status for a specific source.
  """
  @spec get_source_status(String.t()) :: map()
  def get_source_status(source_name) do
    GenServer.call(__MODULE__, {:get_source_status, source_name})
  end

  @doc """
  Registers a custom rate limit for a source.
  """
  @spec register_source(String.t(), pos_integer(), pos_integer(), atom()) :: :ok
  def register_source(source_name, requests, window_ms, priority \\ :normal) do
    GenServer.call(__MODULE__, {:register_source, source_name, requests, window_ms, priority})
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    now = System.monotonic_time(:millisecond)

    buckets =
      @source_limits
      |> Enum.into(%{}, fn {source, config} ->
        {source, %{
          tokens: config.requests,
          limit: config.requests,
          window_ms: config.window_ms,
          priority: config.priority,
          last_refill: now
        }}
      end)

    state = %__MODULE__{
      buckets: buckets,
      cooldowns: %{},
      violation_counts: %{},
      statistics: %{
        total_requests: 0,
        total_allowed: 0,
        total_throttled: 0,
        total_violations: 0,
        by_source: %{}
      }
    }

    schedule_cleanup()

    Logger.info("OSINT RateLimiter initialized with #{map_size(buckets)} source limits")
    {:ok, state}
  end

  @impl true
  def handle_call({:request_permission, source_name}, _from, state) do
    now = System.monotonic_time(:millisecond)

    # Check cooldown first
    case check_cooldown(source_name, now, state) do
      {:cooldown, wait_ms} ->
        new_stats = update_stats(state.statistics, source_name, :throttled)
        {:reply, {:wait, wait_ms}, %{state | statistics: new_stats}}

      :clear ->
        # Refill and check bucket
        bucket = get_or_create_bucket(source_name, state.buckets)
        refilled = refill_bucket(bucket, now)

        if refilled.tokens > 0 do
          consumed = %{refilled | tokens: refilled.tokens - 1}
          new_buckets = Map.put(state.buckets, source_name, consumed)
          new_stats = update_stats(state.statistics, source_name, :allowed)
          {:reply, :ok, %{state | buckets: new_buckets, statistics: new_stats}}
        else
          wait_ms = refilled.window_ms - (now - refilled.last_refill)
          new_stats = update_stats(state.statistics, source_name, :throttled)
          new_buckets = Map.put(state.buckets, source_name, refilled)
          {:reply, {:wait, max(1, wait_ms)}, %{state | buckets: new_buckets, statistics: new_stats}}
        end
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    now = System.monotonic_time(:millisecond)

    status =
      state.buckets
      |> Enum.into(%{}, fn {source, bucket} ->
        refilled = refill_bucket(bucket, now)
        cooldown_remaining = get_cooldown_remaining(source, now, state)

        {source, %{
          tokens_remaining: refilled.tokens,
          limit: refilled.limit,
          window_ms: refilled.window_ms,
          priority: refilled.priority,
          cooldown_remaining_ms: cooldown_remaining,
          is_available: refilled.tokens > 0 and cooldown_remaining == 0,
          violation_count: Map.get(state.violation_counts, source, 0)
        }}
      end)

    {:reply, %{sources: status, statistics: state.statistics}, state}
  end

  @impl true
  def handle_call({:get_source_status, source_name}, _from, state) do
    now = System.monotonic_time(:millisecond)
    bucket = get_or_create_bucket(source_name, state.buckets)
    refilled = refill_bucket(bucket, now)
    cooldown_remaining = get_cooldown_remaining(source_name, now, state)

    status = %{
      source: source_name,
      tokens_remaining: refilled.tokens,
      limit: refilled.limit,
      window_ms: refilled.window_ms,
      priority: refilled.priority,
      cooldown_remaining_ms: cooldown_remaining,
      is_available: refilled.tokens > 0 and cooldown_remaining == 0,
      violation_count: Map.get(state.violation_counts, source_name, 0),
      source_stats: Map.get(state.statistics.by_source, source_name, %{allowed: 0, throttled: 0})
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:register_source, source_name, requests, window_ms, priority}, _from, state) do
    now = System.monotonic_time(:millisecond)

    bucket = %{
      tokens: requests,
      limit: requests,
      window_ms: window_ms,
      priority: priority,
      last_refill: now
    }

    new_buckets = Map.put(state.buckets, source_name, bucket)
    Logger.debug("Registered OSINT rate limit: #{source_name} (#{requests}/#{window_ms}ms)")
    {:reply, :ok, %{state | buckets: new_buckets}}
  end

  @impl true
  def handle_cast({:rate_limited, source_name}, state) do
    violation_count = Map.get(state.violation_counts, source_name, 0) + 1
    cooldown_ms = min(@cooldown_base_ms * :math.pow(2, violation_count - 1), @max_cooldown_ms)
    now = System.monotonic_time(:millisecond)

    new_cooldowns = Map.put(state.cooldowns, source_name, now + round(cooldown_ms))
    new_violations = Map.put(state.violation_counts, source_name, violation_count)
    new_stats = %{state.statistics | total_violations: state.statistics.total_violations + 1}

    Logger.warning(
      "OSINT source #{source_name} rate limited (violation ##{violation_count}). " <>
        "Cooldown: #{round(cooldown_ms)}ms"
    )

    {:noreply, %{state | cooldowns: new_cooldowns, violation_counts: new_violations, statistics: new_stats}}
  end

  @impl true
  def handle_cast({:success, source_name}, state) do
    # Reduce violation count on success (slow recovery)
    new_violations =
      case Map.get(state.violation_counts, source_name) do
        nil -> state.violation_counts
        count when count > 0 -> Map.put(state.violation_counts, source_name, count - 1)
        _ -> Map.delete(state.violation_counts, source_name)
      end

    {:noreply, %{state | violation_counts: new_violations}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    now = System.monotonic_time(:millisecond)

    # Remove expired cooldowns
    new_cooldowns =
      state.cooldowns
      |> Enum.reject(fn {_source, expires_at} -> now > expires_at end)
      |> Enum.into(%{})

    schedule_cleanup()
    {:noreply, %{state | cooldowns: new_cooldowns}}
  end

  # --- Private helpers ---

  defp get_or_create_bucket(source_name, buckets) do
    case Map.get(buckets, source_name) do
      nil ->
        config = Map.get(@source_limits, source_name, @default_limit)
        now = System.monotonic_time(:millisecond)

        %{
          tokens: config.requests,
          limit: config.requests,
          window_ms: config.window_ms,
          priority: Map.get(config, :priority, :normal),
          last_refill: now
        }

      bucket ->
        bucket
    end
  end

  defp refill_bucket(bucket, now) do
    elapsed = max(0, now - bucket.last_refill)

    if elapsed >= bucket.window_ms do
      windows_elapsed = div(elapsed, bucket.window_ms)
      tokens_to_add = windows_elapsed * bucket.limit
      new_last_refill = bucket.last_refill + windows_elapsed * bucket.window_ms

      %{
        bucket
        | tokens: min(bucket.limit, bucket.tokens + tokens_to_add),
          last_refill: new_last_refill
      }
    else
      bucket
    end
  end

  defp check_cooldown(source_name, now, state) do
    case Map.get(state.cooldowns, source_name) do
      nil -> :clear
      expires_at when now >= expires_at -> :clear
      expires_at -> {:cooldown, expires_at - now}
    end
  end

  defp get_cooldown_remaining(source_name, now, state) do
    case Map.get(state.cooldowns, source_name) do
      nil -> 0
      expires_at when now >= expires_at -> 0
      expires_at -> expires_at - now
    end
  end

  defp update_stats(statistics, source_name, result) do
    source_stats = Map.get(statistics.by_source, source_name, %{allowed: 0, throttled: 0})

    new_source_stats =
      case result do
        :allowed -> %{source_stats | allowed: source_stats.allowed + 1}
        :throttled -> %{source_stats | throttled: source_stats.throttled + 1}
      end

    new_by_source = Map.put(statistics.by_source, source_name, new_source_stats)

    case result do
      :allowed ->
        %{statistics |
          total_requests: statistics.total_requests + 1,
          total_allowed: statistics.total_allowed + 1,
          by_source: new_by_source
        }

      :throttled ->
        %{statistics |
          total_requests: statistics.total_requests + 1,
          total_throttled: statistics.total_throttled + 1,
          by_source: new_by_source
        }
    end
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
