#!/usr/bin/env elixir

# Debug script for Storage issues
alias Darwinization.{FitnessStats, Lineage, Storage}

IO.puts("=== Storage Debug Session ===")

# Start storage
unique_timestamp = :erlang.system_time()
unique_name = :"debug_#{unique_timestamp}"
unique_ets_table = :"debug_ets_#{unique_timestamp}"

IO.puts("Starting storage with name: #{inspect(unique_name)}, table: #{inspect(unique_ets_table)}")

{:ok, storage_pid} = Storage.start_link([
  mode: :ets,
  name: unique_name,
  ets_table: unique_ets_table
])

IO.puts("Storage PID: #{inspect(storage_pid)}")

# Get storage info
storage_info = GenServer.call(storage_pid, :info, 5_000)
IO.puts("Storage info: #{inspect(storage_info, pretty: true)}")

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

# Try to get lineage
IO.puts("Getting lineage...")
get_result = GenServer.call(storage_pid, {:get_lineage, lineage.id}, 5_000)
IO.puts("Get result: #{inspect(get_result)}")

# Check direct ETS lookup
direct_lookup = :ets.lookup(unique_ets_table, {:lineage, lineage.id})
IO.puts("Direct ETS lookup: #{inspect(direct_lookup)}")

# Try a manual ETS lookup by key pattern
all_lineage_keys = :ets.select(unique_ets_table, [{{:lineage, :"$1", :"$2"}, [], [{{:"$1", :"$2"}}]}])
IO.puts("All lineage keys in ETS: #{inspect(all_lineage_keys)}")

# Cleanup
GenServer.stop(storage_pid)

IO.puts("=== Debug Session Complete ===")
