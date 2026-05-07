defmodule Darwinization.StorageDebugTest do
  use ExUnit.Case, async: true

  alias Darwinization.{Storage, Lineage}

  test "debug storage operations step by step" do
    # Start storage
    unique_timestamp = :erlang.system_time()
    unique_name = :"debug_#{unique_timestamp}"
    unique_ets_table = :"debug_ets_#{unique_timestamp}"

    IO.puts("\n=== Storage Debug ===")
    IO.puts("Starting storage with name: #{inspect(unique_name)}, table: #{inspect(unique_ets_table)}")

    {:ok, storage_pid} = Storage.start_link([
      mode: :ets,
      name: unique_name,
      ets_table: unique_ets_table
    ])

    IO.puts("Storage PID: #{inspect(storage_pid)}")

    # Create a lineage
    {:ok, lineage} = Lineage.new(%{
      name: "debug-lineage",
      version: "1.0.0",
      task_type: "test_task",
      ir_case_ref: "debug_ir",
      pvm_strategy: :conservative,
      status: :active
    })

    IO.puts("Created lineage with ID: #{lineage.id}")

    # Put lineage
    IO.puts("Putting lineage...")
    put_result = GenServer.call(storage_pid, {:put_lineage, lineage}, 5_000)
    IO.puts("Put result: #{inspect(put_result)}")

    # Check ETS table directly
    IO.puts("ETS table contents:")
    ets_contents = :ets.tab2list(unique_ets_table)
    IO.puts("ETS contents: #{inspect(ets_contents, pretty: true)}")

    # Get lineage
    IO.puts("Getting lineage...")
    get_result = GenServer.call(storage_pid, {:get_lineage, lineage.id}, 5_000)
    IO.puts("Get result: #{inspect(get_result)}")

    # Check direct ETS lookup with more debugging
    lookup_key = {:lineage, lineage.id}
    IO.puts("Lookup key being used: #{inspect(lookup_key)}")
    IO.puts("Lineage ID: '#{lineage.id}' (binary length: #{byte_size(lineage.id)})")

    direct_lookup = :ets.lookup(unique_ets_table, lookup_key)
    IO.puts("Direct ETS lookup result: #{inspect(direct_lookup)}")

    # Let's check all keys in ETS to see the format
    all_keys = :ets.select(unique_ets_table, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])
    IO.puts("All ETS keys: #{inspect(all_keys)}")

    # Compare the key we're looking for vs what's actually in ETS
    case ets_contents do
      [{actual_key, actual_id, _lineage}] ->
        IO.puts("Actual key in ETS: #{inspect(actual_key)}")
        IO.puts("Actual ID in ETS: '#{actual_id}' (binary length: #{byte_size(actual_id)})")
        IO.puts("Our lookup key: #{inspect(lookup_key)}")
        IO.puts("Keys match? #{actual_key == lookup_key}")
        IO.puts("IDs match? #{actual_id == lineage.id}")
        IO.puts("Exact key match test: #{:ets.lookup(unique_ets_table, actual_key)}")
      _ ->
        IO.puts("Unexpected ETS contents format")
    end

    # Cleanup
    GenServer.stop(storage_pid)

    IO.puts("=== Debug Session Complete ===")

    # The test always passes, we just want to see the debug output
    assert true
  end
end
