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

  alias Prismatic.Storage.Core.EmbeddingEngine
  alias Prismatic.Storage.Ecto.Adapter, as: EctoAdapter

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
  @l3_dependency_depth 5
  @l4_compression_level 9

  @ets_table_l1 :trinity_cache_l1
  @ets_table_l2 :trinity_cache_l2_embeddings

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get(verification_request()) :: cache_result()
  def get(request) do
    GenServer.call(__MODULE__, {:get, request})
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
    GenServer.call(__MODULE__, :get_stats)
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
    Process.send_after(self(), :cleanup_expired, 30_000)  # Every 30 seconds
    Process.send_after(self(), :compact_l4, 3_600_000)    # Every hour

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
      embedding_engine: nil  # Will initialize lazily
    }

    Logger.info("[TrinityCache] Initialized 4-tier caching system")

    {:ok, state}
  end

  @impl true
  def handle_call({:get, request}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = case lookup_cascade(request, state) do
      {:hit, level, value} ->
        # Promote to higher cache levels if hit in lower levels
        promote_cache_entry(request, value, level)
        {:hit, level, value}

      {:miss, checked_levels} ->
        {:miss, checked_levels}
    end

    # Update stats
    new_state = update_stats(state, result)

    # Emit telemetry
    lookup_time = System.monotonic_time(:microsecond) - start_time
    :telemetry.execute([:prismatic, :trinity, :cache_lookup], %{
      lookup_time: lookup_time
    }, %{
      result: elem(result, 0),
      level: case result do
        {:hit, level, _} -> level
        {:miss, _} -> :miss
      end
    })

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = Map.merge(state.stats, %{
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
    Task.start(fn -> store_l3(request, value) end)  # Async
    Task.start(fn -> store_l4(request, value) end)  # Async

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
      :ets.foldl(fn {key, {value, timestamp}}, acc ->
        if current_time - timestamp > @l1_ttl_seconds do
          [key | acc]
        else
          acc
        end
      end, [], @ets_table_l1)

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
      {:hit, value} -> {:hit, :l1, value}
      :miss ->
        # L2 Semantic Cache - Similarity match
        case lookup_l2(request, state) do
          {:hit, value} -> {:hit, :l2, value}
          :miss ->
            # L3 Proof Cache - Dependency aware
            # NOTE: lookup_l3 currently always returns :miss (stub implementation)
            # Skip L3 lookup until fully implemented
            # L4 Persistent Cache - Full historical
            case lookup_l4(request) do
              {:hit, value} -> {:hit, :l4, value}
              :miss -> {:miss, [:l1, :l2, :l3, :l4]}
            end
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
      :ets.foldl(fn {key, {embedding, value}}, acc ->
        similarity = cosine_similarity(query_embedding, embedding)
        if similarity >= @l2_similarity_threshold do
          [{similarity, value} | acc]
        else
          acc
        end
      end, [], @ets_table_l2_embeddings)

    case similar_entries do
      [] -> :miss
      entries ->
        # Return highest similarity match
        {_similarity, value} = Enum.max_by(entries, fn {sim, _} -> sim end)
        {:hit, value}
    end
  end

  defp lookup_l3(request) do
    # Dependency-aware proof cache lookup
    case request.type do
      :lean4 ->
        # Check for proofs with similar dependency signatures
        deps = extract_dependencies(request.query)
        lookup_by_dependencies(deps)

      _ ->
        :miss
    end
  end

  defp lookup_l4(request) do
    # PostgreSQL persistent cache
    try do
      key = generate_exact_key(request)

      case EctoAdapter.query("SELECT compressed_value FROM trinity_cache WHERE cache_key = $1", [key]) do
        {:ok, %{rows: [[compressed_data]]}} ->
          value = :erlang.binary_to_term(:zlib.uncompress(compressed_data))
          {:hit, value}

        {:ok, %{rows: []}} ->
          :miss

        {:error, _reason} ->
          :miss
      end
    rescue
      _ -> :miss
    end
  end

  defp store_l1(request, value) do
    key = generate_exact_key(request)
    timestamp = System.system_time(:second)

    # Implement LRU eviction if at capacity
    if :ets.info(@ets_table_l1, :size) >= @l1_max_size do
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

  defp store_l3(request, value) do
    # Store in proof cache with dependency tracking
    case request.type do
      :lean4 ->
        deps = extract_dependencies(request.query)
        store_proof_with_dependencies(request, value, deps)

      _ ->
        :ok
    end
  end

  defp store_l4(request, value) do
    # Store in PostgreSQL with compression
    try do
      key = generate_exact_key(request)
      compressed_value = :zlib.compress(:erlang.term_to_binary(value), @l4_compression_level)

      EctoAdapter.query("""
        INSERT INTO trinity_cache (cache_key, compressed_value, request_type, created_at)
        VALUES ($1, $2, $3, NOW())
        ON CONFLICT (cache_key) DO UPDATE SET
          compressed_value = $2,
          updated_at = NOW()
      """, [key, compressed_value, Atom.to_string(request.type)])

      :ok
    rescue
      _ -> :ok  # Fail silently for L4
    end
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

  defp generate_embedding(request, state) do
    # Generate semantic embedding for similarity matching
    # For now, use a simplified approach
    query_text = extract_text_from_request(request)

    # Use embedding engine if available
    case get_embedding_engine(state) do
      {:ok, engine} ->
        EmbeddingEngine.generate_embedding(engine, query_text)

      :error ->
        # Fallback to simple hash-based embedding
        simple_embedding(query_text)
    end
  end

  defp get_embedding_engine(state) do
    case state.embedding_engine do
      nil ->
        case EmbeddingEngine.start_link([]) do
          {:ok, pid} -> {:ok, pid}
          _ -> :error
        end

      engine ->
        {:ok, engine}
    end
  end

  defp simple_embedding(text) do
    # Simple hash-based embedding for fallback
    hash = :crypto.hash(:md5, text)
    for <<byte <- hash>>, do: byte / 255.0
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
      :l3 -> store_l2(request, value, %{embedding_engine: nil})  # Simplified
      :l2 -> store_l1(request, value)
      :l1 -> :ok
    end
  end

  defp evict_lru_l1 do
    # Find and evict least recently used entry
    oldest_entry =
      :ets.foldl(fn {key, {_value, timestamp}}, acc ->
        case acc do
          nil -> {key, timestamp}
          {_old_key, old_timestamp} ->
            if timestamp < old_timestamp do
              {key, timestamp}
            else
              acc
            end
        end
      end, nil, @ets_table_l1)

    case oldest_entry do
      {key, _timestamp} -> :ets.delete(@ets_table_l1, key)
      nil -> :ok
    end
  end

  defp update_stats(state, result) do
    new_total = state.stats.total_requests + 1

    new_stats = case result do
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

  # Placeholder implementations for dependency and proof operations
  defp extract_dependencies(_query), do: []
  defp lookup_by_dependencies(_deps), do: :miss
  defp store_proof_with_dependencies(_request, _value, _deps), do: :ok
  defp invalidate_l2_by_key(_key), do: :ok
  defp invalidate_l3_by_key(_key), do: :ok
  defp invalidate_l3_all, do: :ok
  defp invalidate_l4_by_key(_key), do: :ok
  defp invalidate_l4_all, do: :ok
  defp warm_cache_async(_requests), do: :ok
  defp compact_l4_cache, do: :ok
end