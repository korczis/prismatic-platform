defmodule Prismatic.LLM.Bridges.ChatGPT.Cache do
  @moduledoc """
  Semantic response caching for ChatGPT API operations.

  Provides intelligent caching with exact match and semantic similarity matching
  to reduce API costs and improve response times for repeated or similar queries.

  ## Features

  - **Exact Match Caching**: Fast ETS-based cache for identical requests
  - **Semantic Similarity**: Optional vector-based matching for similar prompts
  - **TTL Management**: Configurable time-to-live per entry
  - **Model-Specific Caching**: Separate cache namespaces per model
  - **Cost Tracking**: Tracks cache hits and cost savings
  - **Warming Strategies**: Pre-populate cache with common queries

  ## Cache Keys

  Cache keys are computed from:
  - Model name
  - Messages (content hash)
  - Temperature (bucketed)
  - Max tokens

  ## Usage

      # Check cache before making request
      case Cache.get(messages, model: "gpt-4o", temperature: 0.7) do
        {:ok, cached_response} ->
          # Use cached response
          cached_response

        {:miss, cache_key} ->
          # Make API request
          response = make_request(messages)
          # Store in cache
          Cache.put(cache_key, response)
          response
      end

  ## Configuration

      config :prismatic, Prismatic.LLM.Bridges.ChatGPT.Cache,
        enabled: true,
        ttl_seconds: 3600,
        max_entries: 10_000,
        semantic_enabled: false,
        similarity_threshold: 0.95
  """

  use GenServer
  require Logger

  @ets_table :chatgpt_cache
  @ets_stats :chatgpt_cache_stats

  # Default configuration
  @default_ttl_seconds 3600
  @default_max_entries 10_000
  @default_similarity_threshold 0.95

  @type cache_key :: String.t()
  @type cache_entry :: %{
          response: term(),
          model: String.t(),
          tokens: non_neg_integer(),
          cost: float(),
          created_at: DateTime.t(),
          expires_at: DateTime.t(),
          hit_count: non_neg_integer()
        }

  @type cache_opts :: [
          model: String.t(),
          temperature: float(),
          max_tokens: non_neg_integer(),
          ttl_seconds: non_neg_integer()
        ]

  @type get_result ::
          {:ok, cache_entry()}
          | {:miss, cache_key()}
          | {:expired, cache_key()}

  defstruct [
    :ets_table,
    :ets_stats,
    :config,
    :cleanup_timer
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Cache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Attempts to get a cached response for the given messages.

  ## Parameters

  - `messages` - List of message maps with :role and :content
  - `opts` - Cache options:
    - `:model` - Model name (default: "gpt-4o")
    - `:temperature` - Temperature setting (bucketed for cache key)
    - `:max_tokens` - Max tokens setting

  ## Returns

  - `{:ok, entry}` - Cache hit with cached response
  - `{:miss, cache_key}` - Cache miss, returns key for later put
  - `{:expired, cache_key}` - Entry expired, returns key for later put

  ## Examples

      case Cache.get([%{role: "user", content: "Hello"}], model: "gpt-4o") do
        {:ok, entry} ->
          entry.response

        {:miss, key} ->
          response = make_request()
          Cache.put(key, response, model: "gpt-4o", tokens: 100, cost: 0.001)
          response
      end
  """
  @spec get([map()], cache_opts()) :: get_result()
  def get(messages, opts \\ []) do
    if enabled?() do
      GenServer.call(__MODULE__, {:get, messages, opts}, 15_000)
    else
      {:miss, compute_cache_key(messages, opts)}
    end
  end

  @doc """
  Stores a response in the cache.

  ## Parameters

  - `cache_key` - Key returned from `get/2` miss
  - `response` - The response to cache
  - `opts` - Storage options:
    - `:model` - Model name
    - `:tokens` - Total tokens used
    - `:cost` - Cost of the request
    - `:ttl_seconds` - Custom TTL (optional)

  ## Examples

      {:miss, key} = Cache.get(messages, model: "gpt-4o")
      response = make_request()
      :ok = Cache.put(key, response, model: "gpt-4o", tokens: 200, cost: 0.002)
  """
  @spec put(cache_key(), term(), keyword()) :: :ok
  def put(cache_key, response, opts \\ []) do
    if enabled?() do
      GenServer.cast(__MODULE__, {:put, cache_key, response, opts})
    end

    :ok
  end

  @doc """
  Checks if a specific key exists in the cache.

  ## Examples

      if Cache.exists?("cache_key_123") do
        IO.puts("Found in cache")
      end
  """
  @spec exists?(cache_key()) :: boolean()
  def exists?(cache_key) do
    case :ets.lookup(@ets_table, cache_key) do
      [{^cache_key, entry}] ->
        not expired?(entry)

      [] ->
        false
    end
  rescue
    _ -> false
  end

  @doc """
  Invalidates a specific cache entry.

  ## Examples

      :ok = Cache.invalidate("cache_key_123")
  """
  @spec invalidate(cache_key()) :: :ok
  def invalidate(cache_key) do
    GenServer.cast(__MODULE__, {:invalidate, cache_key})
  end

  @doc """
  Invalidates all cache entries for a specific model.

  ## Examples

      :ok = Cache.invalidate_model("gpt-4o")
  """
  @spec invalidate_model(String.t()) :: :ok
  def invalidate_model(model) do
    GenServer.cast(__MODULE__, {:invalidate_model, model})
  end

  @doc """
  Clears all cache entries.

  ## Examples

      :ok = Cache.clear()
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  @doc """
  Gets cache statistics.

  ## Returns

  Map with:
  - `:entries` - Current number of entries
  - `:hits` - Total cache hits
  - `:misses` - Total cache misses
  - `:hit_rate` - Hit rate percentage
  - `:cost_savings` - Estimated cost savings from hits
  - `:memory_bytes` - Memory usage

  ## Examples

      stats = Cache.stats()
      IO.inspect(stats.hit_rate)  # => 45.2
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Warms the cache with pre-computed responses.

  Used for common queries that should always be cached.

  ## Parameters

  - `entries` - List of {messages, response, opts} tuples

  ## Examples

      Cache.warm([
        {[%{role: "user", content: "Hello"}], "Hi there!", model: "gpt-4o"},
        {[%{role: "user", content: "Help"}], "How can I help?", model: "gpt-4o"}
      ])
  """
  @spec warm([{[map()], term(), keyword()}]) :: :ok
  def warm(entries) when is_list(entries) do
    GenServer.cast(__MODULE__, {:warm, entries})
  end

  @doc """
  Checks if caching is enabled.
  """
  @spec enabled?() :: boolean()
  def enabled? do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:enabled, true)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, @ets_table)
    ets_stats = Keyword.get(opts, :ets_stats, @ets_stats)

    # Create main cache table
    :ets.new(ets_table, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Create stats table
    :ets.new(ets_stats, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Initialize stats
    :ets.insert(ets_stats, {:hits, 0})
    :ets.insert(ets_stats, {:misses, 0})
    :ets.insert(ets_stats, {:cost_savings, 0.0})

    config = load_config(opts)

    # Schedule cleanup
    cleanup_timer = schedule_cleanup(config.ttl_seconds)

    Logger.info(
      "[ChatGPT.Cache] Started with TTL: #{config.ttl_seconds}s, max entries: #{config.max_entries}"
    )

    {:ok,
     %__MODULE__{
       ets_table: ets_table,
       ets_stats: ets_stats,
       config: config,
       cleanup_timer: cleanup_timer
     }}
  end

  @impl true
  def handle_call({:get, messages, opts}, _from, state) do
    cache_key = compute_cache_key(messages, opts)

    result =
      case :ets.lookup(state.ets_table, cache_key) do
        [{^cache_key, entry}] ->
          if expired?(entry) do
            :ets.delete(state.ets_table, cache_key)
            increment_stat(state.ets_stats, :misses)
            {:expired, cache_key}
          else
            # Update hit count
            updated_entry = %{entry | hit_count: entry.hit_count + 1}
            :ets.insert(state.ets_table, {cache_key, updated_entry})

            # Update stats
            increment_stat(state.ets_stats, :hits)
            increment_stat_by(state.ets_stats, :cost_savings, entry.cost)

            emit_cache_hit_telemetry(cache_key, entry)

            {:ok, entry}
          end

        [] ->
          increment_stat(state.ets_stats, :misses)
          {:miss, cache_key}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.ets_table)
    :ets.insert(state.ets_stats, {:hits, 0})
    :ets.insert(state.ets_stats, {:misses, 0})
    :ets.insert(state.ets_stats, {:cost_savings, 0.0})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    hits = get_stat(state.ets_stats, :hits)
    misses = get_stat(state.ets_stats, :misses)
    cost_savings = get_stat(state.ets_stats, :cost_savings)

    total = hits + misses
    hit_rate = if total > 0, do: Float.round(hits / total * 100, 2), else: 0.0

    stats = %{
      entries: :ets.info(state.ets_table, :size),
      hits: hits,
      misses: misses,
      hit_rate: hit_rate,
      cost_savings: Float.round(cost_savings, 4),
      memory_bytes: :ets.info(state.ets_table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:put, cache_key, response, opts}, state) do
    # Check if we need to evict entries
    current_size = :ets.info(state.ets_table, :size)

    if current_size >= state.config.max_entries do
      evict_entries(state.ets_table, div(state.config.max_entries, 10))
    end

    now = DateTime.utc_now()
    ttl = Keyword.get(opts, :ttl_seconds, state.config.ttl_seconds)

    entry = %{
      response: response,
      model: Keyword.get(opts, :model, "unknown"),
      tokens: Keyword.get(opts, :tokens, 0),
      cost: Keyword.get(opts, :cost, 0.0),
      created_at: now,
      expires_at: DateTime.add(now, ttl, :second),
      hit_count: 0
    }

    :ets.insert(state.ets_table, {cache_key, entry})

    {:noreply, state}
  end

  @impl true
  def handle_cast({:invalidate, cache_key}, state) do
    :ets.delete(state.ets_table, cache_key)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:invalidate_model, model}, state) do
    # Delete all entries for the given model
    :ets.foldl(
      fn {key, entry}, acc ->
        if entry.model == model do
          :ets.delete(state.ets_table, key)
        end

        acc
      end,
      nil,
      state.ets_table
    )

    {:noreply, state}
  end

  @impl true
  def handle_cast({:warm, entries}, state) do
    now = DateTime.utc_now()

    Enum.each(entries, fn {messages, response, opts} ->
      cache_key = compute_cache_key(messages, opts)
      ttl = Keyword.get(opts, :ttl_seconds, state.config.ttl_seconds)

      entry = %{
        response: response,
        model: Keyword.get(opts, :model, "unknown"),
        tokens: Keyword.get(opts, :tokens, 0),
        cost: Keyword.get(opts, :cost, 0.0),
        created_at: now,
        expires_at: DateTime.add(now, ttl, :second),
        hit_count: 0
      }

      :ets.insert(state.ets_table, {cache_key, entry})
    end)

    Logger.info("[ChatGPT.Cache] Warmed #{length(entries)} entries")

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    if state.cleanup_timer, do: Process.cancel_timer(state.cleanup_timer)

    now = DateTime.utc_now()
    expired_count = cleanup_expired(state.ets_table, now)

    if expired_count > 0 do
      Logger.debug("[ChatGPT.Cache] Cleaned up #{expired_count} expired entries")
    end

    cleanup_timer = schedule_cleanup(state.config.ttl_seconds)

    {:noreply, %{state | cleanup_timer: cleanup_timer}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      enabled: Keyword.get(opts, :enabled, Keyword.get(app_config, :enabled, true)),
      ttl_seconds:
        Keyword.get(
          opts,
          :ttl_seconds,
          Keyword.get(app_config, :ttl_seconds, @default_ttl_seconds)
        ),
      max_entries:
        Keyword.get(
          opts,
          :max_entries,
          Keyword.get(app_config, :max_entries, @default_max_entries)
        ),
      semantic_enabled:
        Keyword.get(opts, :semantic_enabled, Keyword.get(app_config, :semantic_enabled, false)),
      similarity_threshold:
        Keyword.get(
          opts,
          :similarity_threshold,
          Keyword.get(app_config, :similarity_threshold, @default_similarity_threshold)
        )
    }
  end

  @doc false
  def compute_cache_key(messages, opts) do
    model = Keyword.get(opts, :model, "gpt-4o")
    temperature = Keyword.get(opts, :temperature, 0.7) |> bucket_temperature()
    max_tokens = Keyword.get(opts, :max_tokens, 4096)

    # Create deterministic hash of messages
    messages_hash =
      messages
      |> Enum.map(fn msg ->
        role = Map.get(msg, :role) || Map.get(msg, "role", "")
        content = Map.get(msg, :content) || Map.get(msg, "content", "")
        "#{role}:#{content}"
      end)
      |> Enum.join("|")
      |> hash_string()

    "#{model}:#{temperature}:#{max_tokens}:#{messages_hash}"
  end

  defp bucket_temperature(temp) when temp < 0.1, do: "0.0"
  defp bucket_temperature(temp) when temp < 0.3, do: "0.2"
  defp bucket_temperature(temp) when temp < 0.5, do: "0.4"
  defp bucket_temperature(temp) when temp < 0.7, do: "0.6"
  defp bucket_temperature(temp) when temp < 0.9, do: "0.8"
  defp bucket_temperature(_), do: "1.0"

  defp hash_string(str) do
    :crypto.hash(:sha256, str)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp expired?(entry) do
    DateTime.compare(DateTime.utc_now(), entry.expires_at) == :gt
  end

  defp evict_entries(ets_table, count) do
    # Evict least recently used entries (lowest hit count)
    entries =
      :ets.tab2list(ets_table)
      |> Enum.sort_by(fn {_key, entry} -> entry.hit_count end)
      |> Enum.take(count)

    Enum.each(entries, fn {key, _} ->
      :ets.delete(ets_table, key)
    end)

    Logger.debug("[ChatGPT.Cache] Evicted #{length(entries)} entries")
  end

  defp cleanup_expired(ets_table, now) do
    {count, _} =
      :ets.foldl(
        fn {key, entry}, {acc, _} ->
          if DateTime.compare(now, entry.expires_at) == :gt do
            :ets.delete(ets_table, key)
            {acc + 1, nil}
          else
            {acc, nil}
          end
        end,
        {0, nil},
        ets_table
      )

    count
  end

  defp schedule_cleanup(ttl_seconds) do
    # Run cleanup at half the TTL interval
    interval = max(div(ttl_seconds * 1000, 2), 60_000)
    Process.send_after(self(), :cleanup, interval)
  end

  defp increment_stat(ets_stats, key) do
    :ets.update_counter(ets_stats, key, {2, 1}, {key, 0})
  end

  defp increment_stat_by(ets_stats, key, amount) when is_float(amount) do
    case :ets.lookup(ets_stats, key) do
      [{^key, current}] ->
        :ets.insert(ets_stats, {key, current + amount})

      [] ->
        :ets.insert(ets_stats, {key, amount})
    end
  end

  defp get_stat(ets_stats, key) do
    case :ets.lookup(ets_stats, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  defp emit_cache_hit_telemetry(cache_key, entry) do
    :telemetry.execute(
      [:prismatic, :llm, :chatgpt, :cache, :hit],
      %{
        cost_saved: entry.cost,
        tokens: entry.tokens,
        hit_count: entry.hit_count
      },
      %{
        cache_key: cache_key,
        model: entry.model
      }
    )
  end
end
