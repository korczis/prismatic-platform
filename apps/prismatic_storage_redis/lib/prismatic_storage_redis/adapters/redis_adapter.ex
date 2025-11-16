defmodule PrismaticStorageRedis.Adapters.RedisAdapter do
  @moduledoc """
  Redis-based storage adapter for Prismatic Storage Core.

  Implements trait-based APIs for canonical, storable, queryable, streamable, and transactional operations.
  """

  @behaviour PrismaticStorageCore.Traits.CanonicalStorable
  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable
  @behaviour PrismaticStorageCore.Traits.Transactional

  require Logger

  defstruct conn: nil, namespace: "prismatic"

  @type t :: %__MODULE__{
          conn: GenServer.server(),
          namespace: String.t()
        }

  @doc """
  Initializes a new RedisAdapter with the given options.
  """
  @spec new(term()) :: t()
  def new(opts) do
    %__MODULE__{
      conn: Keyword.fetch!(opts, :conn),
      namespace: Keyword.get(opts, :namespace, "prismatic")
    }
  end

  # CanonicalStorable trait
  @impl true
  @spec batch_operate(term(), term()) :: term()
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

  # Stubs for all required but unimplemented callbacks (to silence compile warnings)
  @impl true
  def get_canonical(_adapter, _key, _opts), do: {:error, :not_implemented}
  @impl true
  def get_versions(_adapter, _key), do: {:error, :not_implemented}
  @impl true
  def migrate_to(_adapter, _target_version), do: {:error, :not_implemented}
  @impl true
  def optimize_cache(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def put_canonical(_adapter, _canonical), do: {:error, :not_implemented}
  @impl true
  def query_relationships(_adapter, _spec), do: {:error, :not_implemented}
  @impl true
  def refresh_semantics(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def search_semantic(_adapter, _spec), do: {:error, :not_implemented}
  @impl true
  def stream_canonical(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def update_relationships(_adapter, _id, _relationships, _opts), do: {:error, :not_implemented}
  @impl true
  def validate_integrity(_adapter, _opts), do: {:error, :not_implemented}

  @impl true
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Storable trait
  @impl true
  @spec put(term(), term(), term(), term(), term()) :: term()
  def put(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key, value) do
    k = redis_key(ns, key)
    "OK" = Redix.command!(conn, ["SET", k, Jason.encode!(value)])
    {:ok, value}
  end

  @impl true
  @spec get(term(), term(), term(), term()) :: term()
  def get(%__MODULE__{conn: conn, namespace: ns}, _ns_param, key) do
    k = redis_key(ns, key)

    case Redix.command!(conn, ["GET", k]) do
      nil -> {:error, :not_found}
      json -> {:ok, Jason.decode!(json)}
    end
  end

  @impl true
  @spec delete(term(), term(), term(), term()) :: term()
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
  @spec query(term(), term(), term()) :: term()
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
  @spec count(term(), term()) :: term()
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  def aggregate(_adapter, _query_spec, _aggregation), do: {:error, :not_implemented}

  # Streamable trait
  @impl true
  @spec stream(term(), term()) :: term()
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

  # Transactional trait
  @impl true
  @spec transaction(term(), term(), term()) :: term()
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

  @spec rollback(term(), term()) :: term()
  def rollback(_adapter, _reason) do
    {:error, :not_implemented}
  end

  # Add missing update/3 for batch_operate
  @spec update(term(), term(), term()) :: term()
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp redis_key(ns, key), do: "#{ns}:#{key}"
end
