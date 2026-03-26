defmodule Prismatic.Formal.Acceleration.TrinityCache.L4Persistence do
  @moduledoc """
  L4 Persistent Cache Operations for TrinityCache.

  Provides PostgreSQL-backed persistent storage for Trinity Bridge verification
  results. Uses zlib compression for efficient storage of cached proofs.

  ## Features

  - Cross-restart persistence of expensive verification results
  - Automatic expiration after configurable days
  - Hit count tracking for cache optimization
  - Fail-safe async operations (never blocks cache pipeline)

  ## Configuration

  Set `:trinity_cache_l4_enabled` in `:prismatic` config to enable/disable.

  ## Database Schema

  ```sql
  CREATE TABLE trinity_cache (
    cache_key VARCHAR(255) PRIMARY KEY,
    compressed_value BYTEA NOT NULL,
    request_type VARCHAR(50) NOT NULL,
    hit_count INTEGER DEFAULT 0,
    inserted_at TIMESTAMP NOT NULL,
    updated_at TIMESTAMP NOT NULL
  )
  ```
  """

  require Logger

  @table_name "trinity_cache"
  @max_value_size 1_048_576
  @max_age_days 30
  @enabled Application.compile_env(:prismatic, :trinity_cache_l4_enabled, true)

  @doc """
  Checks if L4 persistence is available (PostgreSQL connected and enabled).
  """
  @spec available?() :: boolean()
  def available? do
    if @enabled and Code.ensure_loaded?(Prismatic.Repo) do
      try do
        case Prismatic.Repo.query("SELECT 1", [], timeout: 5_000) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      rescue
        _ -> false
      end
    else
      false
    end
  end

  @doc """
  Looks up a cached value by key from PostgreSQL.

  Returns `{:hit, value}` if found and not expired, `:miss` otherwise.
  """
  @spec lookup(binary()) :: {:hit, term()} | :miss
  def lookup(cache_key) do
    if not available?() do
      :miss
    else
      try do
        query = """
        SELECT compressed_value, hit_count FROM #{@table_name}
        WHERE cache_key = $1 AND inserted_at > NOW() - INTERVAL '#{@max_age_days} days'
        LIMIT 1
        """

        case Prismatic.Repo.query(query, [cache_key], timeout: 5_000) do
          {:ok, %{rows: [[compressed_value, _hit_count]]}} when not is_nil(compressed_value) ->
            value =
              compressed_value
              |> :zlib.uncompress()
              |> :erlang.binary_to_term([:safe])

            Task.start(fn -> increment_hit_count(cache_key) end)
            {:hit, value}

          {:ok, %{rows: []}} ->
            :miss

          {:ok, _} ->
            :miss

          {:error, reason} ->
            Logger.debug("[TrinityCache.L4] Lookup error: #{inspect(reason)}")
            :miss
        end
      rescue
        error ->
          Logger.debug("[TrinityCache.L4] Lookup exception: #{inspect(error)}")
          :miss
      end
    end
  end

  @doc """
  Stores a value in the L4 cache with compression.

  Returns `:ok` always (fail-safe). Large values are silently skipped.
  """
  @spec store(binary(), term(), atom()) :: :ok
  def store(cache_key, value, request_type) do
    # @enabled defaults to true at compile time
    if @enabled do
      try do
        serialized = :erlang.term_to_binary(value)

        if byte_size(serialized) > @max_value_size do
          Logger.debug("[TrinityCache.L4] Value too large: #{byte_size(serialized)} bytes")
          :ok
        else
          compressed = :zlib.compress(serialized)
          type_str = Atom.to_string(request_type)

          query = """
          INSERT INTO #{@table_name} (cache_key, compressed_value, request_type, hit_count, inserted_at, updated_at)
          VALUES ($1, $2, $3, 0, NOW(), NOW())
          ON CONFLICT (cache_key) DO UPDATE SET
            compressed_value = EXCLUDED.compressed_value,
            request_type = EXCLUDED.request_type,
            updated_at = NOW()
          """

          case Prismatic.Repo.query(query, [cache_key, compressed, type_str], timeout: 10_000) do
            {:ok, _} ->
              Logger.debug("[TrinityCache.L4] Stored: #{byte_size(compressed)} bytes compressed")
              :ok

            {:error, reason} ->
              Logger.warning("[TrinityCache.L4] Store failed: #{inspect(reason)}")
              :ok
          end
        end
      rescue
        error ->
          Logger.debug("[TrinityCache.L4] Store exception: #{inspect(error)}")
          :ok
      end
    else
      :ok
    end
  end

  @doc """
  Invalidates a specific cache entry by key.
  """
  @spec invalidate(binary()) :: :ok
  def invalidate(cache_key) do
    if @enabled and Code.ensure_loaded?(Prismatic.Repo) do
      try do
        Prismatic.Repo.query(
          "DELETE FROM #{@table_name} WHERE cache_key = $1",
          [cache_key],
          timeout: 5_000
        )

        :ok
      rescue
        _ -> :ok
      end
    else
      :ok
    end
  end

  @doc """
  Truncates the entire L4 cache.
  """
  @spec invalidate_all() :: :ok
  def invalidate_all do
    if @enabled and Code.ensure_loaded?(Prismatic.Repo) do
      try do
        Prismatic.Repo.query("TRUNCATE TABLE #{@table_name}", [], timeout: 30_000)
        Logger.info("[TrinityCache.L4] Cache truncated")
        :ok
      rescue
        _ -> :ok
      end
    else
      :ok
    end
  end

  @doc """
  Compacts the L4 cache by removing expired entries.

  Returns the number of entries removed.
  """
  @spec compact() :: {:ok, non_neg_integer()} | {:error, term()}
  def compact do
    if @enabled and Code.ensure_loaded?(Prismatic.Repo) do
      try do
        query = """
        DELETE FROM #{@table_name}
        WHERE inserted_at < NOW() - INTERVAL '#{@max_age_days} days'
        """

        case Prismatic.Repo.query(query, [], timeout: 60_000) do
          {:ok, %{num_rows: count}} when count > 0 ->
            Logger.info("[TrinityCache.L4] Compacted: #{count} expired entries removed")
            {:ok, count}

          {:ok, _} ->
            {:ok, 0}

          {:error, reason} ->
            Logger.warning("[TrinityCache.L4] Compaction failed: #{inspect(reason)}")
            {:error, reason}
        end
      rescue
        error ->
          Logger.debug("[TrinityCache.L4] Compaction exception: #{inspect(error)}")
          {:error, error}
      end
    else
      {:ok, 0}
    end
  end

  @doc """
  Returns L4 cache statistics.
  """
  @spec stats() :: {:ok, map()} | {:error, term()}
  def stats do
    if @enabled and Code.ensure_loaded?(Prismatic.Repo) do
      try do
        count_query = "SELECT COUNT(*), SUM(hit_count), MAX(inserted_at) FROM #{@table_name}"

        case Prismatic.Repo.query(count_query, [], timeout: 10_000) do
          {:ok, %{rows: [[count, total_hits, newest]]}} ->
            {:ok,
             %{
               entry_count: count || 0,
               total_hits: total_hits || 0,
               newest_entry: newest,
               enabled: true,
               table_name: @table_name,
               max_age_days: @max_age_days
             }}

          {:error, reason} ->
            {:error, reason}
        end
      rescue
        error -> {:error, error}
      end
    else
      {:ok, %{enabled: false}}
    end
  end

  # Private helpers

  defp increment_hit_count(cache_key) do
    try do
      Prismatic.Repo.query(
        "UPDATE #{@table_name} SET hit_count = hit_count + 1, updated_at = NOW() WHERE cache_key = $1",
        [cache_key],
        timeout: 5_000
      )

      :ok
    rescue
      _ -> :ok
    end
  end
end
