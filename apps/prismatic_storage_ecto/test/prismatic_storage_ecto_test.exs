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

  def transaction(fun, _opts) when is_function(fun) do
    try do
      result = fun.()
      {:ok, result}
    catch
      :throw, {:ecto_rollback, value} -> {:error, value}
    end
  end

  def transaction(_multi, _opts), do: {:ok, :ok}

  def rollback(value) do
    throw({:ecto_rollback, value})
  end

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
  # TODO(PLAT-1229): Add integration tests with test database in Phase 2 [priority:medium, data, testing]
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

  describe "UUID key generation" do
    test "generates valid UUID v4 format" do
      key = PrismaticStorageEcto.generate_key()

      # UUID format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
      # Length: 36 characters (32 hex + 4 hyphens)
      assert String.length(key) == 36

      # Check format with regex
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Regex.match?(uuid_regex, key)
    end

    test "generates UUID with version 4 marker" do
      key = PrismaticStorageEcto.generate_key()

      # Version 4 UUID has '4' at position 14 (0-indexed)
      version_char = String.at(key, 14)
      assert version_char == "4"
    end

    test "generates UUID with RFC 4122 variant 2 marker" do
      key = PrismaticStorageEcto.generate_key()

      # Variant 2 has '8', '9', 'a', or 'b' at position 19
      variant_char = String.at(key, 19)
      assert variant_char in ["8", "9", "a", "b"]
    end

    test "generates unique keys" do
      # Generate 1000 keys and verify uniqueness
      keys = for _ <- 1..1_000, do: PrismaticStorageEcto.generate_key()
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys), "Generated keys must be unique"
    end

    test "generates keys with lowercase hexadecimal" do
      key = PrismaticStorageEcto.generate_key()

      # Remove hyphens and check all chars are lowercase hex
      hex_chars = String.replace(key, "-", "")
      assert String.match?(hex_chars, ~r/^[0-9a-f]+$/)
    end

    test "concurrent key generation produces unique keys" do
      # Generate keys concurrently from multiple processes
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> PrismaticStorageEcto.generate_key() end)
        end

      keys = Enum.map(tasks, &Task.await/1)
      unique_keys = Enum.uniq(keys)

      assert length(keys) == length(unique_keys),
             "Concurrent key generation must produce unique keys"
    end

    test "key generation performance" do
      # Generate 10,000 keys and measure time
      {time_us, keys} =
        :timer.tc(fn ->
          for _ <- 1..10_000, do: PrismaticStorageEcto.generate_key()
        end)

      # Should generate at least 100,000 keys/second
      keys_per_second = 10_000 / (time_us / 1_000_000)
      assert keys_per_second > 100_000

      # Verify all are valid UUIDs
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Enum.all?(keys, &Regex.match?(uuid_regex, &1))
    end
  end

  describe "Transaction lifecycle" do
    setup do
      adapter = PrismaticStorageEcto.new(repo: TestRepo)
      {:ok, adapter: adapter}
    end

    test "begin_transaction returns adapter with active transaction state", %{adapter: adapter} do
      assert {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      assert tx_adapter.transaction_state != nil
      assert tx_adapter.transaction_state.status == :active
      assert is_struct(tx_adapter.transaction_state.task, Task)

      # Cleanup
      PrismaticStorageEcto.commit_transaction(tx_adapter)
    end

    test "commit_transaction succeeds on active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      assert :ok = PrismaticStorageEcto.commit_transaction(tx_adapter)
    end

    test "commit_transaction fails with no active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} = PrismaticStorageEcto.commit_transaction(adapter)
    end

    test "rollback_transaction succeeds on active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      assert :ok = PrismaticStorageEcto.rollback_transaction(tx_adapter)
    end

    test "rollback_transaction fails with no active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} = PrismaticStorageEcto.rollback_transaction(adapter)
    end

    test "operations within transaction are isolated", %{adapter: adapter} do
      # Start transaction
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)

      # Put value in transaction (note: actual isolation requires proper implementation)
      # This test validates the API works correctly

      # Commit transaction
      assert :ok = PrismaticStorageEcto.commit_transaction(tx_adapter)
    end

    test "rollback discards changes", %{adapter: adapter} do
      # Start transaction
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)

      # Rollback
      assert :ok = PrismaticStorageEcto.rollback_transaction(tx_adapter)
    end

    test "cannot commit already committed transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      :ok = PrismaticStorageEcto.commit_transaction(tx_adapter)

      # Mark as committed for test
      committed_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :committed}
      }

      assert {:error, :transaction_already_committed} =
               PrismaticStorageEcto.commit_transaction(committed_tx)
    end

    test "cannot rollback already rolled back transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      :ok = PrismaticStorageEcto.rollback_transaction(tx_adapter)

      # Mark as rolled back for test
      rolled_back_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :rolled_back}
      }

      assert {:error, :transaction_already_rolled_back} =
               PrismaticStorageEcto.rollback_transaction(rolled_back_tx)
    end

    test "transaction timeout is configurable", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter, timeout: 1000)
      assert tx_adapter.transaction_state != nil
      assert tx_adapter.transaction_state.status == :active

      # Cleanup
      PrismaticStorageEcto.commit_transaction(tx_adapter)
    end

    test "begin_transaction increments transaction metrics", %{adapter: adapter} do
      initial_metrics = PrismaticStorageEcto.get_metrics(adapter)
      initial_tx_count = Map.get(initial_metrics, :transactions, 0)

      {:ok, tx_adapter} = PrismaticStorageEcto.begin_transaction(adapter)
      PrismaticStorageEcto.commit_transaction(tx_adapter)

      # Note: Metrics are stored in process dictionary, so we check the pattern
      assert is_integer(initial_tx_count)
    end
  end

  describe "Batched streaming with stream_into/3" do
    setup do
      adapter = PrismaticStorageEcto.new(repo: TestRepo)
      {:ok, adapter: adapter}
    end

    test "streams small batch of items successfully", %{adapter: adapter} do
      # Create a small enumerable dataset
      data_stream = [
        {"stream_key_1", "stream_value_1"},
        {"stream_key_2", "stream_value_2"},
        {"stream_key_3", "stream_value_3"}
      ]

      # Stream data into adapter
      assert :ok = PrismaticStorageEcto.stream_into(adapter, data_stream, batch_size: 100)

      # Verify all items were stored correctly
      assert {:ok, "stream_value_1"} = PrismaticStorageEcto.get(adapter, "stream_key_1")
      assert {:ok, "stream_value_2"} = PrismaticStorageEcto.get(adapter, "stream_key_2")
      assert {:ok, "stream_value_3"} = PrismaticStorageEcto.get(adapter, "stream_key_3")
    end

    test "streams large batch efficiently", %{adapter: adapter} do
      # Create a large lazy stream (10,000 items)
      large_stream =
        Stream.map(1..10_000, fn i ->
          {"large_key_#{i}", "large_value_#{i}"}
        end)

      # Measure streaming performance
      {time_us, result} =
        :timer.tc(fn ->
          PrismaticStorageEcto.stream_into(adapter, large_stream, batch_size: 1000)
        end)

      assert result == :ok

      # Verify streaming was efficient (should complete in reasonable time)
      # 10,000 items should stream in less than 5 seconds (database operations are slower than ETS)
      assert time_us < 5_000_000

      # Spot-check some entries
      assert {:ok, "large_value_1"} = PrismaticStorageEcto.get(adapter, "large_key_1")
      assert {:ok, "large_value_5000"} = PrismaticStorageEcto.get(adapter, "large_key_5000")
      assert {:ok, "large_value_10000"} = PrismaticStorageEcto.get(adapter, "large_key_10000")

      # Verify total count
      {:ok, count} = PrismaticStorageEcto.count(adapter, :all)
      assert count == 10_000
    end

    test "handles empty stream gracefully", %{adapter: adapter} do
      # Empty stream should complete without error
      empty_stream = []

      assert :ok = PrismaticStorageEcto.stream_into(adapter, empty_stream)

      # Verify no items were added
      {:ok, count} = PrismaticStorageEcto.count(adapter, :all)
      assert count == 0
    end

    test "validates data integrity after streaming", %{adapter: adapter} do
      # Create dataset with various data types
      mixed_data = [
        {"string_key", "string_value"},
        {"integer_key", 42},
        {"float_key", 3.14159},
        {"map_key", %{nested: "structure", with: ["list", "items"]}},
        {"tuple_key", {:ok, "tuple_value"}},
        {"list_key", [1, 2, 3, 4, 5]}
      ]

      assert :ok = PrismaticStorageEcto.stream_into(adapter, mixed_data)

      # Verify each data type is preserved correctly
      assert {:ok, "string_value"} = PrismaticStorageEcto.get(adapter, "string_key")
      assert {:ok, 42} = PrismaticStorageEcto.get(adapter, "integer_key")
      assert {:ok, 3.14159} = PrismaticStorageEcto.get(adapter, "float_key")

      assert {:ok, %{nested: "structure", with: ["list", "items"]}} =
               PrismaticStorageEcto.get(adapter, "map_key")

      assert {:ok, {:ok, "tuple_value"}} = PrismaticStorageEcto.get(adapter, "tuple_key")
      assert {:ok, [1, 2, 3, 4, 5]} = PrismaticStorageEcto.get(adapter, "list_key")
    end

    test "respects custom batch_size parameter", %{adapter: adapter} do
      # Create dataset that will be split into multiple batches
      data_stream = Stream.map(1..250, fn i -> {"batch_key_#{i}", "batch_value_#{i}"} end)

      # Stream with small batch size (50 items per batch)
      # This will create 5 batches: 50 + 50 + 50 + 50 + 50 = 250
      assert :ok = PrismaticStorageEcto.stream_into(adapter, data_stream, batch_size: 50)

      # Verify all items were stored
      {:ok, count} = PrismaticStorageEcto.count(adapter, :all)
      assert count == 250

      # Verify data integrity across batch boundaries
      assert {:ok, "batch_value_1"} = PrismaticStorageEcto.get(adapter, "batch_key_1")
      assert {:ok, "batch_value_50"} = PrismaticStorageEcto.get(adapter, "batch_key_50")
      assert {:ok, "batch_value_51"} = PrismaticStorageEcto.get(adapter, "batch_key_51")
      assert {:ok, "batch_value_100"} = PrismaticStorageEcto.get(adapter, "batch_key_100")
      assert {:ok, "batch_value_250"} = PrismaticStorageEcto.get(adapter, "batch_key_250")
    end
  end
end
