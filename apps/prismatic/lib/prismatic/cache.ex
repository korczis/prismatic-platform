defmodule Prismatic.Cache do
  @moduledoc """
  High-level caching API with automatic JSON serialization, TTL support,
  namespaces, and batch operations.

  Built on top of Prismatic.Cache.Redis for reliable distributed caching
  with graceful fallback when Redis is unavailable.

  ## Features

  - **Automatic serialization** - Elixir terms converted to/from JSON automatically
  - **TTL support** - Time-to-live for automatic key expiration
  - **Namespace support** - Multi-tenant isolation with prefixed keys
  - **Batch operations** - Efficient bulk get/put operations
  - **Graceful degradation** - Continues without Redis (no caching)
  - **Type safety** - @spec annotations for all public functions

  ## Basic Usage

      # Simple get/put (automatic JSON serialization)
      :ok = Prismatic.Cache.put("user:123", %{name: "Alice", role: :admin})
      {:ok, %{"name" => "Alice", "role" => "admin"}} = Prismatic.Cache.get("user:123")

      # TTL support (expires after 1 hour)
      :ok = Prismatic.Cache.put("session:abc", session_data, ttl: :timer.hours(1))

      # Namespace support (multi-tenant)
      :ok = Prismatic.Cache.put("tenant-1", "user:123", user_data)
      {:ok, data} = Prismatic.Cache.get("tenant-1", "user:123")

      # Batch operations
      :ok = Prismatic.Cache.put_batch([
        {"key1", value1},
        {"key2", value2, ttl: 300}
      ])
      {:ok, values} = Prismatic.Cache.get_batch(["key1", "key2"])

      # Cache invalidation
      :ok = Prismatic.Cache.delete("user:123")
      :ok = Prismatic.Cache.delete("tenant-1", "user:123")

  ## Configuration

      # config/config.exs
      config :prismatic, Prismatic.Cache,
        default_ttl: :timer.hours(1),          # Default TTL (nil = no expiration)
        namespace_separator: ":",               # Separator for namespace keys
        serializer: Jason,                      # JSON library
        enable_fallback: true                   # Continue without Redis

  ## Graceful Degradation

  When Redis is unavailable, all operations return success tuples but don't
  cache data. This allows the application to continue functioning without
  caching:

      # Redis unavailable
      :ok = Prismatic.Cache.put("key", value)       # Returns :ok, no-op
      {:error, :cache_miss} = Prismatic.Cache.get("key")  # Always cache miss
  """

  alias Prismatic.Cache.Redis
  require Logger

  @type key :: String.t()
  @type value :: term()
  @type namespace :: String.t()
  @type ttl_seconds :: pos_integer()
  @type cache_result :: {:ok, value()} | {:error, :cache_miss | :redis_unavailable | term()}

  @default_ttl nil
  @namespace_separator ":"
  @serializer Jason

  ## Public API

  @doc """
  Stores a value in the cache with optional TTL.

  ## Parameters

  - `key` - Cache key (string)
  - `value` - Any Elixir term (will be JSON-encoded)
  - `opts` - Options keyword list:
    - `:ttl` - Time-to-live in seconds (integer) or `nil` for no expiration

  ## Returns

  - `:ok` - Value stored successfully
  - `{:error, reason}` - Storage failed (non-critical, continues without cache)

  ## Examples

      iex> Prismatic.Cache.put("user:123", %{name: "Alice"})
      :ok

      iex> Prismatic.Cache.put("session:abc", session_data, ttl: 3600)
      :ok

      iex> Prismatic.Cache.put("temp:data", data, ttl: :timer.minutes(5))
      :ok
  """
  @spec put(key(), value(), keyword()) :: :ok | {:error, term()}
  def put(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, get_config(:default_ttl, @default_ttl))

    with {:ok, json} <- serialize(value),
         :ok <- store_with_ttl(key, json, ttl) do
      :ok
    else
      {:error, reason} ->
        Logger.debug("Cache put failed for key #{key}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Retrieves a value from the cache.

  ## Parameters

  - `key` - Cache key (string)

  ## Returns

  - `{:ok, value}` - Value found and deserialized
  - `{:error, :cache_miss}` - Key not found
  - `{:error, reason}` - Retrieval failed

  ## Examples

      iex> Prismatic.Cache.get("user:123")
      {:ok, %{"name" => "Alice", "role" => "admin"}}

      iex> Prismatic.Cache.get("missing:key")
      {:error, :cache_miss}
  """
  @spec get(key()) :: cache_result()
  def get(key) do
    case Redis.command(["GET", key]) do
      {:ok, nil} ->
        {:error, :cache_miss}

      {:ok, json} when is_binary(json) ->
        deserialize(json)

      {:error, :redis_unavailable} ->
        {:error, :cache_miss}

      {:error, reason} ->
        Logger.debug("Cache get failed for key #{key}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Deletes a key from the cache.

  ## Parameters

  - `key` - Cache key (string)

  ## Returns

  - `:ok` - Key deleted (or didn't exist)
  - `{:error, reason}` - Deletion failed

  ## Examples

      iex> Prismatic.Cache.delete("user:123")
      :ok
  """
  @spec delete(key()) :: :ok | {:error, term()}
  def delete(key) do
    case Redis.command(["DEL", key]) do
      {:ok, _count} -> :ok
      {:error, :redis_unavailable} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  ## Namespace Operations

  @doc """
  Stores a value in a namespaced cache.

  Namespace keys are prefixed with `namespace:` by default.

  ## Parameters

  - `namespace` - Namespace prefix (e.g., "tenant-1", "user-sessions")
  - `key` - Cache key within namespace
  - `value` - Any Elixir term
  - `opts` - Options (same as `put/3`)

  ## Examples

      iex> Prismatic.Cache.put("tenant-1", "user:123", user_data)
      :ok

      # Stored as "tenant-1:user:123" in Redis
  """
  @spec put(namespace(), key(), value(), keyword()) :: :ok | {:error, term()}
  def put(namespace, key, value, opts)
      when is_binary(namespace) and is_binary(key) and is_list(opts) do
    namespaced_key = build_namespaced_key(namespace, key)
    put(namespaced_key, value, opts)
  end

  @doc """
  Retrieves a value from a namespaced cache.

  ## Parameters

  - `namespace` - Namespace prefix
  - `key` - Cache key within namespace

  ## Examples

      iex> Prismatic.Cache.get("tenant-1", "user:123")
      {:ok, %{"name" => "Alice"}}
  """
  @spec get(namespace(), key()) :: cache_result()
  def get(namespace, key) do
    namespaced_key = build_namespaced_key(namespace, key)
    get(namespaced_key)
  end

  @doc """
  Deletes a key from a namespaced cache.

  ## Parameters

  - `namespace` - Namespace prefix
  - `key` - Cache key within namespace

  ## Examples

      iex> Prismatic.Cache.delete("tenant-1", "user:123")
      :ok
  """
  @spec delete(namespace(), key()) :: :ok | {:error, term()}
  def delete(namespace, key) do
    namespaced_key = build_namespaced_key(namespace, key)
    delete(namespaced_key)
  end

  ## Batch Operations

  @doc """
  Stores multiple key-value pairs in a single operation.

  Uses Redis PIPELINE for efficient bulk storage.

  ## Parameters

  - `entries` - List of `{key, value}` or `{key, value, opts}` tuples

  ## Returns

  - `:ok` - All values stored successfully
  - `{:error, reason}` - Batch storage failed

  ## Examples

      iex> Prismatic.Cache.put_batch([
      ...>   {"user:1", %{name: "Alice"}},
      ...>   {"user:2", %{name: "Bob"}, ttl: 300},
      ...>   {"user:3", %{name: "Charlie"}}
      ...> ])
      :ok
  """
  @spec put_batch([{key(), value()} | {key(), value(), keyword()}]) :: :ok | {:error, term()}
  def put_batch(entries) do
    commands =
      Enum.flat_map(entries, fn entry ->
        case entry do
          {key, value} ->
            build_set_commands(key, value, [])

          {key, value, opts} ->
            build_set_commands(key, value, opts)
        end
      end)

    case Redis.pipeline(commands) do
      {:ok, _results} -> :ok
      {:error, :redis_unavailable} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Retrieves multiple values in a single operation.

  Uses Redis MGET for efficient bulk retrieval.

  ## Parameters

  - `keys` - List of cache keys

  ## Returns

  - `{:ok, values}` - Map of `%{key => value}` for found keys
  - `{:error, reason}` - Batch retrieval failed

  ## Examples

      iex> Prismatic.Cache.get_batch(["user:1", "user:2", "user:3"])
      {:ok, %{
        "user:1" => %{"name" => "Alice"},
        "user:2" => %{"name" => "Bob"}
        # user:3 not in cache (not in result map)
      }}
  """
  @spec get_batch([key()]) :: {:ok, %{key() => value()}} | {:error, term()}
  def get_batch(keys) when is_list(keys) do
    case Redis.command(["MGET" | keys]) do
      {:ok, values} when is_list(values) ->
        result =
          keys
          |> Enum.zip(values)
          |> Enum.reduce(%{}, fn {key, json}, acc ->
            case deserialize_safe(json) do
              {:ok, value} -> Map.put(acc, key, value)
              {:error, _} -> acc
            end
          end)

        {:ok, result}

      {:error, :redis_unavailable} ->
        {:ok, %{}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Cache Invalidation

  @doc """
  Deletes all keys matching a namespace prefix.

  **Warning**: This uses Redis SCAN to find keys, which can be slow for
  large datasets. Use with caution in production.

  ## Parameters

  - `namespace` - Namespace prefix to delete

  ## Returns

  - `{:ok, count}` - Number of keys deleted
  - `{:error, reason}` - Deletion failed

  ## Examples

      iex> Prismatic.Cache.invalidate_namespace("tenant-1")
      {:ok, 42}  # Deleted 42 keys
  """
  @spec invalidate_namespace(namespace()) :: {:ok, non_neg_integer()} | {:error, term()}
  def invalidate_namespace(namespace) do
    pattern = build_namespaced_key(namespace, "*")

    case scan_keys(pattern) do
      {:ok, keys} when is_list(keys) and length(keys) > 0 ->
        case Redis.command(["DEL" | keys]) do
          {:ok, count} -> {:ok, count}
          {:error, reason} -> {:error, reason}
        end

      {:ok, []} ->
        {:ok, 0}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks if a key exists in the cache.

  ## Parameters

  - `key` - Cache key

  ## Returns

  - `true` - Key exists
  - `false` - Key doesn't exist or cache unavailable

  ## Examples

      iex> Prismatic.Cache.exists?("user:123")
      true

      iex> Prismatic.Cache.exists?("missing:key")
      false
  """
  @spec exists?(key()) :: boolean()
  def exists?(key) do
    case Redis.command(["EXISTS", key]) do
      {:ok, 1} -> true
      {:ok, 0} -> false
      {:error, _} -> false
    end
  end

  @doc """
  Updates the TTL (expiration) for an existing key.

  ## Parameters

  - `key` - Cache key
  - `ttl` - Time-to-live in seconds

  ## Returns

  - `:ok` - TTL updated
  - `{:error, :key_not_found}` - Key doesn't exist
  - `{:error, reason}` - Update failed

  ## Examples

      iex> Prismatic.Cache.expire("session:abc", 3600)
      :ok
  """
  @spec expire(key(), ttl_seconds()) :: :ok | {:error, :key_not_found | term()}
  def expire(key, ttl_seconds) when is_integer(ttl_seconds) and ttl_seconds > 0 do
    case Redis.command(["EXPIRE", key, to_string(ttl_seconds)]) do
      {:ok, 1} -> :ok
      {:ok, 0} -> {:error, :key_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  ## Private Functions

  defp serialize(value) do
    serializer = get_config(:serializer, @serializer)

    case serializer.encode(value) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:serialization_failed, reason}}
    end
  end

  defp deserialize(json) when is_binary(json) do
    serializer = get_config(:serializer, @serializer)

    case serializer.decode(json) do
      {:ok, value} -> {:ok, value}
      {:error, reason} -> {:error, {:deserialization_failed, reason}}
    end
  end

  defp deserialize_safe(nil), do: {:error, :nil_value}
  defp deserialize_safe(json), do: deserialize(json)

  defp store_with_ttl(key, json, nil) do
    case Redis.command(["SET", key, json]) do
      {:ok, "OK"} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp store_with_ttl(key, json, ttl) when is_integer(ttl) and ttl > 0 do
    case Redis.command(["SETEX", key, to_string(ttl), json]) do
      {:ok, "OK"} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp build_namespaced_key(namespace, key) do
    separator = get_config(:namespace_separator, @namespace_separator)
    "#{namespace}#{separator}#{key}"
  end

  defp build_set_commands(key, value, opts) do
    ttl = Keyword.get(opts, :ttl, get_config(:default_ttl, @default_ttl))

    case serialize(value) do
      {:ok, json} ->
        if ttl do
          [["SETEX", key, to_string(ttl), json]]
        else
          [["SET", key, json]]
        end

      {:error, _reason} ->
        []
    end
  end

  defp scan_keys(pattern) do
    scan_keys_recursive("0", pattern, [])
  end

  defp scan_keys_recursive(cursor, pattern, acc) do
    case Redis.command(["SCAN", cursor, "MATCH", pattern, "COUNT", "100"]) do
      {:ok, [next_cursor, keys]} ->
        new_acc = acc ++ keys

        if next_cursor == "0" do
          {:ok, new_acc}
        else
          scan_keys_recursive(next_cursor, pattern, new_acc)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_config(key, default) do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(key, default)
  end
end
