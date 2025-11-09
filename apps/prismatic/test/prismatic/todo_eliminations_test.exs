defmodule Prismatic.TodoEliminationsTest do
  @moduledoc """
  Tests for the 5 TODO eliminations completed in this session.

  Tests the implementations that replaced TODOs:
  - Real system load calculation
  - Real agent count retrieval
  - Czech date parsing implementation
  - Database persistence for agent memory
  - Registration data usage in MCP coordinator
  """

  use ExUnit.Case, async: true

  describe "system load calculation (PLAT-1200)" do
    test "get_system_load/0 returns valid load percentage" do
      # Call the actual function through the RealtimeIntelligenceGenerator
      load =
        call_private_function(
          Prismatic.RealtimeIntelligenceGenerator,
          :get_system_load,
          []
        )

      assert is_number(load)
      assert load >= 0
      assert load <= 100
    end
  end

  describe "agent count retrieval (PLAT-1201)" do
    test "get_registry_count/1 handles valid pid" do
      # Create a mock pid for testing
      pid = spawn(fn -> :timer.sleep(100) end)

      count =
        call_private_function(
          Prismatic.RealtimeIntelligenceGenerator,
          :get_registry_count,
          [pid]
        )

      assert is_integer(count)
      assert count >= 0
    end

    test "get_registry_count/1 handles invalid pid gracefully" do
      invalid_pid = spawn(fn -> exit(:normal) end)
      # Ensure process is dead
      Process.sleep(10)

      count =
        call_private_function(
          Prismatic.RealtimeIntelligenceGenerator,
          :get_registry_count,
          [invalid_pid]
        )

      assert count == 0
    end
  end

  describe "Czech date parsing (PLAT-1205)" do
    test "parse_date/1 handles Czech date format" do
      result =
        call_private_function(
          Prismatic.Registries.CzechRegistryClient,
          :parse_date,
          ["15.1.2024"]
        )

      assert {:ok, datetime} = result
      assert %DateTime{year: 2024, month: 1, day: 15} = datetime
    end

    test "parse_date/1 handles Czech date format with slash" do
      result =
        call_private_function(
          Prismatic.Registries.CzechRegistryClient,
          :parse_date,
          ["31/12/2023"]
        )

      assert {:ok, datetime} = result
      assert %DateTime{year: 2023, month: 12, day: 31} = datetime
    end

    test "parse_date/1 handles ISO format" do
      result =
        call_private_function(
          Prismatic.Registries.CzechRegistryClient,
          :parse_date,
          ["2024-03-15"]
        )

      assert {:ok, datetime} = result
      assert %DateTime{year: 2024, month: 3, day: 15} = datetime
    end

    test "parse_date/1 rejects invalid dates" do
      invalid_dates = [
        # Invalid day/month
        "32.13.2024",
        # Non-numeric
        "abc.def.ghij",
        # Invalid ISO
        "2024-13-32",
        # Empty string
        "",
        # Nil input
        nil
      ]

      for invalid_date <- invalid_dates do
        result =
          call_private_function(
            Prismatic.Registries.CzechRegistryClient,
            :parse_date,
            [invalid_date]
          )

        assert {:error, _reason} = result
      end
    end
  end

  describe "database persistence for agent memory (PLAT-1104)" do
    test "persist_to_database/3 creates persistent ETS table" do
      agent_id = "test_agent"
      key = "test_key"

      entry = %{
        value: "test_value",
        expires_at: nil,
        created_at: DateTime.utc_now(),
        namespace: nil
      }

      # Call the persist function
      result =
        call_private_function(
          Prismatic.Agents.Memory,
          :persist_to_database,
          [agent_id, key, entry]
        )

      assert result == :ok

      # Verify data was stored in persistent table
      persistent_table = :agent_memory_persistent
      stored_entry = :ets.lookup(persistent_table, "#{agent_id}:#{key}")

      assert [{_key, stored_data}] = stored_entry
      assert stored_data.agent_id == agent_id
      assert stored_data.key == key
      assert stored_data.value == entry.value
      assert stored_data.persisted_at != nil

      # Cleanup
      :ets.delete(persistent_table, "#{agent_id}:#{key}")
    end

    test "persist_to_database/3 handles errors gracefully" do
      # This test ensures error handling works
      result =
        call_private_function(
          Prismatic.Agents.Memory,
          :persist_to_database,
          ["agent", "key", %{invalid: :structure}]
        )

      # Should return :ok or error tuple, not crash
      assert result in [:ok, {:error, _}] or match?({:error, _}, result)
    end
  end

  describe "registration data usage in MCP coordinator (PLAT-1103)" do
    setup do
      # Setup a test state for the MCP coordinator
      state = %{agent_id: "test_coordinator"}
      {:ok, state: state}
    end

    test "session registration uses provided session_id", %{state: state} do
      registration_data = %{session_id: "custom_session_123"}

      result =
        call_private_function(
          Prismatic.Agents.Eliminator.McpCoordinator,
          :handle_call,
          [{:register_session, registration_data}, self(), state]
        )

      assert {:reply, {:ok, session_id}, _new_state} = result
      assert session_id == "custom_session_123"
    end

    test "session registration generates ID from agent_id", %{state: state} do
      registration_data = %{agent_id: "custom_agent"}

      result =
        call_private_function(
          Prismatic.Agents.Eliminator.McpCoordinator,
          :handle_call,
          [{:register_session, registration_data}, self(), state]
        )

      assert {:reply, {:ok, session_id}, _new_state} = result
      assert String.starts_with?(session_id, "session_custom_agent_")
    end

    test "session registration falls back to state agent_id", %{state: state} do
      registration_data = %{other_data: "ignored"}

      result =
        call_private_function(
          Prismatic.Agents.Eliminator.McpCoordinator,
          :handle_call,
          [{:register_session, registration_data}, self(), state]
        )

      assert {:reply, {:ok, session_id}, _new_state} = result
      assert String.starts_with?(session_id, "session_test_coordinator_")
    end
  end

  # Helper function to call private functions for testing
  defp call_private_function(module, function, args) do
    try do
      apply(module, function, args)
    rescue
      UndefinedFunctionError ->
        # If the function doesn't exist or is private, skip the test
        ExUnit.Case.flunk(
          "Private function #{module}.#{function}/#{length(args)} not accessible for testing"
        )
    end
  end
end
