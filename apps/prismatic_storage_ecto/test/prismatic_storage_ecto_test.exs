defmodule PrismaticStorageEcto.Test.Storage do
  @moduledoc """
  Ecto schema for test storage.
  """
  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: false}
  schema "test_storage" do
    field(:key, :string)
    field(:value, :map)
    timestamps()
  end
end

defmodule TestRepo do
  @moduledoc """
  In-memory test repository using ETS for storage.
  """

  @table_name :test_repo_storage

  def child_spec(_opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [[]]}
    }
  end

  def start_link(_opts) do
    case :ets.info(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:set, :public, :named_table])

      _ ->
        :ok
    end

    {:ok, self()}
  end

  def __adapter__, do: Ecto.Adapters.Postgres
  def config, do: []
  def __pool__, do: nil

  def get(schema, id, _opts \\ []) do
    case :ets.lookup(@table_name, {schema, id}) do
      [{_, record}] -> struct(schema, record)
      [] -> nil
    end
  end

  def get!(schema, id, opts \\ []) do
    case get(schema, id, opts) do
      nil -> raise Ecto.NoResultsError, queryable: schema
      record -> record
    end
  end

  def get_by(_schema, _clauses, _opts \\ []), do: nil
  def get_by!(schema, _clauses, _opts \\ []), do: raise(Ecto.NoResultsError, queryable: schema)

  def all(queryable, _opts \\ []) do
    schema = get_schema(queryable)

    :ets.match(@table_name, {{schema, :_}, :"$1"})
    |> Enum.map(fn [record] ->
      # If schema is a module, create struct; otherwise return map
      if is_atom(schema) && function_exported?(schema, :__struct__, 0) do
        struct(schema, record)
      else
        record
      end
    end)
  end

  def one(queryable, _opts \\ []) do
    case all(queryable) do
      [] -> nil
      [record | _] -> record
    end
  end

  def one!(queryable, opts \\ []) do
    case one(queryable, opts) do
      nil -> raise Ecto.NoResultsError, queryable: queryable
      record -> record
    end
  end

  def stream(queryable, _opts \\ []) do
    all(queryable)
  end

  def insert(struct_or_changeset, _opts \\ []) do
    record =
      case struct_or_changeset do
        %Ecto.Changeset{} = changeset ->
          Ecto.Changeset.apply_changes(changeset)

        %{__meta__: _} = map_with_meta ->
          # Schemaless map from prismatic_storage_ecto
          map_with_meta

        struct ->
          struct
      end

    # For schemaless maps, use the table name from __meta__
    {schema, map_record} =
      case record do
        %{__meta__: %{source: table_name}} when is_binary(table_name) ->
          {table_name, Map.drop(record, [:__meta__])}

        %{__struct__: schema_module} ->
          id = Map.get(record, :id) || generate_id()
          record_with_id = Map.put(record, :id, id)
          {schema_module, Map.from_struct(record_with_id)}

        plain_map when is_map(plain_map) ->
          {"default", plain_map}
      end

    # Use key as the storage key for prismatic_storage
    storage_key = Map.get(map_record, :key, generate_id())

    :ets.insert(@table_name, {{schema, storage_key}, map_record})
    {:ok, record}
  end

  def insert!(struct_or_changeset, opts \\ []) do
    {:ok, record} = insert(struct_or_changeset, opts)
    record
  end

  def update(changeset, _opts \\ []) do
    record = Ecto.Changeset.apply_changes(changeset)
    schema = record.__struct__
    id = Map.get(record, :id)

    if id do
      map_record = Map.from_struct(record)
      :ets.insert(@table_name, {{schema, id}, map_record})
      {:ok, record}
    else
      {:error, :no_id}
    end
  end

  def update!(changeset, opts \\ []) do
    {:ok, record} = update(changeset, opts)
    record
  end

  def delete(struct_or_changeset, _opts \\ []) do
    record =
      case struct_or_changeset do
        %Ecto.Changeset{} = changeset -> Ecto.Changeset.apply_changes(changeset)
        struct -> struct
      end

    schema = record.__struct__
    id = Map.get(record, :id)

    :ets.delete(@table_name, {schema, id})
    {:ok, record}
  end

  def delete!(struct_or_changeset, opts \\ []) do
    {:ok, record} = delete(struct_or_changeset, opts)
    record
  end

  def delete_all(queryable, _opts \\ []) do
    schema = get_schema(queryable)
    count = :ets.select_count(@table_name, [{{schema, :_}, [], [true]}])
    :ets.match_delete(@table_name, {{schema, :_}, :_})
    {count, nil}
  end

  def insert_or_update(changeset, opts \\ []) do
    record = Ecto.Changeset.apply_changes(changeset)
    id = Map.get(record, :id)

    if id && get(record.__struct__, id) do
      update(changeset, opts)
    else
      insert(changeset, opts)
    end
  end

  def insert_or_update!(changeset, opts \\ []) do
    {:ok, record} = insert_or_update(changeset, opts)
    record
  end

  def query(_sql, _params \\ [], _opts \\ []), do: {:ok, %{}}
  def query!(_sql, _params \\ [], _opts \\ []), do: %{}

  def transaction(fun_or_multi, _opts \\ [])
  def transaction(fun, _opts) when is_function(fun), do: {:ok, fun.()}
  def transaction(_multi, _opts), do: {:ok, :ok}

  def rollback(_value), do: :ok

  def aggregate(queryable, aggregate, field, _opts \\ []) do
    records = all(queryable)

    case aggregate do
      :count -> length(records)
      :sum -> Enum.sum(Enum.map(records, &Map.get(&1, field)))
      :avg -> Enum.sum(Enum.map(records, &Map.get(&1, field))) / max(length(records), 1)
      :max -> Enum.max_by(records, &Map.get(&1, field), fn -> 0 end) |> Map.get(field)
      :min -> Enum.min_by(records, &Map.get(&1, field), fn -> 0 end) |> Map.get(field)
    end
  end

  defp get_schema(%{__struct__: Ecto.Query, from: %{source: {table, nil}}}) when is_binary(table),
    do: table

  defp get_schema(%{__struct__: Ecto.Query, from: %{source: {_table, schema}}}), do: schema
  defp get_schema(%{__struct__: schema}), do: schema
  defp get_schema(schema) when is_atom(schema), do: schema
  defp get_schema(table) when is_binary(table), do: table

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end

defmodule PrismaticStorageEctoTest do
  use ExUnit.Case

  setup_all do
    # Initialize TestRepo ETS table
    {:ok, _} = TestRepo.start_link([])
    :ok
  end

  setup do
    # Clear ETS table before each test
    :ets.delete_all_objects(:test_repo_storage)
    :ok
  end

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEcto,
    adapter_opts: [repo: TestRepo],
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  # NOTE: Doctests skipped - require real PostgreSQL database
  # TODO: Add integration tests with test database in Phase 2
  # doctest PrismaticStorageEcto

  # Note: These tests would require a real database connection
  # For now we include contract testing which validates the interface

  describe "ecto specific functionality" do
    @tag :skip
    test "database connection required tests" do
      # These tests would require setting up a test database
      # Could be implemented with a test repo configuration
      assert true
    end
  end
end
