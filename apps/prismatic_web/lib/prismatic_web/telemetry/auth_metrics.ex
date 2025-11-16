defmodule PrismaticWeb.Telemetry.AuthMetrics do
  @moduledoc """
  Telemetry handler for authentication security metrics.

  Tracks comprehensive metrics for:
  - User cache performance (hit rate, latency, memory)
  - Token cleanup operations (runs, deletions, duration)
  - Rate limiting (blocks, lockouts, active limits)
  - Account security (lockouts, failed logins, unlocks)

  ## Telemetry Events

  ### User Cache
  - `[:prismatic_web, :accounts, :user_cache, :hit]` - Cache hit
  - `[:prismatic_web, :accounts, :user_cache, :miss]` - Cache miss
  - `[:prismatic_web, :accounts, :user_cache, :lookup]` - Cache lookup duration

  ### Token Cleanup
  - `[:prismatic_web, :accounts, :token_cleanup, :start]` - Cleanup started
  - `[:prismatic_web, :accounts, :token_cleanup, :stop]` - Cleanup completed
  - `[:prismatic_web, :accounts, :token_cleanup, :exception]` - Cleanup failed

  ### Rate Limiting
  - `[:prismatic_web, :auth, :rate_limit, :blocked]` - Request blocked
  - `[:prismatic_web, :auth, :rate_limit, :lockout_extended]` - Lockout extended
  - `[:prismatic_web, :auth, :rate_limit, :lockout_released]` - Lockout released

  ### Account Security
  - `[:prismatic_web, :accounts, :lockout, :triggered]` - Account locked
  - `[:prismatic_web, :accounts, :lockout, :auto_unlocked]` - Auto unlock
  - `[:prismatic_web, :accounts, :lockout, :admin_unlocked]` - Admin unlock
  """

  use GenServer

  import Telemetry.Metrics

  alias PrismaticWeb.Accounts.UserCache

  require Logger

  @table :auth_metrics_state

  ## Client API

  @doc """
  Starts the auth metrics handler.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns all defined authentication metrics.
  """
  @spec metrics() :: term()
  def metrics do
    [
      # User Cache Metrics
      counter("prismatic_web.accounts.user_cache.hit.count",
        description: "Total user cache hits",
        tags: [:cache_type]
      ),
      counter("prismatic_web.accounts.user_cache.miss.count",
        description: "Total user cache misses",
        tags: [:cache_type]
      ),
      last_value("prismatic_web.accounts.user_cache.size",
        description: "Current user cache size",
        unit: :entry
      ),
      last_value("prismatic_web.accounts.user_cache.memory_bytes",
        description: "User cache memory usage",
        unit: :byte
      ),
      distribution("prismatic_web.accounts.user_cache.lookup.duration",
        description: "User cache lookup duration",
        unit: {:native, :millisecond},
        reporter_options: [buckets: [0.1, 0.5, 1, 5, 10, 50, 100]]
      ),
      summary("prismatic_web.accounts.user_cache.hit_rate",
        description: "User cache hit rate",
        unit: {:percent, :percentage},
        reporter_options: [buckets: [0.5, 0.7, 0.8, 0.9, 0.95, 0.99, 1.0]]
      ),

      # Token Cleanup Metrics
      counter("prismatic_web.accounts.token_cleanup.runs",
        description: "Total token cleanup runs"
      ),
      counter("prismatic_web.accounts.token_cleanup.tokens_deleted",
        description: "Total tokens deleted",
        tags: [:token_type]
      ),
      counter("prismatic_web.accounts.token_cleanup.session_tokens_deleted",
        description: "Session tokens deleted"
      ),
      counter("prismatic_web.accounts.token_cleanup.reset_tokens_deleted",
        description: "Reset tokens deleted"
      ),
      counter("prismatic_web.accounts.token_cleanup.confirm_tokens_deleted",
        description: "Confirmation tokens deleted"
      ),
      distribution("prismatic_web.accounts.token_cleanup.duration",
        description: "Token cleanup duration",
        unit: {:native, :millisecond},
        reporter_options: [buckets: [100, 500, 1000, 5000, 10_000, 30_000]]
      ),
      last_value("prismatic_web.accounts.token_cleanup.last_run_at",
        description: "Last token cleanup timestamp",
        unit: :second
      ),

      # Rate Limiting Metrics
      counter("prismatic_web.auth.rate_limit.blocked.count",
        description: "Total rate limit blocks",
        tags: [:limit_type, :ip_prefix]
      ),
      counter("prismatic_web.auth.rate_limit.ip_blocked.count",
        description: "IP-based rate limit blocks",
        tags: [:ip_prefix]
      ),
      counter("prismatic_web.auth.rate_limit.email_blocked.count",
        description: "Email-based rate limit blocks"
      ),
      counter("prismatic_web.auth.rate_limit.lockout_extended.count",
        description: "Rate limit lockout extensions",
        tags: [:extension_count]
      ),
      distribution("prismatic_web.auth.rate_limit.lockout_duration",
        description: "Rate limit lockout duration",
        unit: :second,
        reporter_options: [buckets: [60, 300, 900, 1800, 3600, 7200]]
      ),
      last_value("prismatic_web.auth.rate_limit.active_lockouts",
        description: "Currently active rate limit lockouts",
        unit: :entry
      ),

      # Account Lockout Metrics
      counter("prismatic_web.accounts.lockout.triggered.count",
        description: "Total account lockouts triggered",
        tags: [:reason]
      ),
      counter("prismatic_web.accounts.lockout.auto_unlocked.count",
        description: "Automatic account unlocks"
      ),
      counter("prismatic_web.accounts.lockout.admin_unlocked.count",
        description: "Admin-initiated account unlocks",
        tags: [:admin_id]
      ),
      last_value("prismatic_web.accounts.lockout.currently_locked",
        description: "Currently locked accounts",
        unit: :account
      ),
      distribution("prismatic_web.accounts.lockout.duration",
        description: "Account lockout duration",
        unit: :second,
        reporter_options: [buckets: [300, 900, 1800, 3600, 7200, 14_400, 28_800]]
      ),

      # Security Events
      counter("prismatic_web.auth.failed_login.count",
        description: "Failed login attempts",
        tags: [:reason]
      ),
      counter("prismatic_web.auth.successful_login.count",
        description: "Successful logins"
      ),
      counter("prismatic_web.auth.brute_force_detected.count",
        description: "Brute force attacks detected",
        tags: [:ip_prefix]
      ),
      counter("prismatic_web.auth.credential_stuffing_detected.count",
        description: "Credential stuffing attacks detected"
      )
    ]
  end

  @doc """
  Returns current authentication statistics.
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Returns cache hit rate percentage.
  """
  @spec cache_hit_rate() :: term()
  def cache_hit_rate do
    GenServer.call(__MODULE__, :cache_hit_rate)
  end

  @doc """
  Returns health status of authentication system.
  """
  @spec health_status() :: term()
  def health_status do
    GenServer.call(__MODULE__, :health_status)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    # Create ETS table for metric state
    :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])

    # Initialize counters
    :ets.insert(@table, {:cache_hits, 0})
    :ets.insert(@table, {:cache_misses, 0})
    :ets.insert(@table, {:cleanup_runs, 0})
    :ets.insert(@table, {:tokens_deleted, %{}})
    :ets.insert(@table, {:rate_limit_blocks, 0})
    :ets.insert(@table, {:active_lockouts, 0})
    :ets.insert(@table, {:account_lockouts, 0})

    # Attach telemetry handlers
    attach_handlers()

    # Schedule periodic stats update
    schedule_stats_update()

    Logger.info("[AuthMetrics] Telemetry handler started")

    {:ok, %{}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_stats, _from, state) do
    stats = %{
      cache: get_cache_stats(),
      token_cleanup: get_cleanup_stats(),
      rate_limiting: get_rate_limit_stats(),
      account_security: get_account_stats(),
      timestamp: DateTime.utc_now()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:cache_hit_rate, _from, state) do
    [{:cache_hits, hits}] = :ets.lookup(@table, :cache_hits)
    [{:cache_misses, misses}] = :ets.lookup(@table, :cache_misses)

    rate =
      case hits + misses do
        0 -> 0.0
        total -> hits / total * 100
      end

    {:reply, rate, state}
  end

  @impl true
  def handle_call(:health_status, _from, state) do
    cache_hit_rate = calculate_hit_rate()
    cleanup_delay = check_cleanup_delay()
    active_lockouts = get_active_lockouts_count()

    status =
      cond do
        cache_hit_rate < 0.8 -> :degraded
        cleanup_delay > 3600 * 25 -> :warning
        active_lockouts > 100 -> :warning
        true -> :healthy
      end

    health = %{
      status: status,
      cache_hit_rate: cache_hit_rate,
      cleanup_delay_seconds: cleanup_delay,
      active_lockouts: active_lockouts,
      checks: %{
        cache_performance: if(cache_hit_rate >= 0.8, do: :pass, else: :fail),
        token_cleanup: if(cleanup_delay <= 3600 * 25, do: :pass, else: :fail),
        lockout_threshold: if(active_lockouts <= 100, do: :pass, else: :warn)
      }
    }

    {:reply, health, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:update_stats, state) do
    update_periodic_stats()
    schedule_stats_update()
    {:noreply, state}
  end

  ## Private Functions

  defp attach_handlers do
    events = [
      [:prismatic_web, :accounts, :user_cache, :hit],
      [:prismatic_web, :accounts, :user_cache, :miss],
      [:prismatic_web, :accounts, :user_cache, :lookup],
      [:prismatic_web, :accounts, :token_cleanup, :start],
      [:prismatic_web, :accounts, :token_cleanup, :stop],
      [:prismatic_web, :auth, :rate_limit, :blocked],
      [:prismatic_web, :auth, :rate_limit, :lockout_extended],
      [:prismatic_web, :accounts, :lockout, :triggered],
      [:prismatic_web, :accounts, :lockout, :auto_unlocked],
      [:prismatic_web, :accounts, :lockout, :admin_unlocked]
    ]

    :telemetry.attach_many(
      "auth-metrics-handler",
      events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc false
  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :user_cache, :hit], _measurements, _metadata, _config) do
    :ets.update_counter(@table, :cache_hits, 1, {:cache_hits, 0})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :user_cache, :miss], _measurements, _metadata, _config) do
    :ets.update_counter(@table, :cache_misses, 1, {:cache_misses, 0})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :token_cleanup, :stop], _measurements, metadata, _config) do
    :ets.update_counter(@table, :cleanup_runs, 1, {:cleanup_runs, 0})

    # Track tokens deleted by type
    deleted_by_type = Map.get(metadata, :deleted_by_type, %{})

    :ets.insert(@table, {:last_cleanup_at, System.system_time(:second)})
    :ets.insert(@table, {:last_cleanup_deleted, Map.get(metadata, :total_deleted, 0)})

    # Update tokens_deleted map
    [{:tokens_deleted, current}] = :ets.lookup(@table, :tokens_deleted)

    updated =
      Enum.reduce(deleted_by_type, current, fn {type, count}, acc ->
        Map.update(acc, type, count, &(&1 + count))
      end)

    :ets.insert(@table, {:tokens_deleted, updated})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :auth, :rate_limit, :blocked], _measurements, metadata, _config) do
    :ets.update_counter(@table, :rate_limit_blocks, 1, {:rate_limit_blocks, 0})

    # Track by IP prefix for attack pattern detection
    ip = Map.get(metadata, :ip, "unknown")
    ip_prefix = extract_ip_prefix(ip)

    key = {:rate_limit_by_ip, ip_prefix}
    :ets.update_counter(@table, key, 1, {key, 0})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :lockout, :triggered], _measurements, _metadata, _config) do
    :ets.update_counter(@table, :account_lockouts, 1, {:account_lockouts, 0})
    :ets.update_counter(@table, :active_lockouts, 1, {:active_lockouts, 0})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :lockout, :auto_unlocked], _measurements, _metadata, _config) do
    :ets.update_counter(@table, :active_lockouts, -1, {:active_lockouts, 0})
  end

  @spec handle_event(term(), term(), term(), term(), term(), term(), term()) :: term()
  def handle_event([:prismatic_web, :accounts, :lockout, :admin_unlocked], _measurements, _metadata, _config) do
    :ets.update_counter(@table, :active_lockouts, -1, {:active_lockouts, 0})
  end

  @spec handle_event(term(), term(), term(), term()) :: term()
  def handle_event(_event, _measurements, _metadata, _config) do
    # Ignore other events
    :ok
  end

  defp get_cache_stats do
    [{:cache_hits, hits}] = :ets.lookup(@table, :cache_hits)
    [{:cache_misses, misses}] = :ets.lookup(@table, :cache_misses)

    total = hits + misses
    hit_rate = if total > 0, do: hits / total, else: 0.0

    # Get cache size from UserCache if available
    cache_info =
      try do
        if Code.ensure_loaded?(UserCache) do
          UserCache.stats()
        else
          %{size: 0, memory_bytes: 0}
        end
      rescue
        _ -> %{size: 0, memory_bytes: 0}
      end

    %{
      hits: hits,
      misses: misses,
      total_lookups: total,
      hit_rate: Float.round(hit_rate * 100, 2),
      size: Map.get(cache_info, :size, 0),
      memory_bytes: Map.get(cache_info, :memory_bytes, 0),
      memory_mb: Float.round(Map.get(cache_info, :memory_bytes, 0) / 1_000_000, 2)
    }
  end

  defp get_cleanup_stats do
    [{:cleanup_runs, runs}] = :ets.lookup(@table, :cleanup_runs)
    [{:tokens_deleted, deleted_by_type}] = :ets.lookup(@table, :tokens_deleted)

    last_run_at =
      case :ets.lookup(@table, :last_cleanup_at) do
        [{:last_cleanup_at, timestamp}] -> timestamp
        [] -> nil
      end

    last_deleted =
      case :ets.lookup(@table, :last_cleanup_deleted) do
        [{:last_cleanup_deleted, count}] -> count
        [] -> 0
      end

    %{
      total_runs: runs,
      last_run_at: safe_from_unix(last_run_at),
      last_run_deleted: last_deleted,
      deleted_by_type: deleted_by_type,
      total_deleted: Enum.sum(Map.values(deleted_by_type))
    }
  end

  defp safe_from_unix(nil), do: nil
  defp safe_from_unix(ts) when is_integer(ts) and ts > 0, do: DateTime.from_unix!(ts)
  defp safe_from_unix(_), do: nil

  defp get_rate_limit_stats do
    [{:rate_limit_blocks, total_blocks}] = :ets.lookup(@table, :rate_limit_blocks)

    # Get blocks by IP prefix
    ip_blocks =
      @table
      |> :ets.match({{:rate_limit_by_ip, :"$1"}, :"$2"})
      |> Enum.map(fn [prefix, count] -> {prefix, count} end)
      |> Enum.sort_by(fn {_prefix, count} -> count end, :desc)
      |> Enum.take(10)

    %{
      total_blocks: total_blocks,
      top_blocked_ips: ip_blocks,
      active_lockouts: get_active_lockouts_count()
    }
  end

  defp get_account_stats do
    [{:account_lockouts, total}] = :ets.lookup(@table, :account_lockouts)
    [{:active_lockouts, active}] = :ets.lookup(@table, :active_lockouts)

    %{
      total_lockouts: total,
      currently_locked: active,
      unlocked_count: total - active
    }
  end

  defp calculate_hit_rate do
    [{:cache_hits, hits}] = :ets.lookup(@table, :cache_hits)
    [{:cache_misses, misses}] = :ets.lookup(@table, :cache_misses)

    case hits + misses do
      0 -> 0.0
      total -> hits / total
    end
  end

  defp check_cleanup_delay do
    case :ets.lookup(@table, :last_cleanup_at) do
      [{:last_cleanup_at, timestamp}] ->
        System.system_time(:second) - timestamp

      [] ->
        # No cleanup run yet
        0
    end
  end

  defp get_active_lockouts_count do
    case :ets.lookup(@table, :active_lockouts) do
      [{:active_lockouts, count}] -> count
      [] -> 0
    end
  end

  defp extract_ip_prefix(ip) when is_binary(ip) do
    # Extract /24 prefix for IPv4 (e.g., "192.168.1" from "192.168.1.100")
    ip
    |> String.split(".")
    |> Enum.take(3)
    |> Enum.join(".")
  end

  defp extract_ip_prefix(_), do: "unknown"

  defp schedule_stats_update do
    # Update stats every 10 seconds
    Process.send_after(self(), :update_stats, 10_000)
  end

  defp update_periodic_stats do
    # Emit current state as telemetry events for external reporters
    stats = get_cache_stats()

    :telemetry.execute(
      [:prismatic_web, :accounts, :user_cache, :stats],
      %{
        hit_rate: stats.hit_rate,
        size: stats.size,
        memory_bytes: stats.memory_bytes
      },
      %{}
    )
  end
end
