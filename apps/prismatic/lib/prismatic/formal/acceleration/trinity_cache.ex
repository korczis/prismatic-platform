defmodule Prismatic.Formal.Acceleration.TrinityCache do
  @moduledoc """
  Multi-tier Intelligent Caching System for Trinity Bridge.

  4-Level Caching Architecture:
  - L1 Hot Cache: ETS, 60s TTL, 10K capacity (exact matches)
  - L2 Semantic Cache: Embedding similarity, 0.85 threshold
  - L3 Proof Cache: Dependency-aware proof storage
  - L4 Persistent Cache: PostgreSQL with compression

  Target: 95% cache hit rate, 99% faster retrieval.
  """

  use GenServer
  require Logger

  alias PrismaticCore.Utils.EtsInfo

  # NOTE: These aliases commented out until modules are available
  # alias Prismatic.Storage.Core.EmbeddingEngine
  # alias Prismatic.Storage.Ecto.Adapter, as: EctoAdapter

  @type cache_key :: String.t()
  @type cache_value :: term()
  @type cache_level :: :l1 | :l2 | :l3 | :l4
  @type cache_result :: {:hit, cache_level(), cache_value()} | {:miss, [cache_level()]}

  @type verification_request :: %{
          type: :kuzu | :prolog | :lean4 | :trinity,
          query: term(),
          context: map(),
          hash: String.t()
        }

  # Cache configuration
  @l1_ttl_seconds 60
  @l1_max_size 10_000
  @l2_similarity_threshold 0.85

  @ets_table_l1 :trinity_cache_l1
  @ets_table_l2_embeddings :trinity_cache_l2_embeddings
  # @l4_enabled false  # Unused - L4 cache functions not yet implemented

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get(verification_request()) :: cache_result()
  def get(request) do
    GenServer.call(__MODULE__, {:get, request}, 5_000)
  end

  @spec put(verification_request(), cache_value()) :: :ok
  def put(request, value) do
    GenServer.cast(__MODULE__, {:put, request, value})
  end

  @spec invalidate(cache_key() | :all) :: :ok
  def invalidate(key_or_all) do
    GenServer.cast(__MODULE__, {:invalidate, key_or_all})
  end

  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @spec warm_cache(list()) :: :ok
  def warm_cache(common_requests) do
    GenServer.cast(__MODULE__, {:warm_cache, common_requests})
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Initialize L1 cache table
    :ets.new(@ets_table_l1, [:named_table, :set, :public, {:read_concurrency, true}])

    # Initialize L2 embedding cache
    :ets.new(@ets_table_l2_embeddings, [:named_table, :set, :public, {:read_concurrency, true}])

    # Schedule periodic cleanup
    # Every 30 seconds
    Process.send_after(self(), :cleanup_expired, 30_000)
    # Every hour
    Process.send_after(self(), :compact_l4, 3_600_000)

    state = %{
      stats: %{
        l1_hits: 0,
        l2_hits: 0,
        l3_hits: 0,
        l4_hits: 0,
        total_requests: 0,
        cache_efficiency: 0.0
      },
      l1_size: 0,
      # Will initialize lazily
      embedding_engine: nil
    }

    Logger.info("[TrinityCache] Initialized 4-tier caching system")

    {:ok, state}
  end

  @impl true
  def handle_call({:get, request}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result =
      case lookup_cascade(request, state) do
        {:hit, level, value} ->
          # Promote to higher cache levels if hit in lower levels
          promote_cache_entry(request, value, level)
          {:hit, level, value}

        {:miss, checked_levels} ->
          {:miss, checked_levels}
      end

    # Update stats
    new_state = update_stats(state, result)

    # Emit telemetry (if available)
    lookup_time = System.monotonic_time(:microsecond) - start_time
    emit_telemetry(result, lookup_time)

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        l1_size: state.l1_size,
        l1_capacity: @l1_max_size,
        l2_size: :ets.info(@ets_table_l2_embeddings, :size),
        cache_hit_rate: calculate_hit_rate(state.stats)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:put, request, value}, state) do
    # Store in all appropriate cache levels
    :ok = store_l1(request, value)
    :ok = store_l2(request, value, state)
    # Async
    Task.start(fn -> store_l3(request, value) end)
    # Async
    Task.start(fn -> store_l4(request, value) end)

    new_state = Map.update!(state, :l1_size, &min(&1 + 1, @l1_max_size))

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:invalidate, key_or_all}, state) do
    case key_or_all do
      :all ->
        :ets.delete_all_objects(@ets_table_l1)
        :ets.delete_all_objects(@ets_table_l2_embeddings)
        invalidate_l3_all()
        invalidate_l4_all()

      key when is_binary(key) ->
        :ets.delete(@ets_table_l1, key)
        invalidate_l2_by_key(key)
        invalidate_l3_by_key(key)
        invalidate_l4_by_key(key)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:warm_cache, requests}, state) do
    # Warm cache with common requests in background
    Task.start(fn -> warm_cache_async(requests) end)
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    # Clean expired L1 entries
    current_time = System.system_time(:second)

    expired_keys =
      :ets.foldl(
        fn {key, {_value, timestamp}}, acc ->
          if current_time - timestamp > @l1_ttl_seconds do
            [key | acc]
          else
            acc
          end
        end,
        [],
        @ets_table_l1
      )

    Enum.each(expired_keys, &:ets.delete(@ets_table_l1, &1))

    new_l1_size = :ets.info(@ets_table_l1, :size)
    new_state = Map.put(state, :l1_size, new_l1_size)

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired, 30_000)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:compact_l4, state) do
    # Compact L4 persistent cache
    Task.start(fn -> compact_l4_cache() end)

    # Schedule next compaction
    Process.send_after(self(), :compact_l4, 3_600_000)

    {:noreply, state}
  end

  ## Private Functions

  defp lookup_cascade(request, state) do
    # L1 Hot Cache - Exact match
    case lookup_l1(request) do
      {:hit, value} ->
        {:hit, :l1, value}

      :miss ->
        # L2 Semantic Cache - Similarity match
        case lookup_l2(request, state) do
          {:hit, value} ->
            {:hit, :l2, value}

          :miss ->
            # L3 Proof Cache - Dependency aware (stub - always :miss)
            # L4 Persistent Cache - Full historical (stub - always :miss)
            # Both disabled until dependencies available
            {:miss, [:l1, :l2, :l3, :l4]}
        end
    end
  end

  defp lookup_l1(request) do
    key = generate_exact_key(request)

    case :ets.lookup(@ets_table_l1, key) do
      [{^key, {value, _timestamp}}] -> {:hit, value}
      [] -> :miss
    end
  end

  defp lookup_l2(request, state) do
    # Generate embedding for semantic similarity
    query_embedding = generate_embedding(request, state)

    # Find similar embeddings above threshold
    similar_entries =
      :ets.foldl(
        fn {_key, {embedding, value}}, acc ->
          similarity = cosine_similarity(query_embedding, embedding)

          if similarity >= @l2_similarity_threshold do
            [{similarity, value} | acc]
          else
            acc
          end
        end,
        [],
        @ets_table_l2_embeddings
      )

    case similar_entries do
      [] ->
        :miss

      entries ->
        # Return highest similarity match
        {_similarity, value} = Enum.max_by(entries, fn {sim, _} -> sim end)
        {:hit, value}
    end
  end

  # NOTE: L3 and L4 cache stubs removed - both always return :miss in lookup_cascade
  # L3: dependency-aware proof cache - awaiting Lean4 integration
  # L4: persistent cache - awaiting Prismatic.Storage.Ecto.Adapter availability

  defp store_l1(request, value) do
    key = generate_exact_key(request)
    timestamp = System.system_time(:second)

    # Implement LRU eviction if at capacity. A missing L1 table raises a typed error;
    # :undefined compared greater than the limit and went down the eviction path.
    if EtsInfo.size!(@ets_table_l1) >= @l1_max_size do
      evict_lru_l1()
    end

    :ets.insert(@ets_table_l1, {key, {value, timestamp}})
    :ok
  end

  defp store_l2(request, value, state) do
    key = generate_exact_key(request)
    embedding = generate_embedding(request, state)

    :ets.insert(@ets_table_l2_embeddings, {key, {embedding, value}})
    :ok
  end

  defp store_l3(_request, _value) do
    # Store in proof cache with dependency tracking
    # NOTE: Disabled until Lean4 integration ready
    # Dependency extraction and proof storage: awaiting Lean4 integration
    :ok
  end

  defp store_l4(_request, _value) do
    # Store in PostgreSQL with compression
    # NOTE: Disabled until Prismatic.Storage.Ecto.Adapter is available
    # Persistent storage: awaiting Prismatic.Storage.Ecto.Adapter availability
    :ok

    # Original implementation (commented out until adapter available):
    # try do
    #   key = generate_exact_key(request)
    #   compressed_value = :zlib.compress(:erlang.term_to_binary(value))
    #
    #   EctoAdapter.query("""
    #     INSERT INTO trinity_cache (cache_key, compressed_value, request_type, created_at)
    #     VALUES ($1, $2, $3, NOW())
    #     ON CONFLICT (cache_key) DO UPDATE SET
    #       compressed_value = $2,
    #       updated_at = NOW()
    #   """, [key, compressed_value, Atom.to_string(request.type)])
    #
    #   :ok
    # rescue
    #   _ -> :ok  # Fail silently for L4
    # end
  end

  defp generate_exact_key(request) do
    # Generate deterministic hash for exact matching
    content = %{
      type: request.type,
      query: request.query,
      context: request.context
    }

    :crypto.hash(:sha256, :erlang.term_to_binary(content))
    |> Base.encode64()
  end

  defp generate_embedding(request, _state) do
    # Generate semantic embedding for similarity matching
    # NOTE: Using simple hash-based embedding until EmbeddingEngine available
    query_text = extract_text_from_request(request)
    simple_embedding(query_text)
  end

  defp simple_embedding(text) do
    # Simple hash-based embedding for fallback
    hash = :crypto.hash(:md5, text)
    for <<byte::integer <- hash>>, do: byte / 255.0
  end

  defp extract_text_from_request(request) do
    # Extract searchable text from verification request
    inspect(request.query) <> " " <> inspect(request.context)
  end

  defp cosine_similarity(vec1, vec2) do
    # Calculate cosine similarity between vectors
    dot_product = Enum.zip(vec1, vec2) |> Enum.reduce(0, fn {a, b}, acc -> acc + a * b end)
    norm1 = :math.sqrt(Enum.reduce(vec1, 0, fn x, acc -> acc + x * x end))
    norm2 = :math.sqrt(Enum.reduce(vec2, 0, fn x, acc -> acc + x * x end))

    if norm1 == 0 or norm2 == 0 do
      0.0
    else
      dot_product / (norm1 * norm2)
    end
  end

  defp promote_cache_entry(request, value, level) do
    # Promote entry to higher cache levels
    case level do
      :l4 -> store_l3(request, value)
      :l3 -> Task.start(fn -> store_l2(request, value, %{embedding_engine: nil}) end)
      :l2 -> store_l1(request, value)
      :l1 -> :ok
    end
  end

  defp evict_lru_l1 do
    # Find and evict least recently used entry
    oldest_entry =
      :ets.foldl(
        fn {key, {_value, timestamp}}, acc ->
          case acc do
            nil ->
              {key, timestamp}

            {_old_key, old_timestamp} ->
              if timestamp < old_timestamp do
                {key, timestamp}
              else
                acc
              end
          end
        end,
        nil,
        @ets_table_l1
      )

    case oldest_entry do
      {key, _timestamp} -> :ets.delete(@ets_table_l1, key)
      nil -> :ok
    end
  end

  defp update_stats(state, result) do
    new_total = state.stats.total_requests + 1

    new_stats =
      case result do
        {:hit, :l1, _} -> Map.update!(state.stats, :l1_hits, &(&1 + 1))
        {:hit, :l2, _} -> Map.update!(state.stats, :l2_hits, &(&1 + 1))
        {:hit, :l3, _} -> Map.update!(state.stats, :l3_hits, &(&1 + 1))
        {:hit, :l4, _} -> Map.update!(state.stats, :l4_hits, &(&1 + 1))
        {:miss, _} -> state.stats
      end
      |> Map.put(:total_requests, new_total)

    Map.put(state, :stats, new_stats)
  end

  defp calculate_hit_rate(stats) do
    if stats.total_requests > 0 do
      total_hits = stats.l1_hits + stats.l2_hits + stats.l3_hits + stats.l4_hits
      total_hits / stats.total_requests * 100.0
    else
      0.0
    end
  end

  # Placeholder implementations for cache operations (stubs until dependencies available)
  defp invalidate_l2_by_key(_key), do: :ok
  defp invalidate_l3_by_key(_key), do: :ok
  defp invalidate_l3_all, do: :ok
  defp invalidate_l4_by_key(_key), do: :ok
  defp invalidate_l4_all, do: :ok
  defp warm_cache_async(_requests), do: :ok
  defp compact_l4_cache, do: :ok

  # NOTE: L4 database functions removed - stubs not currently used
  # Implement when database integration ready: __check_l4_availability/0, __increment_l4_hit_count/1

  # Telemetry helper (suppresses undefined module warning)
  if Code.ensure_loaded?(:telemetry) do
    defp emit_telemetry(result, lookup_time) do
      :telemetry.execute(
        [:prismatic, :trinity, :cache_lookup],
        %{
          lookup_time: lookup_time
        },
        %{
          result: elem(result, 0),
          level:
            case result do
              {:hit, level, _} -> level
              {:miss, _} -> :miss
            end
        }
      )
    end
  else
    defp emit_telemetry(_result, _lookup_time), do: :ok
  end
end
