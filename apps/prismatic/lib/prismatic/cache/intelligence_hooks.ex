defmodule Prismatic.Cache.IntelligenceHooks do
  @moduledoc """
  Telemetry-based Cache Intelligence Integration Hooks.

  **Issue**: #216 - Cache Intelligence Integration
  **Authority**: ARCHER SUPREME

  ## Purpose

  Provides non-invasive integration between existing cache implementations and
  the Cache Intelligence engine (Issue #213) through telemetry event handlers.
  This module automatically records cache access patterns without modifying
  existing cache behavior.

  ## Architecture

  ```
                    INTELLIGENCE HOOKS
    ================================================================

    +-----------------+     +-----------------+     +-----------------+
    |   QueryCache    |     | SemanticCache   |     | SessionCache    |
    +-----------------+     +-----------------+     +-----------------+
           |                       |                       |
           v                       v                       v
    [:prismatic, :database,  [:prismatic,           [:prismatic,
     :query_cache, ...]       :semantic_cache, ...]  :session, ...]
           |                       |                       |
           +-----------------------+-----------------------+
                                   |
                                   v
                    +---------------------------+
                    |   IntelligenceHooks       |
                    |   (Telemetry Handlers)    |
                    +---------------------------+
                                   |
                                   v
                    +---------------------------+
                    |   Cache.Intelligence      |
                    |   (Pattern Analysis)      |
                    +---------------------------+
  ```

  ## Supported Caches

  - `Prismatic.Database.QueryCache` - L1 ETS query cache
  - `Prismatic.LLM.SemanticCache` - Semantic similarity cache
  - `Prismatic.SessionContext.Cache` - Session storage
  - `Prismatic.WebFetch.RequestCache` - HTTP request cache
  - `Prismatic.Embeddings.Cache` - Embedding vector cache

  ## Configuration

      config :prismatic, Prismatic.Cache.IntelligenceHooks,
        enabled: true,
        attach_on_startup: true,
        caches: [
          query: true,
          semantic: true,
          session: true,
          webfetch: true,
          embeddings: true
        ]

  ## Usage

      # Attach all handlers (usually done at startup)
      IntelligenceHooks.attach_all()

      # Detach all handlers
      IntelligenceHooks.detach_all()

      # Check which handlers are attached
      {:ok, handlers} = IntelligenceHooks.list_handlers()

  ## Telemetry Events Handled

      # Query Cache
      [:prismatic, :database, :query_cache, :cache_hit]
      [:prismatic, :database, :query_cache, :cache_miss]

      # Semantic Cache
      [:prismatic, :semantic_cache, :l1_hit]
      [:prismatic, :semantic_cache, :l2_hit]
      [:prismatic, :semantic_cache, :miss]

      # Embeddings Cache
      [:prismatic, :embeddings, :cache, :cache_write]
      [:prismatic, :embeddings, :cache, :cache_clear]

      # Session Context (custom events for this integration)
      [:prismatic, :session_context, :cache, :hit]
      [:prismatic, :session_context, :cache, :miss]

      # WebFetch (custom events for this integration)
      [:prismatic, :webfetch, :cache, :hit]
      [:prismatic, :webfetch, :cache, :miss]
  """

  require Logger

  alias Prismatic.Cache.Intelligence

  @handler_prefix "prismatic.cache.intelligence"

  # Handler configurations for each cache type
  @handler_configs [
    # Query Cache events
    %{
      id: "#{@handler_prefix}.query_cache.hit",
      events: [[:prismatic, :database, :query_cache, :cache_hit]],
      cache_type: :query,
      hit: true
    },
    %{
      id: "#{@handler_prefix}.query_cache.miss",
      events: [[:prismatic, :database, :query_cache, :cache_miss]],
      cache_type: :query,
      hit: false
    },
    # Semantic Cache events
    %{
      id: "#{@handler_prefix}.semantic_cache.l1_hit",
      events: [[:prismatic, :semantic_cache, :l1_hit]],
      cache_type: :semantic,
      hit: true
    },
    %{
      id: "#{@handler_prefix}.semantic_cache.l2_hit",
      events: [[:prismatic, :semantic_cache, :l2_hit]],
      cache_type: :semantic,
      hit: true
    },
    %{
      id: "#{@handler_prefix}.semantic_cache.miss",
      events: [[:prismatic, :semantic_cache, :miss]],
      cache_type: :semantic,
      hit: false
    },
    # Embeddings Cache events
    %{
      id: "#{@handler_prefix}.embeddings_cache.write",
      events: [[:prismatic, :embeddings, :cache, :cache_write]],
      cache_type: :embeddings,
      hit: true
    },
    # Session Context Cache events (requires emitter integration)
    %{
      id: "#{@handler_prefix}.session_cache.hit",
      events: [[:prismatic, :session_context, :cache, :hit]],
      cache_type: :session,
      hit: true
    },
    %{
      id: "#{@handler_prefix}.session_cache.miss",
      events: [[:prismatic, :session_context, :cache, :miss]],
      cache_type: :session,
      hit: false
    },
    # WebFetch Cache events (requires emitter integration)
    %{
      id: "#{@handler_prefix}.webfetch_cache.hit",
      events: [[:prismatic, :webfetch, :cache, :hit]],
      cache_type: :webfetch,
      hit: true
    },
    %{
      id: "#{@handler_prefix}.webfetch_cache.miss",
      events: [[:prismatic, :webfetch, :cache, :miss]],
      cache_type: :webfetch,
      hit: false
    }
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Attaches all telemetry handlers for cache intelligence integration.

  This function is idempotent - calling it multiple times will not create
  duplicate handlers.

  ## Options

  - `:caches` - List of cache types to attach (default: all)
    - `:query` - Query Cache
    - `:semantic` - Semantic Cache
    - `:session` - Session Context Cache
    - `:webfetch` - WebFetch Cache
    - `:embeddings` - Embeddings Cache

  ## Returns

  - `{:ok, count}` - Number of handlers attached
  - `{:error, reason}` - Attachment failed

  ## Examples

      # Attach all handlers
      {:ok, 10} = IntelligenceHooks.attach_all()

      # Attach only specific caches
      {:ok, 4} = IntelligenceHooks.attach_all(caches: [:query, :semantic])
  """
  @spec attach_all(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def attach_all(opts \\ []) do
    if enabled?() do
      cache_filter = Keyword.get(opts, :caches, all_cache_types())
      configs = filter_configs_by_cache(cache_filter)

      attached_count =
        Enum.reduce(configs, 0, fn config, acc ->
          case attach_handler(config) do
            :ok -> acc + 1
            {:error, _reason} -> acc
          end
        end)

      Logger.info(
        "[Cache.IntelligenceHooks] Attached #{attached_count} telemetry handlers for caches: #{inspect(cache_filter)}"
      )

      {:ok, attached_count}
    else
      Logger.debug("[Cache.IntelligenceHooks] Hooks disabled by configuration")
      {:ok, 0}
    end
  end

  @doc """
  Detaches all telemetry handlers for cache intelligence.

  ## Returns

  - `{:ok, count}` - Number of handlers detached
  """
  @spec detach_all() :: {:ok, non_neg_integer()}
  def detach_all do
    detached_count =
      Enum.reduce(@handler_configs, 0, fn config, acc ->
        case detach_handler(config.id) do
          :ok -> acc + 1
          {:error, _reason} -> acc
        end
      end)

    Logger.info("[Cache.IntelligenceHooks] Detached #{detached_count} telemetry handlers")
    {:ok, detached_count}
  end

  @doc """
  Lists currently attached handlers.

  ## Returns

  - `{:ok, handlers}` - List of attached handler IDs
  """
  @spec list_handlers() :: {:ok, [String.t()]}
  def list_handlers do
    all_handlers = :telemetry.list_handlers([])

    our_handlers =
      all_handlers
      |> Enum.filter(fn handler ->
        String.starts_with?(to_string(handler.id), @handler_prefix)
      end)
      |> Enum.map(fn handler -> handler.id end)

    {:ok, our_handlers}
  end

  @doc """
  Checks if intelligence hooks are enabled.

  ## Returns

  - `true` if enabled
  - `false` if disabled
  """
  @spec enabled?() :: boolean()
  def enabled? do
    config = Application.get_env(:prismatic, __MODULE__, [])
    Keyword.get(config, :enabled, true)
  end

  @doc """
  Emits a cache access event for recording in Intelligence engine.

  This is a convenience function for caches that don't already emit telemetry.
  Can be called directly from cache modules to record access patterns.

  ## Parameters

  - `cache_type` - Type of cache (`:query`, `:semantic`, `:session`, `:webfetch`, `:embeddings`)
  - `key` - Cache key that was accessed
  - `hit` - Whether the access was a hit
  - `metadata` - Optional additional metadata

  ## Examples

      # Record a cache hit
      IntelligenceHooks.emit_access(:query, "user:123", true, %{latency_ms: 0.5})

      # Record a cache miss
      IntelligenceHooks.emit_access(:session, "session-abc", false, %{})
  """
  @spec emit_access(atom(), String.t(), boolean(), map()) :: :ok
  def emit_access(cache_type, key, hit, metadata \\ %{}) do
    if enabled?() do
      record_to_intelligence(cache_type, key, hit, metadata)
    else
      :ok
    end
  end

  @doc """
  Extracts a cache key from telemetry metadata.

  Different caches use different metadata structures. This function
  normalizes key extraction across cache types.

  ## Parameters

  - `cache_type` - Type of cache
  - `metadata` - Telemetry metadata map

  ## Returns

  - Cache key as string, or "unknown" if not found
  """
  @spec extract_key(atom(), map()) :: String.t()
  def extract_key(cache_type, metadata) do
    cond do
      Map.has_key?(metadata, :key) ->
        to_string(metadata.key)

      Map.has_key?(metadata, :cache_key) ->
        to_string(metadata.cache_key)

      Map.has_key?(metadata, :fingerprint) ->
        to_string(metadata.fingerprint)

      Map.has_key?(metadata, :session_id) ->
        to_string(metadata.session_id)

      Map.has_key?(metadata, :prompt) ->
        # For semantic cache, use hash of prompt
        :crypto.hash(:sha256, metadata.prompt)
        |> Base.encode16(case: :lower)
        |> binary_part(0, 16)

      true ->
        "#{cache_type}:#{:erlang.phash2(metadata)}"
    end
  end

  # ============================================================================
  # Telemetry Handler Callbacks
  # ============================================================================

  @doc false
  def handle_event(event, measurements, metadata, config) do
    cache_type = Map.get(config, :cache_type)
    hit = Map.get(config, :hit)

    # Extract cache key from metadata
    key = extract_key(cache_type, metadata)

    # Build enriched metadata
    enriched_metadata = build_metadata(measurements, metadata)

    # Record to Intelligence engine
    record_to_intelligence(cache_type, key, hit, enriched_metadata)
  rescue
    error ->
      Logger.warning(
        "[Cache.IntelligenceHooks] Error handling event #{inspect(event)}: #{inspect(error)}"
      )

      :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp attach_handler(config) do
    # Check if already attached
    {:ok, existing} = list_handlers()

    if config.id in existing do
      :ok
    else
      :telemetry.attach(
        config.id,
        hd(config.events),
        &__MODULE__.handle_event/4,
        %{cache_type: config.cache_type, hit: config.hit}
      )
    end
  rescue
    error ->
      Logger.warning(
        "[Cache.IntelligenceHooks] Failed to attach handler #{config.id}: #{inspect(error)}"
      )

      {:error, error}
  end

  defp detach_handler(handler_id) do
    :telemetry.detach(handler_id)
  rescue
    _error ->
      {:error, :not_found}
  end

  defp filter_configs_by_cache(cache_types) do
    Enum.filter(@handler_configs, fn config ->
      config.cache_type in cache_types
    end)
  end

  defp all_cache_types do
    [:query, :semantic, :session, :webfetch, :embeddings]
  end

  defp build_metadata(measurements, metadata) do
    base = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Extract latency if available
    base =
      cond do
        Map.has_key?(measurements, :latency_ms) ->
          Map.put(base, :latency_ms, measurements.latency_ms)

        Map.has_key?(measurements, :duration) ->
          latency_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
          Map.put(base, :latency_ms, latency_ms)

        true ->
          base
      end

    # Extract cost if available
    base =
      if Map.has_key?(metadata, :cost) do
        Map.put(base, :cost, metadata.cost)
      else
        base
      end

    # Extract similarity score for semantic cache
    base =
      if Map.has_key?(metadata, :similarity) do
        Map.put(base, :similarity, metadata.similarity)
      else
        base
      end

    base
  end

  defp record_to_intelligence(cache_type, key, hit, metadata) do
    # Safely check if Intelligence GenServer is running
    case Process.whereis(Intelligence) do
      nil ->
        # Intelligence not started yet, skip recording
        :ok

      _pid ->
        Intelligence.record_access(cache_type, key, hit, metadata)
    end
  end
end
