defmodule Darwinization.StorageTest do
  use ExUnit.Case, async: true
  # doctest Darwinization.Storage

  alias Darwinization.{Storage, Lineage, FitnessStats, FitnessSample}

  setup do
    # Start storage with ETS mode for testing with unique table
    unique_timestamp = :erlang.system_time()
    unique_name = :"test_#{unique_timestamp}"
    unique_ets_table = :"storage_test_#{unique_timestamp}"

    {:ok, storage_pid} = Storage.start_link(
      mode: :ets,
      name: unique_name,
      ets_table: unique_ets_table
    )

    on_exit(fn ->
      if Process.alive?(storage_pid) do
        GenServer.stop(storage_pid)
      end
    end)

    %{storage: storage_pid}
  end

  describe "put_lineage/1 and get_lineage/1" do
    test "ETS direct test" do
      # Test ETS directly to isolate the issue
      table_name = :debug_ets_table

      # Create table like Storage does
      _table = :ets.new(table_name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])

      # Insert data using correct ETS format - key is first element
      test_key = {:lineage, "test_id"}
      test_data = {{:lineage, "test_id"}, "test_lineage_data"}

      IO.puts("=== DIRECT ETS TEST ===")
      IO.puts("Inserting: #{inspect(test_data)}")
      insert_result = :ets.insert(table_name, test_data)
      IO.puts("Insert result: #{inspect(insert_result)}")

      # Check contents
      contents = :ets.tab2list(table_name)
      IO.puts("Table contents: #{inspect(contents)}")

      # Lookup
      lookup_result = :ets.lookup(table_name, test_key)
      IO.puts("Lookup result: #{inspect(lookup_result)}")

      # Cleanup
      :ets.delete(table_name)

      # The test should work
      assert insert_result == true
      assert length(contents) == 1
      assert lookup_result == [test_data]
    end

    test "stores and retrieves lineage", %{storage: storage} do
      {:ok, lineage} = Lineage.new(%{
        name: "test-lineage",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: "test_ir",
        pvm_strategy: :conservative,
        status: :active
      })

      assert :ok = GenServer.call(storage, {:put_lineage, lineage}, 5_000)
      assert {:ok, retrieved} = GenServer.call(storage, {:get_lineage, lineage.id}, 5_000)

      assert retrieved.id == lineage.id
      assert retrieved.name == lineage.name
      assert retrieved.task_type == lineage.task_type
    end

    test "returns error for non-existent lineage", %{storage: storage} do
      assert {:error, :not_found} = GenServer.call(storage, {:get_lineage, "non_existent"}, 5_000)
    end
  end
end
