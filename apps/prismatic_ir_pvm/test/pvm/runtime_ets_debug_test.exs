defmodule PVM.RuntimeETSDebugTest do
  @moduledoc """
  Debug test for RuntimeETS integration issues
  """

  use ExUnit.Case, async: false

  alias PVM.{ExecutionSupervisor, RuntimeETS}

  require Logger

  test "debug RuntimeETS integration step by step" do
    execution_id = "debug-runtime-ets-#{System.unique_integer()}"

    Logger.info("=== Debug Test Starting ===")
    Logger.info("Execution ID: #{execution_id}")

    # Step 1: Start RuntimeETS via supervisor
    Logger.info("Step 1: Starting RuntimeETS via supervisor")
    {:ok, runtime_pid} = ExecutionSupervisor.start_runtime_ets(execution_id)
    Logger.info("RuntimeETS process started: #{inspect(runtime_pid)}")

    # Give it time to fully initialize
    :timer.sleep(200)

    # Step 2: Check if process is alive
    Logger.info("Step 2: Checking if RuntimeETS process is alive")
    alive = Process.alive?(runtime_pid)
    Logger.info("Process alive: #{alive}")
    assert alive

    # Step 3: Check registry lookup
    Logger.info("Step 3: Checking PVM.ExecutionRegistry lookup")
    registry_lookup = Registry.lookup(PVM.ExecutionRegistry, {:runtime_ets, execution_id})
    Logger.info("Registry lookup result: #{inspect(registry_lookup)}")

    # Step 4: Check ETS table existence
    Logger.info("Step 4: Checking ETS table existence")
    registers_table = :"pvm_registers_#{execution_id}"
    metadata_table = :"pvm_runtime_meta_#{execution_id}"
    checkpoints_table = :"pvm_checkpoints_#{execution_id}"

    # First, let's see all ETS tables and their owners
    all_tables = :ets.all()
    Logger.info("Total ETS tables: #{length(all_tables)}")

    pvm_tables = Enum.filter(all_tables, fn table ->
      table_name = case table do
        atom when is_atom(atom) -> Atom.to_string(atom)
        ref when is_reference(ref) ->
          # Try to get table info to see if it has a name
          case :ets.info(table, :name) do
            atom when is_atom(atom) -> Atom.to_string(atom)
            _ -> ""
          end
        _ -> ""
      end
      String.contains?(table_name, "pvm")
    end)

    Logger.info("Found PVM-related tables: #{inspect(pvm_tables)}")

    registers_info = :ets.info(registers_table)
    metadata_info = :ets.info(metadata_table)
    checkpoints_info = :ets.info(checkpoints_table)

    Logger.info("Registers table (#{registers_table}) info: #{inspect(registers_info)}")
    Logger.info("Metadata table (#{metadata_table}) info: #{inspect(metadata_info)}")
    Logger.info("Checkpoints table (#{checkpoints_table}) info: #{inspect(checkpoints_info)}")

    # Check if the RuntimeETS process is actually the owner of any tables
    if length(pvm_tables) > 0 do
      Enum.each(pvm_tables, fn table ->
        info = :ets.info(table)
        if info != :undefined do
          owner = :ets.info(table, :owner)
          name = :ets.info(table, :name)
          Logger.info("Table #{inspect(table)}: name=#{inspect(name)}, owner=#{inspect(owner)}, runtime_pid=#{inspect(runtime_pid)}")
        end
      end)
    end

    # Step 5: Try direct register operation
    Logger.info("Step 5: Attempting register operation")
    put_result = RuntimeETS.put_register(execution_id, :debug_reg, "debug_value")
    Logger.info("Put register result: #{inspect(put_result)}")

    if put_result == :ok do
      get_result = RuntimeETS.get_register(execution_id, :debug_reg)
      Logger.info("Get register result: #{inspect(get_result)}")
      assert get_result == {:ok, "debug_value"}
    else
      Logger.error("Put register failed: #{inspect(put_result)}")

      # Let's check the process state
      Logger.info("Step 6: Checking process state")
      try do
        stats = RuntimeETS.get_stats(execution_id)
        Logger.info("RuntimeETS stats: #{inspect(stats)}")
      catch
        kind, error ->
          Logger.error("Failed to get stats: #{kind} #{inspect(error)}")
      end

      # Check if we can call the process directly
      Logger.info("Step 7: Direct GenServer call test")
      try do
        via_name = {:via, Registry, {PVM.ExecutionRegistry, {:runtime_ets, execution_id}}}
        direct_stats = GenServer.call(via_name, :get_stats, 5000)
        Logger.info("Direct GenServer call result: #{inspect(direct_stats)}")
      catch
        kind, error ->
          Logger.error("Direct GenServer call failed: #{kind} #{inspect(error)}")
      end

      # Final debugging: List all ETS tables
      Logger.info("Step 8: Listing all ETS tables")
      all_tables = :ets.all()
      pvm_tables = Enum.filter(all_tables, fn table ->
        table_name = to_string(table)
        String.contains?(table_name, "pvm")
      end)
      Logger.info("All PVM-related ETS tables: #{inspect(pvm_tables)}")

      flunk("RuntimeETS put_register failed - see debug output above")
    end

    # Cleanup
    Logger.info("=== Debug Test Cleanup ===")
    :ok = ExecutionSupervisor.stop_runtime_ets(execution_id)
    Logger.info("=== Debug Test Complete ===")
  end
end
