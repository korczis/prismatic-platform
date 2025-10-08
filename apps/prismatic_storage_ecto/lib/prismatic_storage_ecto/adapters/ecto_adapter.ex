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

  alias Ecto.{Repo, Changeset, Query}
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
  def new(opts) do
    %__MODULE__{
      repo: Keyword.fetch!(opts, :repo),
      schema: Keyword.fetch!(opts, :schema)
    }
  end

  # CanonicalStorable trait
  @impl true
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, op[:key], op[:value])
        :update -> __MODULE__.update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  @impl true
  def update_relationships(_adapter, _id, _relationships), do: {:error, :not_implemented}

  @impl true
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Storable trait
  @impl true
  def put(%__MODULE__{repo: repo, schema: schema}, key, value) do
    struct = struct(schema, Map.put(Map.from_struct(value), :id, key))
    changeset = schema.changeset(struct, Map.from_struct(value))
    case repo.insert_or_update(changeset) do
      {:ok, record} -> {:ok, record}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @impl true
  def get(%__MODULE__{repo: repo, schema: schema}, key) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record -> {:ok, record}
    end
  end

  @impl true
  def delete(%__MODULE__{repo: repo, schema: schema}, key) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record -> repo.delete(record)
    end
  end

  @impl true
  def exists?(%__MODULE__{repo: repo, schema: schema}, key) do
    repo.get(schema, key) != nil
  end

  # Queryable trait
  @impl true
  def query(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.all(query)}
  end

  @impl true
  def count(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.aggregate(query, :count, :id)}
  end

  @impl true
  def aggregate(%__MODULE__{repo: repo, schema: schema}, query_spec, aggregation) do
    query = from(s in schema, where: ^query_spec)
    {:ok, repo.aggregate(query, aggregation, :id)}
  end

  # Streamable trait
  @impl true
  def stream(%__MODULE__{repo: repo, schema: schema}, query_spec) do
    query = from(s in schema, where: ^query_spec)
    repo.stream(query)
  end

  # Transactional trait
  @impl true
  def transaction(%__MODULE__{repo: repo}, fun, opts \\ []) do
    repo.transaction(fun, opts)
  end

  @impl true
  def rollback(%__MODULE__{repo: repo}, reason) do
    repo.rollback(reason)
  end

  # Add missing update/3 for batch_operate
  def update(%__MODULE__{repo: repo, schema: schema}, key, value) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record ->
        changeset = schema.changeset(record, Map.from_struct(value))
        repo.update(changeset)
    end
  end
end
