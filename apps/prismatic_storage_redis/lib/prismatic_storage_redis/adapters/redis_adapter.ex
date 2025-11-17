defmodule PrismaticStorageRedis.Adapters.RedisAdapter do
  @moduledoc """
  Redis-based storage adapter for Prismatic Storage Core.

  ## Implementation Status

  **FULLY IMPLEMENTED:**
  - Basic storage operations: get/put/delete/exists
  - Simple querying with pattern matching
  - Basic streaming capabilities
  - Simplified transaction wrapper

  **PARTIALLY IMPLEMENTED:**
  - Batch operations (basic support only)

  **NOT IMPLEMENTED:**
  - Canonical storage operations (get_canonical, put_canonical, etc.)
  - Advanced querying (relationships, semantic search)
  - Version management and migration
  - Cache optimization and integrity validation
  - Performance metrics (returns dummy data)
  - Transaction rollback

  Use this adapter for basic Redis key-value operations.
  For advanced features, use ETS or Ecto adapters.
  """

  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable

  require Logger

  defstruct conn: nil, namespace: "prismatic"

  @type t :: %__MODULE__{
          conn: GenServer.server(),
          namespace: String.t()
        }

  @doc """
  Initializes a new RedisAdapter with the given options.
  """
  def new(opts) do
    %__MODULE__{
      conn: Keyword.fetch!(opts, :conn),
      namespace: Keyword.get(opts, :namespace, "prismatic")
    }
  end

  # Basic batch operations (kept for partial Storable support)
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, nil, op[:key], op[:value])
        :update -> update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, nil, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  # Performance metrics (basic implementation for monitoring)
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Storable trait
  @impl true
  def put(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key, value) do
    k = redis_key(ns, key)
    "OK" = Redix.command!(conn, ["SET", k, Jason.encode!(value)])
    {:ok, value}
  end

  @impl true
  def get(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)

    case Redix.command!(conn, ["GET", k]) do
      nil -> {:error, :not_found}
      json -> {:ok, Jason.decode!(json)}
    end
  end

  @impl true
  def delete(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)

    case Redix.command!(conn, ["DEL", k]) do
      1 -> :ok
      _ -> {:error, :not_found}
    end
  end

  @impl true
  def exists?(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)
    Redix.command!(conn, ["EXISTS", k]) == 1
  end

  # Queryable trait
  @impl true
  def query(%__MODULE__{conn: conn, namespace: ns}, %{pattern: pattern}) do
    keys = Redix.command!(conn, ["KEYS", "#{ns}:#{pattern}"])

    results =
      Enum.map(keys, fn k ->
        {:ok, json} = Redix.command!(conn, ["GET", k])
        Jason.decode!(json)
      end)

    {:ok, results}
  end

  @impl true
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  # TODO(PLAT-2102): Implement aggregation for Redis (SUM, AVG, COUNT, etc.)
  # Priority: low
  # Effort: 4h
  # Context: Redis is key-value store, aggregation requires client-side processing
  # Impact: Returns :not_implemented - aggregate results client-side after query/2
  # Alternative: Use SCAN + client-side reduction for simple aggregations
  # Example:
  #   {:ok, results} = query(adapter, %{pattern: "user:*"})
  #   count = Enum.count(results)
  #   sum_ages = Enum.reduce(results, 0, fn user, acc -> acc + user["age"] end)
  def aggregate(_adapter, _query_spec, _aggregation), do: {:error, :not_implemented}

  # Streamable trait
  @impl true
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

  # Basic transaction support (simplified implementation)
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

  # Add missing update/3 for batch_operate
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp redis_key(ns, key), do: "#{ns}:#{key}"
end
