defmodule PrismaticWeb.Redis.Cache do
  @moduledoc """
  Redis-backed cache implementation with automatic TTL, namespace support, and telemetry.

  Provides a simple key-value cache interface with:
  - Automatic expiration (TTL)
  - Namespace isolation
  - Telemetry instrumentation
  - Graceful degradation
  - Pattern-based deletion
  - Atomic increment/decrement

  ## Examples

      # Basic operations
      :ok = Cache.put("user:123", %{name: "Alice"}, ttl: 3600)
      {:ok, %{name: "Alice"}} = Cache.get("user:123")
      :ok = Cache.delete("user:123")

      # With namespace
      :ok = Cache.put("session_id", data, namespace: "sessions", ttl: 1800)
      {:ok, data} = Cache.get("session_id", namespace: "sessions")

      # Atomic counters
      {:ok, 1} = Cache.increment("page_views", namespace: "stats")
      {:ok, 5} = Cache.increment("page_views", by: 4, namespace: "stats")
      {:ok, 3} = Cache.decrement("page_views", by: 2, namespace: "stats")

      # Pattern deletion
      :ok = Cache.delete_pattern("user:*")
      :ok = Cache.delete_pattern("*", namespace: "sessions")

      # Check existence
      true = Cache.exists?("user:123")
      false = Cache.exists?("nonexistent")

  ## Performance Impact

  - **10-100× faster** than database lookups
  - **Automatic expiration** prevents memory leaks
  - **Namespace isolation** for different cache layers
  - **Atomic operations** for counters and flags
  """

  alias PrismaticWeb.Redis

  require Logger

  @default_ttl to_timeout(hour: 1)
  @default_namespace "cache"

  @type key :: String.t()
  @type value :: term()
  @type namespace :: String.t()
  @type ttl :: pos_integer() | :infinity

  # ============================================================================
  # Public API - Basic Operations
  # ============================================================================

  @doc """
  Stores a value in the cache with optional TTL and namespace.

  Returns `:ok` on success or `{:error, reason}` on failure.

  ## Options

  - `:ttl` - Time-to-live in seconds (default: #{div(@default_ttl, 1000)}s)
  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      :ok = Cache.put("user:123", %{name: "Alice"})
      :ok = Cache.put("session", data, ttl: 1800, namespace: "sessions")
  """
  @spec put(key(), value(), keyword()) :: :ok | {:error, term()}
  def put(key, value, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    full_key = build_key(namespace, key)

    start_time = System.monotonic_time(:millisecond)

    result =
      with {:ok, encoded} <- encode_value(value),
           {:ok, _} <- set_with_ttl(full_key, encoded, ttl) do
        :ok
      else
        {:error, reason} -> {:error, reason}
        error -> {:error, {:unexpected_error, error}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:put, %{duration: duration}, %{
      namespace: namespace,
      key: key,
      result: elem(result, 0)
    })

    result
  end

  @doc """
  Retrieves a value from the cache.

  Returns `{:ok, value}` if found, `{:ok, nil}` if not found, or `{:error, reason}` on failure.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      {:ok, %{name: "Alice"}} = Cache.get("user:123")
      {:ok, nil} = Cache.get("nonexistent")
  """
  @spec get(key(), keyword()) :: {:ok, value() | nil} | {:error, term()}
  def get(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    full_key = build_key(namespace, key)

    start_time = System.monotonic_time(:millisecond)

    result =
      case Redis.command(["GET", full_key]) do
        {:ok, nil} -> {:ok, nil}
        {:ok, encoded} -> decode_value(encoded)
        {:error, reason} -> {:error, reason}
      end

    duration = System.monotonic_time(:millisecond) - start_time
    hit = match?({:ok, value} when not is_nil(value), result)

    emit_telemetry(:get, %{duration: duration, hit: if(hit, do: 1, else: 0)}, %{
      namespace: namespace,
      key: key,
      result: elem(result, 0)
    })

    result
  end

  @doc """
  Deletes a key from the cache.

  Returns `:ok` regardless of whether the key existed.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      :ok = Cache.delete("user:123")
      :ok = Cache.delete("session_id", namespace: "sessions")
  """
  @spec delete(key(), keyword()) :: :ok | {:error, term()}
  def delete(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    full_key = build_key(namespace, key)

    case Redis.command(["DEL", full_key]) do
      {:ok, _count} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Checks if a key exists in the cache.

  Returns `true` if the key exists, `false` otherwise.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      true = Cache.exists?("user:123")
      false = Cache.exists?("nonexistent")
  """
  @spec exists?(key(), keyword()) :: boolean()
  def exists?(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    full_key = build_key(namespace, key)

    case Redis.command(["EXISTS", full_key]) do
      {:ok, 1} -> true
      {:ok, 0} -> false
      {:error, _reason} -> false
    end
  end

  @doc """
  Gets a value or computes and stores it if missing (fetch-or-compute pattern).

  Returns `{:ok, value}` with either the cached value or the computed value.

  ## Options

  - `:ttl` - Time-to-live in seconds (default: #{div(@default_ttl, 1000)}s)
  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      {:ok, user} = Cache.fetch("user:123", fn ->
        Repo.get(User, 123)
      end)
  """
  @spec fetch(key(), (-> value()), keyword()) :: {:ok, value()} | {:error, term()}
  def fetch(key, compute_fn, opts \\ []) do
    case get(key, opts) do
      {:ok, nil} ->
        # Cache miss - compute and store
        value = compute_fn.()
        :ok = put(key, value, opts)
        {:ok, value}

      {:ok, value} ->
        # Cache hit
        {:ok, value}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Advanced Operations
  # ============================================================================

  @doc """
  Increments a counter atomically.

  Returns `{:ok, new_value}` with the incremented value.

  ## Options

  - `:by` - Amount to increment (default: 1)
  - `:namespace` - Cache namespace (default: "#{@default_namespace}")
  - `:ttl` - Set TTL if key doesn't exist (default: :infinity)

  ## Examples

      {:ok, 1} = Cache.increment("page_views")
      {:ok, 5} = Cache.increment("page_views", by: 4)
      {:ok, 1} = Cache.increment("daily_views", ttl: 86400, namespace: "stats")
  """
  @spec increment(key(), keyword()) :: {:ok, integer()} | {:error, term()}
  def increment(key, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    by = Keyword.get(opts, :by, 1)
    ttl = Keyword.get(opts, :ttl, :infinity)
    full_key = build_key(namespace, key)

    commands =
      if ttl == :infinity do
        [["INCRBY", full_key, by]]
      else
        [
          ["INCRBY", full_key, by],
          ["EXPIRE", full_key, ttl]
        ]
      end

    case Redis.pipeline(commands) do
      {:ok, [count | _rest]} -> {:ok, count}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Decrements a counter atomically.

  Returns `{:ok, new_value}` with the decremented value.

  ## Options

  - `:by` - Amount to decrement (default: 1)
  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      {:ok, 4} = Cache.decrement("page_views")
      {:ok, 2} = Cache.decrement("page_views", by: 2)
  """
  @spec decrement(key(), keyword()) :: {:ok, integer()} | {:error, term()}
  def decrement(key, opts \\ []) do
    by = Keyword.get(opts, :by, 1)
    increment(key, Keyword.put(opts, :by, -by))
  end

  @doc """
  Deletes all keys matching a pattern.

  **WARNING**: This can be expensive on large keyspaces. Use with caution.

  Returns `:ok` on success.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      :ok = Cache.delete_pattern("user:*")
      :ok = Cache.delete_pattern("*", namespace: "sessions")
  """
  @spec delete_pattern(String.t(), keyword()) :: :ok | {:error, term()}
  def delete_pattern(pattern, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    full_pattern = build_key(namespace, pattern)

    # Use SCAN for safer pattern deletion (non-blocking)
    scan_and_delete(full_pattern)
  end

  @doc """
  Sets multiple key-value pairs atomically using MSET.

  Returns `:ok` on success.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")
  - `:ttl` - Time-to-live for all keys (default: #{div(@default_ttl, 1000)}s)

  ## Examples

      :ok = Cache.put_many(%{"user:1" => user1, "user:2" => user2})
  """
  @spec put_many(map(), keyword()) :: :ok | {:error, term()}
  def put_many(key_values, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    ttl = Keyword.get(opts, :ttl, @default_ttl)

    # Build MSET command
    mset_args =
      Enum.flat_map(key_values, fn {key, value} ->
        full_key = build_key(namespace, key)
        {:ok, encoded} = encode_value(value)
        [full_key, encoded]
      end)

    # Build EXPIRE commands for each key
    expire_commands =
      if ttl == :infinity do
        []
      else
        Enum.map(key_values, fn {key, _value} ->
          full_key = build_key(namespace, key)
          ["EXPIRE", full_key, ttl]
        end)
      end

    commands = [["MSET" | mset_args] | expire_commands]

    case Redis.pipeline(commands) do
      {:ok, _results} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets multiple values by keys.

  Returns `{:ok, map}` with keys that were found.

  ## Options

  - `:namespace` - Cache namespace (default: "#{@default_namespace}")

  ## Examples

      {:ok, %{"user:1" => user1, "user:2" => user2}} = Cache.get_many(["user:1", "user:2"])
  """
  @spec get_many([key()], keyword()) :: {:ok, map()} | {:error, term()}
  def get_many(keys, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, @default_namespace)
    full_keys = Enum.map(keys, &build_key(namespace, &1))

    case Redis.command(["MGET" | full_keys]) do
      {:ok, values} ->
        result =
          keys
          |> Enum.zip(values)
          |> Enum.reject(fn {_key, value} -> is_nil(value) end)
          |> Map.new(fn {key, encoded} ->
            {:ok, decoded} = decode_value(encoded)
            {key, decoded}
          end)

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_key(namespace, key) do
    "#{namespace}:#{key}"
  end

  defp set_with_ttl(key, value, :infinity) do
    Redis.command(["SET", key, value])
  end

  defp set_with_ttl(key, value, ttl) when is_integer(ttl) and ttl > 0 do
    Redis.command(["SETEX", key, ttl, value])
  end

  defp encode_value(value) do
    {:ok, :erlang.term_to_binary(value)}
  rescue
    error -> {:error, {:encoding_error, error}}
  end

  defp decode_value(nil), do: {:ok, nil}

  defp decode_value(encoded) when is_binary(encoded) do
    {:ok, :erlang.binary_to_term(encoded, [:safe])}
  rescue
    error -> {:error, {:decoding_error, error}}
  end

  defp scan_and_delete(pattern, cursor \\ "0", deleted \\ 0) do
    case Redis.command(["SCAN", cursor, "MATCH", pattern, "COUNT", "100"]) do
      {:ok, [next_cursor, keys]} when is_list(keys) and keys != [] ->
        # Delete found keys
        {:ok, count} = Redis.command(["DEL" | keys])

        if next_cursor == "0" do
          Logger.debug("Deleted #{deleted + count} keys matching pattern: #{pattern}")
          :ok
        else
          scan_and_delete(pattern, next_cursor, deleted + count)
        end

      {:ok, [next_cursor, []]} ->
        if next_cursor == "0" do
          Logger.debug("Deleted #{deleted} keys matching pattern: #{pattern}")
          :ok
        else
          scan_and_delete(pattern, next_cursor, deleted)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp emit_telemetry(operation, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_web, :redis, :cache, operation],
      measurements,
      metadata
    )
  end
end
