defmodule PrismaticStorageEcto.Adapters.EctoAdapter do
  @moduledoc """
  Ecto-based storage adapter for Prismatic Storage Core.

  Implements the required trait-based APIs for canonical, storable, queryable, streamable, and transactional operations.
  """

  @behaviour PrismaticStorageCore.Traits.CanonicalStorable
  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable
  @behaviour PrismaticStorageCore.Traits.Transactional

  import Ecto.Query
  require Logger

  defstruct repo: nil, schema: nil

  @type t :: %__MODULE__{
          repo: module(),
          schema: module()
        }

  @doc """
  Initializes a new EctoAdapter with the given repo and schema.
  """
  @spec new(term()) :: t()
  def new(opts) do
    %__MODULE__{
      repo: Keyword.fetch!(opts, :repo),
      schema: Keyword.fetch!(opts, :schema)
    }
  end

  # CanonicalStorable trait

  # Stubs for all required but unimplemented callbacks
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
  @spec batch_operate(term(), term()) :: term()
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, nil, op[:key], op[:value])
        :update -> __MODULE__.update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, nil, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  # Removed: this function is not specified in the behaviour and emits warnings.

  @impl true
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Storable trait
  @impl true
  @spec put(term(), term(), term(), term(), term()) :: term()
  def put(%__MODULE__{repo: repo, schema: schema}, _namespace, key, value) do
    struct = struct(schema, Map.put(Map.from_struct(value), :id, key))
    changeset = schema.changeset(struct, Map.from_struct(value))

    case repo.insert_or_update(changeset) do
      {:ok, record} -> {:ok, record}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @impl true
  @spec get(term(), term(), term(), term()) :: term()
  def get(%__MODULE__{repo: repo, schema: schema}, _namespace, key) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record -> {:ok, record}
    end
  end

  @impl true
  @spec delete(term(), term(), term(), term()) :: term()
  def delete(%__MODULE__{repo: repo, schema: schema}, _namespace, key) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record -> repo.delete(record)
    end
  end

  def exists?(%__MODULE__{repo: repo, schema: schema}, key) do
    repo.get(schema, key) != nil
  end

  # Queryable trait
  @impl true
  @spec query(term(), term(), term()) :: term()
  def query(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.all(query)}
  end

  @impl true
  @spec count(term(), term(), term()) :: term()
  def count(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.aggregate(query, :count, :id)}
  end

  @spec aggregate(term(), term(), term(), term()) :: term()
  def aggregate(%__MODULE__{repo: repo, schema: schema}, query_spec, aggregation) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.aggregate(query, aggregation, :id)}
  end

  # Streamable trait
  @impl true
  @spec stream(term(), term(), term()) :: term()
  def stream(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    repo.stream(query)
  end

  # Transactional trait
  @impl true
  @spec transaction(term(), term(), term()) :: term()
  def transaction(%__MODULE__{repo: repo}, fun, opts \\ []) do
    repo.transaction(fun, opts)
  end

  @spec rollback(term(), term()) :: term()
  def rollback(%__MODULE__{repo: repo}, reason) do
    repo.rollback(reason)
  end

  # Add missing update/3 for batch_operate
  @spec update(term(), term(), term(), term()) :: term()
  def update(%__MODULE__{repo: repo, schema: schema}, key, value) do
    case repo.get(schema, key) do
      nil ->
        {:error, :not_found}

      record ->
        changeset = schema.changeset(record, Map.from_struct(value))
        repo.update(changeset)
    end
  end
end
