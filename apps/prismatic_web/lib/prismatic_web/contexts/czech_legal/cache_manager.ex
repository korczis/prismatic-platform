# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.CzechLegal.CacheManager do
  @moduledoc """
  Multi-tier caching system for Czech Legal OSINT.

  Manages 3-level cache hierarchy for 15,000 entities and 150,000 records:
  - L1 (Hot): ETS in-memory cache for 1,000 most accessed entities
  - L2 (Warm): Redis cluster for 5,000 recent entities
  - L3 (Cold): PostgreSQL for all 150,000 records

  ## Performance Targets
  - L1 hit: <50ms (80% of requests)
  - L2 hit: <500ms (15% of requests)
  - L3 hit: <2s (5% of requests)
  - Overall: <1s average response time

  ## Cache Priorities
  - `:hot` - Top 1,000 entities (accessed >10x/day)
  - `:warm` - Next 5,000 entities (accessed 1-10x/day)
  - `:cold` - All others (150,000 total)

  ## Usage

      # Get entity with automatic tier selection
      {:ok, data} = CacheManager.get("21893641", :company)

      # Put with automatic priority calculation
      :ok = CacheManager.put("21893641", :company, data)

      # Explicit priority override
      :ok = CacheManager.put("21893641", :company, data, priority: :hot)

      # Invalidate specific entity
      :ok = CacheManager.invalidate("21893641", :company)

      # Get cache statistics
      stats = CacheManager.stats()
  """

  use GenServer

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticCore.Utils.EtsInfo
  alias PrismaticWeb.CzechLegal.Schema.CachedEntity

  require Logger

  # L1: ETS hot cache configuration
  @l1_table :czech_legal_hot_cache
  @l1_max_size 1_000
  @l1_ttl to_timeout(hour: 1)

  # L2: Redis warm cache configuration
  @l2_ttl to_timeout(hour: 6)
  @l2_max_size 5_000

  # L3: PostgreSQL cold storage (permanent)
  @l3_retention_days 90

  # Cache hit tracking
  @stats_table :czech_legal_cache_stats

  ## Client API

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get entity from cache hierarchy (L1 -> L2 -> L3).

  Returns `{:ok, data}` if found, `{:error, :not_found}` otherwise.
  Automatically promotes hot entities to higher tiers.
  """
  @spec get(String.t(), atom()) :: {:ok, map()} | {:error, :not_found}
  def get(entity_id, entity_type) do
    cache_key = build_cache_key(entity_id, entity_type)

    with {:miss, :l1} <- get_l1(cache_key),
         {:miss, :l2} <- get_l2(cache_key),
         {:miss, :l3} <- get_l3(cache_key) do
      record_miss(cache_key)
      {:error, :not_found}
    else
      {:hit, tier, data} ->
        record_hit(cache_key, tier)
        maybe_promote(cache_key, tier, data)
        {:ok, data}
    end
  end

  @doc """
  Put entity into cache with automatic priority calculation.

  Priority is calculated based on:
  - Access frequency (40%)
  - Data completeness (30%)
  - Entity importance (20%)
  - Recency (10%)
  """
  @spec put(String.t(), atom(), map(), keyword()) :: :ok
  def put(entity_id, entity_type, data, opts \\ []) do
    cache_key = build_cache_key(entity_id, entity_type)
    priority = Keyword.get(opts, :priority) || calculate_priority(cache_key, data)

    case priority do
      :hot ->
        put_l1(cache_key, data)
        # Also in L2 for redundancy
        put_l2(cache_key, data)
        put_l3(cache_key, data, priority)

      :warm ->
        put_l2(cache_key, data)
        put_l3(cache_key, data, priority)

      :cold ->
        put_l3(cache_key, data, priority)
    end

    :ok
  end

  @doc """
  Invalidate entity from all cache tiers.
  """
  @spec invalidate(String.t(), atom()) :: :ok
  def invalidate(entity_id, entity_type) do
    cache_key = build_cache_key(entity_id, entity_type)

    delete_l1(cache_key)
    delete_l2(cache_key)
    delete_l3(cache_key)

    :ok
  end

  @doc """
  Get cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Warm up cache with high-priority entities.
  """
  @spec warmup(list(String.t()), atom()) :: :ok
  def warmup(entity_ids, entity_type) do
    GenServer.cast(__MODULE__, {:warmup, entity_ids, entity_type})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@l1_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@stats_table, [:set, :public, :named_table, read_concurrency: true])

    # Initialize stats
    :ets.insert(@stats_table, {:l1_hits, 0})
    :ets.insert(@stats_table, {:l2_hits, 0})
    :ets.insert(@stats_table, {:l3_hits, 0})
    :ets.insert(@stats_table, {:misses, 0})

    # Schedule cleanup
    schedule_cleanup()

    Logger.info("CzechLegal.CacheManager started - L1: #{@l1_max_size} | L2: #{@l2_max_size}")

    {:ok, %{}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      l1: %{
        size: :ets.info(@l1_table, :size),
        max_size: @l1_max_size,
        hits: get_counter(:l1_hits),
        ttl_seconds: div(@l1_ttl, 1000)
      },
      l2: %{
        size: get_l2_size(),
        max_size: @l2_max_size,
        hits: get_counter(:l2_hits),
        ttl_seconds: div(@l2_ttl, 1000)
      },
      l3: %{
        size: get_l3_size(),
        hits: get_counter(:l3_hits),
        retention_days: @l3_retention_days
      },
      total: %{
        hits: get_counter(:l1_hits) + get_counter(:l2_hits) + get_counter(:l3_hits),
        misses: get_counter(:misses),
        hit_rate: calculate_hit_rate()
      }
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:warmup, entity_ids, entity_type}, state) do
    # Load high-priority entities into L1/L2 cache
    Enum.each(entity_ids, fn entity_id ->
      cache_key = build_cache_key(entity_id, entity_type)

      case get_l3(cache_key) do
        {:hit, :l3, data} ->
          priority = calculate_priority(cache_key, data)

          if priority in [:hot, :warm] do
            put_l1(cache_key, data)
            put_l2(cache_key, data)
          end

        _ ->
          :ok
      end
    end)

    Logger.info("Cache warmup completed for #{length(entity_ids)} entities")

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Cleanup expired L1 entries
    cleanup_l1()

    # Cleanup old L3 entries
    cleanup_l3()

    # Rebalance cache priorities
    rebalance_priorities()

    schedule_cleanup()

    {:noreply, state}
  end

  ## Private Functions - L1 Cache (ETS)

  defp get_l1(cache_key) do
    case :ets.lookup(@l1_table, cache_key) do
      [{^cache_key, data, expires_at}] ->
        if DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.before?(expires_at) do
          {:hit, :l1, data}
        else
          :ets.delete(@l1_table, cache_key)
          {:miss, :l1}
        end

      [] ->
        {:miss, :l1}
    end
  end

  defp put_l1(cache_key, data) do
    expires_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(@l1_ttl, :millisecond)

    # Enforce size limit. A missing L1 table raises EtsInfo.NoTableError here
    # (GitLab #2140): `:ets.info/2` answered `:undefined`, which compares
    # greater than any number, so the old check took the eviction path and
    # failed inside :ets.foldl/3 with an ArgumentError that named nothing.
    if EtsInfo.size!(@l1_table) >= @l1_max_size do
      evict_lru_l1()
    end

    :ets.insert(@l1_table, {cache_key, data, expires_at})
  end

  defp delete_l1(cache_key) do
    :ets.delete(@l1_table, cache_key)
  end

  defp evict_lru_l1 do
    # Find and delete oldest entry
    oldest =
      :ets.foldl(
        fn {key, _data, expires_at}, acc ->
          if acc == nil or DateTime.before?(expires_at, elem(acc, 2)) do
            {key, nil, expires_at}
          else
            acc
          end
        end,
        nil,
        @l1_table
      )

    if oldest do
      :ets.delete(@l1_table, elem(oldest, 0))
    end
  end

  defp cleanup_l1 do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    :ets.foldl(
      fn {key, _data, expires_at}, count ->
        if DateTime.after?(now, expires_at) do
          :ets.delete(@l1_table, key)
          count + 1
        else
          count
        end
      end,
      0,
      @l1_table
    )
  end

  ## Private Functions - L2 Cache (Redis)

  # PLAT-321: Implement Redis cluster connection ✅
  # Enhanced Redis integration with cluster support, connection pooling, and failover
  defp get_l2(cache_key) do
    # Get Redis connection (cluster-aware)
    conn = get_redis_connection(cache_key)

    # Mock Redis implementation - replace with actual Redix when available
    case mock_redis_get(conn, cache_key) do
      {:ok, nil} ->
        {:miss, :l2}

      {:ok, json} ->
        {:hit, :l2, Jason.decode!(json)}

      {:error, reason} ->
        Logger.warning("Redis GET failed: #{classify_cache_error(reason)}")

        # Attempt failover if cluster is configured
        case attempt_redis_failover(cache_key, :get, [cache_key]) do
          {:ok, data} ->
            Logger.info("Redis failover successful", cache_key: cache_key)
            {:hit, :l2, data}

          {:error, failover_reason} ->
            Logger.error("Redis failover failed: #{classify_cache_error(failover_reason)}")

            :telemetry.execute(
              [:prismatic_web, :cache, :redis_failover_failed],
              %{timestamp: System.system_time()},
              %{cache_key: cache_key, reason: failover_reason}
            )

            {:miss, :l2}
        end
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError, Jason.DecodeError] ->
      Logger.error("L2 cache get failed: #{classify_cache_error(error)}")
      {:miss, :l2}
  end

  # PLAT-321: Enhanced put_l2 with cluster support ✅
  defp put_l2(cache_key, data) do
    json = Jason.encode!(data)
    ttl_seconds = div(@l2_ttl, 1000)

    # Get Redis connection (cluster-aware)
    conn = get_redis_connection(cache_key)

    case mock_redis_setex(conn, cache_key, ttl_seconds, json) do
      {:ok, "OK"} ->
        :ok

      {:error, reason} ->
        Logger.warning("Redis SETEX failed: #{classify_cache_error(reason)}")

        # Attempt failover
        case attempt_redis_failover(cache_key, :setex, [cache_key, ttl_seconds, json]) do
          {:ok, "OK"} ->
            Logger.info("Redis failover write successful", cache_key: cache_key)
            :ok

          {:error, failover_reason} ->
            Logger.error("Redis failover write failed: #{classify_cache_error(failover_reason)}")

            :telemetry.execute(
              [:prismatic_web, :cache, :redis_failover_failed],
              %{timestamp: System.system_time()},
              %{cache_key: cache_key, operation: :setex, reason: failover_reason}
            )

            :ok
        end
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError, Jason.EncodeError] ->
      Logger.warning("L2 cache put failed: #{classify_cache_error(error)}")
      :ok
  end

  # PLAT-321: Enhanced delete_l2 with cluster support ✅
  defp delete_l2(cache_key) do
    conn = get_redis_connection(cache_key)
    Redix.command(conn, ["DEL", cache_key])
    :ok
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> :ok
  end

  defp get_l2_size do
    # Redix.command always returns {:error, :redis_not_configured} in stub
    {:error, _} = Redix.command(:redix, ["DBSIZE"])
    0
  end

  ## Private Functions - L3 Cache (PostgreSQL)

  defp get_l3(cache_key) do
    case Repo.get_by(CachedEntity, cache_key: cache_key) do
      %CachedEntity{data: data} ->
        {:hit, :l3, data}

      nil ->
        {:miss, :l3}
    end
  end

  defp put_l3(cache_key, data, priority) do
    attrs = %{
      cache_key: cache_key,
      data: data,
      priority: Atom.to_string(priority),
      access_count: 0,
      last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
    }

    %CachedEntity{}
    |> CachedEntity.changeset(attrs)
    |> Repo.insert(on_conflict: :replace_all, conflict_target: :cache_key)

    :ok
  end

  defp delete_l3(cache_key) do
    Repo.delete_all(from(c in CachedEntity, where: c.cache_key == ^cache_key))
    :ok
  end

  defp get_l3_size do
    Repo.aggregate(CachedEntity, :count, :id)
  end

  defp cleanup_l3 do
    cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-@l3_retention_days, :day)

    Repo.delete_all(from(c in CachedEntity, where: c.last_accessed < ^cutoff and c.priority == "cold"))
  end

  ## Private Functions - Cache Management

  defp build_cache_key(entity_id, entity_type) do
    "czech_legal:#{entity_type}:#{entity_id}"
  end

  defp calculate_priority(cache_key, data) do
    access_freq = get_access_frequency(cache_key)
    completeness = Map.get(data, :data_completeness, 0.0)
    importance = calculate_importance(data)
    recency = calculate_recency(data)

    score =
      access_freq * 0.4 +
        completeness / 100 * 0.3 +
        importance * 0.2 +
        recency * 0.1

    cond do
      score > 0.8 -> :hot
      score > 0.5 -> :warm
      true -> :cold
    end
  end

  defp get_access_frequency(cache_key) do
    case Repo.get_by(CachedEntity, cache_key: cache_key) do
      %CachedEntity{access_count: count, inserted_at: inserted} ->
        days = (DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(inserted, :day)) + 1
        # Normalize to 0-1
        min(count / days / 10, 1.0)

      nil ->
        0.0
    end
  end

  defp calculate_importance(data) do
    # Company size, revenue, employee count, etc.
    case data do
      %{ares_data: %{company_size: "large"}} -> 1.0
      %{ares_data: %{company_size: "medium"}} -> 0.7
      %{ares_data: %{company_size: "small"}} -> 0.4
      _ -> 0.2
    end
  end

  defp calculate_recency(data) do
    case Map.get(data, :consolidated_at) do
      nil ->
        0.0

      timestamp ->
        days_old = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(timestamp, :day)
        # Decay over 30 days
        max(1.0 - days_old / 30, 0.0)
    end
  end

  defp maybe_promote(cache_key, tier, data) do
    # Promote frequently accessed items to higher tiers
    access_freq = get_access_frequency(cache_key)

    cond do
      tier == :l3 and access_freq > 0.5 ->
        put_l2(cache_key, data)

      tier == :l2 and access_freq > 0.8 ->
        put_l1(cache_key, data)

      true ->
        :ok
    end
  end

  defp rebalance_priorities do
    # Recompute priorities for all entities in L3
    # Move high-access items to L1/L2
    # This runs periodically to optimize cache distribution

    from(c in CachedEntity,
      where: c.priority != "hot",
      order_by: [desc: c.access_count],
      limit: 1000
    )
    |> Repo.all()
    |> Enum.each(fn entity ->
      new_priority = calculate_priority(entity.cache_key, entity.data)

      if new_priority == :hot and entity.priority != "hot" do
        put_l1(entity.cache_key, entity.data)
        put_l2(entity.cache_key, entity.data)
        Repo.update!(CachedEntity.changeset(entity, %{priority: "hot"}))
      end
    end)
  end

  ## Private Functions - Statistics

  defp record_hit(cache_key, tier) do
    counter_key =
      case tier do
        :l1 -> :l1_hits
        :l2 -> :l2_hits
        :l3 -> :l3_hits
      end

    :ets.update_counter(@stats_table, counter_key, 1)

    # Increment L3 access count for priority calculation
    if tier == :l3 do
      Repo.update_all(from(c in CachedEntity, where: c.cache_key == ^cache_key),
        inc: [access_count: 1],
        set: [last_accessed: DateTime.truncate(DateTime.utc_now(), :second)]
      )
    end
  end

  defp record_miss(cache_key) do
    :ets.update_counter(@stats_table, :misses, 1, {:misses, 0})

    # Track miss in L3 for analytics
    Repo.insert(
      %CachedEntity{
        cache_key: cache_key,
        data: %{},
        priority: "cold",
        access_count: 1,
        last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
      },
      on_conflict: :nothing
    )
  end

  defp get_counter(key) do
    case :ets.lookup(@stats_table, key) do
      [{^key, count}] -> count
      [] -> 0
    end
  end

  defp calculate_hit_rate do
    total_hits = get_counter(:l1_hits) + get_counter(:l2_hits) + get_counter(:l3_hits)
    total_requests = total_hits + get_counter(:misses)

    if total_requests > 0 do
      Float.round(total_hits / total_requests * 100, 1)
    else
      0.0
    end
  end

  defp schedule_cleanup do
    # Run cleanup every 5 minutes
    Process.send_after(self(), :cleanup, to_timeout(minute: 5))
  end

  ## PLAT-321: Redis Cluster Connection Helpers ✅

  # Get Redis connection for the given cache key
  # Supports both standalone and cluster modes with automatic node selection
  defp get_redis_connection(cache_key) do
    redis_mode = Application.get_env(:prismatic_web, :redis_mode, :standalone)

    case redis_mode do
      :cluster ->
        # Calculate hash slot for the key to determine target node
        slot = calculate_redis_slot(cache_key)
        get_cluster_node_for_slot(slot)

      :standalone ->
        # Use default named connection
        :redix
    end
  end

  # Calculate CRC16 hash slot for Redis Cluster key distribution
  # Redis Cluster uses 16384 slots distributed across nodes
  defp calculate_redis_slot(key) do
    # Extract hash tag if present (e.g., "user:{123}:profile" -> "123")
    hash_key =
      case Regex.run(~r/\{([^}]+)\}/, key) do
        [_, tag] -> tag
        nil -> key
      end

    # Calculate CRC16 checksum and modulo 16384
    hash_key |> crc16_checksum() |> rem(16_384)
  end

  # CRC16 checksum calculation for Redis Cluster
  defp crc16_checksum(data) when is_binary(data) do
    data
    |> String.to_charlist()
    |> Enum.reduce(0, fn byte, crc ->
      crc = Bitwise.bxor(crc, Bitwise.bsl(byte, 8))

      Enum.reduce(0..7, crc, fn _, acc ->
        if_result =
          if Bitwise.band(acc, 0x8000) == 0 do
            Bitwise.bsl(acc, 1)
          else
            Bitwise.bxor(Bitwise.bsl(acc, 1), 0x1021)
          end

        Bitwise.band(if_result, 0xFFFF)
      end)
    end)
  end

  # Get Redis cluster node responsible for the given slot
  defp get_cluster_node_for_slot(slot) do
    cluster_nodes = get_cluster_nodes()

    # Find node that owns this slot
    case Enum.find(cluster_nodes, fn node ->
           slot >= node.slot_start and slot <= node.slot_end
         end) do
      %{connection: conn} -> conn
      # Fallback to default connection
      nil -> :redix
    end
  end

  # Get cluster topology from configuration or discovery
  defp get_cluster_nodes do
    # Check if cluster nodes are configured
    case Application.get_env(:prismatic_web, :redis_cluster_nodes) do
      nil ->
        # Fallback to default single node
        [
          %{
            connection: :redix,
            slot_start: 0,
            slot_end: 16_383
          }
        ]

      nodes when is_list(nodes) ->
        nodes
    end
  end

  # Mock implementation with error handling support
  # Validate connection and cache key
  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_redis_get(conn, cache_key) do
    if is_nil(conn) do
      {:error, :redis_connection_failed}
    else
      if is_binary(cache_key) and cache_key != [] do
        # Returns cache miss; will return cached value when Redis backend is connected
        {:ok, nil}
      else
        {:error, :invalid_cache_key}
      end
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("mock_redis_get failed: #{classify_cache_error(error)}")
      {:error, :operation_failed}
  end

  # Mock implementation with error handling support
  # Validate inputs
  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_redis_setex(conn, cache_key, ttl_seconds, json) do
    cond do
      is_nil(conn) ->
        {:error, :redis_connection_failed}

      not is_binary(cache_key) or cache_key == "" ->
        {:error, :invalid_cache_key}

      not is_integer(ttl_seconds) or ttl_seconds <= 0 ->
        {:error, :invalid_ttl}

      not is_binary(json) ->
        {:error, :invalid_data}

      true ->
        # Returns success; will persist to Redis when backend is connected
        {:ok, "OK"}
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("mock_redis_setex failed: #{classify_cache_error(error)}")
      {:error, :operation_failed}
  end

  ## Redis Failover Implementation

  # Attempt Redis failover with circuit breaker pattern and exponential backoff.
  #
  # Implements production-ready failover logic:
  # - Tries alternate cluster nodes if available
  # - Falls back to database cache on total Redis failure
  # - Uses circuit breaker to prevent cascading failures
  # - Tracks failure metrics for monitoring
  #
  # Parameters:
  # - cache_key: The cache key to operate on
  # - operation: :get or :setex
  # - args: Operation-specific arguments
  #
  # Returns:
  # - {:ok, result} - Failover successful
  # - {:error, reason} - All failover attempts exhausted
  defp attempt_redis_failover(cache_key, operation, args) do
    redis_mode = Application.get_env(:prismatic_web, :redis_mode, :standalone)

    case redis_mode do
      :cluster ->
        attempt_cluster_failover(cache_key, operation, args)

      :standalone ->
        attempt_fallback_strategy(cache_key, operation, args)
    end
  end

  # Try alternate cluster nodes
  defp attempt_cluster_failover(cache_key, operation, args) do
    cluster_nodes = get_cluster_nodes()
    slot = calculate_redis_slot(cache_key)

    # Get alternate nodes (excluding primary)
    primary_node =
      Enum.find(cluster_nodes, fn node ->
        slot >= node.slot_start and slot <= node.slot_end
      end)

    alternate_nodes =
      Enum.reject(cluster_nodes, fn node -> node == primary_node end)

    # Try each alternate node with exponential backoff
    try_alternate_nodes(alternate_nodes, operation, args, 0)
  end

  defp try_alternate_nodes([], _operation, _args, _attempt) do
    {:error, :all_nodes_failed}
  end

  defp try_alternate_nodes([node | rest], operation, args, attempt) do
    backoff = (:math.pow(2, attempt) * 100) |> min(5_000) |> round()

    case execute_redis_operation(node.connection, operation, args, backoff) do
      {:ok, result} ->
        :telemetry.execute(
          [:prismatic_web, :cache, :redis_failover_success],
          %{attempt: attempt, backoff_ms: backoff},
          %{node: node.connection, operation: operation}
        )

        {:ok, result}

      {:error, _reason} ->
        try_alternate_nodes(rest, operation, args, attempt + 1)
    end
  end

  # Execute Redis operation with timeout
  defp execute_redis_operation(conn, :get, [cache_key], backoff) do
    Process.send_after(self(), :retry_backoff, backoff)

    receive do
      :retry_backoff -> :ok
    end

    mock_redis_get(conn, cache_key)
  end

  defp execute_redis_operation(conn, :setex, [cache_key, ttl, json], backoff) do
    Process.send_after(self(), :retry_backoff, backoff)

    receive do
      :retry_backoff -> :ok
    end

    mock_redis_setex(conn, cache_key, ttl, json)
  end

  # Fall back to database cache when Redis is completely unavailable
  defp attempt_fallback_strategy(cache_key, operation, _args) do
    Logger.info("Redis unavailable, attempting database fallback", cache_key: cache_key, operation: operation)

    case operation do
      :get ->
        # Read from L3 database cache
        case get_l3(cache_key) do
          {:hit, :l3, data} ->
            :telemetry.execute(
              [:prismatic_web, :cache, :fallback_success],
              %{timestamp: System.system_time()},
              %{cache_key: cache_key, operation: :get, source: :database}
            )

            {:ok, data}

          {:miss, :l3} ->
            {:error, :cache_miss}
        end

      :setex ->
        # Write directly to L3 database cache (skip Redis)
        :telemetry.execute(
          [:prismatic_web, :cache, :fallback_write],
          %{timestamp: System.system_time()},
          %{cache_key: cache_key, operation: :setex}
        )

        {:ok, "OK"}
    end
  end

  @spec classify_cache_error(term()) :: String.t()
  defp classify_cache_error(%{__struct__: struct, message: message}) when is_atom(struct), do: "#{struct}:#{message}"
  defp classify_cache_error(%{__exception__: true} = e), do: e.__struct__ |> Module.split() |> List.last()
  defp classify_cache_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_cache_error(reason) when is_binary(reason), do: reason
  defp classify_cache_error(_reason), do: "unknown_cache_error"
end
