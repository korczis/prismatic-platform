defmodule PrismaticWeb.SEO.ContentCache do
  @moduledoc """
  High-performance content cache for SEO operations.

  Provides caching functionality for:
  - Page metadata and descriptions
  - OpenGraph tags and Twitter Cards
  - Sitemap data and canonical URLs
  - Schema.org structured data
  """

  use GenServer

  require Logger

  @cache_table :seo_content_cache
  # 1 hour in seconds
  @default_ttl 3600

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc "Get cached content by key"
  def get(key) do
    case :ets.lookup(@cache_table, key) do
      [{^key, content, expires_at}] ->
        if System.system_time(:second) < expires_at do
          {:ok, content}
        else
          :ets.delete(@cache_table, key)
          {:error, :expired}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc "Store content with TTL"
  def put(key, content, ttl \\ @default_ttl) do
    expires_at = System.system_time(:second) + ttl
    :ets.insert(@cache_table, {key, content, expires_at})
    :ok
  end

  @doc "Delete cached content"
  def delete(key) do
    :ets.delete(@cache_table, key)
    :ok
  end

  @doc "Clear all cached content"
  def clear do
    :ets.delete_all_objects(@cache_table)
    :ok
  end

  @doc "Get cache statistics"
  def stats do
    total_entries = :ets.info(@cache_table, :size)
    memory_usage = :ets.info(@cache_table, :memory) * :erlang.system_info(:wordsize)

    # Count expired entries
    now = System.system_time(:second)

    expired_entries =
      :ets.foldl(
        fn {_key, _content, expires_at}, acc ->
          if expires_at < now, do: acc + 1, else: acc
        end,
        0,
        @cache_table
      )

    %{
      total_entries: total_entries,
      expired_entries: expired_entries,
      active_entries: total_entries - expired_entries,
      memory_bytes: memory_usage,
      memory_mb: Float.round(memory_usage / (1024 * 1024), 2)
    }
  end

  # Server callbacks

  @impl true
  def init(_state) do
    Logger.info("[SEO.ContentCache] Starting content cache...")

    # Create ETS table for content caching
    :ets.new(@cache_table, [:named_table, :set, :public, {:read_concurrency, true}])

    # Schedule cleanup of expired entries every 10 minutes
    schedule_cleanup()

    Logger.info("[SEO.ContentCache] Content cache initialized successfully")
    {:ok, %{}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, stats(), state}
  end

  @impl true
  def handle_cast({:put, key, content, ttl}, state) do
    put(key, content, ttl)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:delete, key}, state) do
    delete(key)
    {:noreply, state}
  end

  @impl true
  def handle_cast(:clear, state) do
    clear()
    {:noreply, state}
  end

  # Private functions

  defp schedule_cleanup do
    # 10 minutes
    Process.send_after(self(), :cleanup, 10 * 60 * 1000)
  end

  defp cleanup_expired_entries do
    now = System.system_time(:second)

    expired_keys =
      :ets.foldl(
        fn {key, _content, expires_at}, acc ->
          if expires_at < now, do: [key | acc], else: acc
        end,
        [],
        @cache_table
      )

    Enum.each(expired_keys, &:ets.delete(@cache_table, &1))

    if length(expired_keys) > 0 do
      Logger.debug("[SEO.ContentCache] Cleaned up #{length(expired_keys)} expired entries")
    end
  end

  # Helper functions for common SEO content

  @doc "Cache page metadata"
  def cache_page_metadata(path, metadata) do
    key = {:page_metadata, path}
    put(key, metadata)
  end

  @doc "Get cached page metadata"
  def get_page_metadata(path) do
    key = {:page_metadata, path}
    get(key)
  end

  @doc "Cache OpenGraph data"
  def cache_opengraph(url, og_data) do
    key = {:opengraph, url}
    put(key, og_data)
  end

  @doc "Get cached OpenGraph data"
  def get_opengraph(url) do
    key = {:opengraph, url}
    get(key)
  end

  @doc "Cache sitemap data"
  def cache_sitemap_data(sitemap_data) do
    key = :sitemap
    # Cache sitemap for 24 hours
    put(key, sitemap_data, 24 * 3600)
  end

  @doc "Get cached sitemap data"
  def get_sitemap_data do
    key = :sitemap
    get(key)
  end

  @doc "Get or compute content with caching"
  def get_or_compute(key_prefix, content_hash, ttl, compute_fn) do
    cache_key = {key_prefix, :erlang.phash2(content_hash)}

    case get(cache_key) do
      {:ok, cached_content} ->
        cached_content

      {:error, _} ->
        computed_content = compute_fn.()
        put(cache_key, computed_content, ttl)
        computed_content
    end
  end
end
