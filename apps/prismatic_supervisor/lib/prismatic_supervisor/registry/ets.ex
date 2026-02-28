defmodule PrismaticSupervisor.Registry.ETS do
  @moduledoc """
  ETS-backed registry implementation for dev/test environments.

  Stores application metadata in a named ETS table with `:set` semantics.
  This backend is lightweight, requires no external dependencies, and
  provides O(1) lookups by app name with O(n) scans for domain filtering.

  ## Configuration

      config :prismatic_supervisor, :registry_backend, PrismaticSupervisor.Registry.ETS

  ## Table Structure

  Each entry is stored as `{app_name :: atom(), metadata :: map()}`.
  """

  @behaviour PrismaticSupervisor.Registry.Behaviour

  @table_name :prismatic_supervisor_registry

  @impl true
  @spec init(keyword()) :: {:ok, :ets.table()} | {:error, term()}
  def init(_opts \\ []) do
    case :ets.info(@table_name) do
      :undefined ->
        table = :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
        {:ok, table}

      _info ->
        # Table already exists, reuse it
        {:ok, @table_name}
    end
  end

  @impl true
  @spec register(atom(), map()) :: :ok | {:error, term()}
  def register(app_name, metadata) when is_atom(app_name) and is_map(metadata) do
    ensure_table!()
    timestamp = DateTime.utc_now()

    full_metadata =
      case :ets.lookup(@table_name, app_name) do
        [{^app_name, existing}] ->
          Map.merge(existing, metadata)
          |> Map.put(:updated_at, timestamp)

        [] ->
          metadata
          |> Map.put_new(:registered_at, timestamp)
          |> Map.put(:updated_at, timestamp)
      end

    :ets.insert(@table_name, {app_name, full_metadata})
    :ok
  end

  @impl true
  @spec unregister(atom()) :: :ok
  def unregister(app_name) when is_atom(app_name) do
    ensure_table!()
    :ets.delete(@table_name, app_name)
    :ok
  end

  @impl true
  @spec lookup(atom()) :: {:ok, map()} | {:error, :not_found}
  def lookup(app_name) when is_atom(app_name) do
    ensure_table!()

    case :ets.lookup(@table_name, app_name) do
      [{^app_name, metadata}] -> {:ok, metadata}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  @spec list_all() :: [{atom(), map()}]
  def list_all do
    ensure_table!()

    @table_name
    |> :ets.tab2list()
    |> Enum.sort_by(fn {name, _meta} -> name end)
  end

  @impl true
  @spec by_domain(atom()) :: [{atom(), map()}]
  def by_domain(domain) when is_atom(domain) do
    ensure_table!()

    @table_name
    |> :ets.tab2list()
    |> Enum.filter(fn {_name, meta} -> Map.get(meta, :domain) == domain end)
    |> Enum.sort_by(fn {name, _meta} -> name end)
  end

  @impl true
  @spec update(atom(), map()) :: :ok | {:error, :not_found}
  def update(app_name, updates) when is_atom(app_name) and is_map(updates) do
    ensure_table!()

    case :ets.lookup(@table_name, app_name) do
      [{^app_name, existing}] ->
        merged = Map.merge(existing, updates) |> Map.put(:updated_at, DateTime.utc_now())
        :ets.insert(@table_name, {app_name, merged})
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  @impl true
  @spec count() :: non_neg_integer()
  def count do
    ensure_table!()
    :ets.info(@table_name, :size)
  end

  @impl true
  @spec clear() :: :ok
  def clear do
    ensure_table!()
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Returns the ETS table name used by this backend.

  Useful for debugging and introspection.
  """
  @spec table_name() :: atom()
  def table_name, do: @table_name

  # Ensures the ETS table exists, creating it if necessary.
  # This handles cases where the table owner process has died.
  @spec ensure_table!() :: :ok
  defp ensure_table! do
    case :ets.info(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _info ->
        :ok
    end
  end
end
