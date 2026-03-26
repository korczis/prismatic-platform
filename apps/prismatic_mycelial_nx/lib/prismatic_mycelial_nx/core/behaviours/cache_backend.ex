defmodule PrismaticMycelialNx.Core.Behaviours.CacheBackend do
  @moduledoc """
  Behaviour for cache storage backends.

  Backends provide the actual storage mechanism for the caching
  system, with support for different storage strategies.

  ## Included Backends

  - `PrismaticMycelialNx.Cache.Backend.ETS` - High-performance local cache
  - `PrismaticMycelialNx.Cache.Backend.PersistentTerm` - Read-heavy immutable data
  - `PrismaticMycelialNx.Cache.Backend.Distributed` - Cluster-wide cache

  ## Required Callbacks

  - `init/1` - Initialize the backend
  - `get/2` - Retrieve a value
  - `put/3` - Store a value
  - `delete/2` - Remove a value
  - `exists?/2` - Check if key exists
  - `clear/1` - Clear all entries
  - `size/1` - Get entry count

  ## Optional Callbacks

  - `keys/1` - List all keys
  - `stats/1` - Get backend statistics

  ## Custom Backend Example

      defmodule MyApp.RedisBackend do
        @behaviour PrismaticMycelialNx.Core.Behaviours.CacheBackend

        @impl true
        def init(opts) do
          pool_size = Keyword.get(opts, :pool_size, 5)
          {:ok, %{pool_size: pool_size}}
        end

        @impl true
        def get(state, key) do
          case Redix.command(:redix, ["GET", key]) do
            {:ok, nil} -> {:error, :not_found}
            {:ok, value} -> {:ok, :erlang.binary_to_term(value, [:safe])}
            {:error, _} = error -> error
          end
        end

        @impl true
        def put(state, key, entry) do
          binary = :erlang.term_to_binary(entry)
          case Redix.command(:redix, ["SET", key, binary]) do
            {:ok, _} -> :ok
            {:error, _} = error -> error
          end
        end
      end

  ## Performance Characteristics

  | Backend | Read | Write | Memory | Persistence |
  |---------|------|-------|--------|-------------|
  | ETS | O(1) | O(1) | Process | No |
  | PersistentTerm | O(1) | O(n)* | Global | No |
  | Distributed | O(1)+ | O(1)+ | Cluster | Optional |

  * PersistentTerm writes trigger global GC
  + Network latency dependent
  """

  @type state :: term()
  @type key :: term()
  @type entry :: map()
  @type stats :: map()

  @doc """
  Initializes the backend with options.

  ## Parameters

  - `opts` - Keyword list of options

  ## Returns

  - `{:ok, state}` on success
  """
  @callback init(keyword()) :: {:ok, state()}

  @doc """
  Gets a value from the cache.

  ## Parameters

  - `state` - Backend state
  - `key` - Cache key

  ## Returns

  - `{:ok, entry}` if found
  - `{:error, :not_found}` if not found
  """
  @callback get(state(), key()) :: {:ok, entry()} | {:error, :not_found | term()}

  @doc """
  Puts a value in the cache.

  ## Parameters

  - `state` - Backend state
  - `key` - Cache key
  - `entry` - Cache entry (map with value, ttl, metadata)

  ## Returns

  - `:ok` on success
  """
  @callback put(state(), key(), entry()) :: :ok | {:error, term()}

  @doc """
  Deletes a key from the cache.

  ## Parameters

  - `state` - Backend state
  - `key` - Cache key

  ## Returns

  - `:ok` (even if key didn't exist)
  """
  @callback delete(state(), key()) :: :ok | {:error, term()}

  @doc """
  Checks if a key exists in the cache.

  ## Parameters

  - `state` - Backend state
  - `key` - Cache key

  ## Returns

  Boolean indicating existence.
  """
  @callback exists?(state(), key()) :: boolean()

  @doc """
  Clears all entries from the cache.

  ## Returns

  - `:ok` on success
  """
  @callback clear(state()) :: :ok

  @doc """
  Returns the number of entries in the cache.
  """
  @callback size(state()) :: non_neg_integer()

  @doc """
  Returns all keys in the cache.

  Note: May be expensive for large caches.

  ## Returns

  - `{:ok, keys}` on success
  """
  @callback keys(state()) :: {:ok, [key()]} | {:error, term()}

  @doc """
  Returns backend statistics.

  ## Returns

  Map containing:
  - `:backend` - Backend module
  - `:size` - Number of entries
  - `:memory_bytes` - Memory usage
  - Additional backend-specific stats
  """
  @callback stats(state()) :: {:ok, stats()}

  @optional_callbacks [keys: 1, stats: 1]

  @doc """
  Injects default implementations when used.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.CacheBackend

      @impl true
      def keys(_state), do: {:error, :not_implemented}

      @impl true
      def stats(state) do
        {:ok,
         %{
           backend: __MODULE__,
           size: size(state),
           status: :running
         }}
      end

      defoverridable keys: 1, stats: 1
    end
  end
end
