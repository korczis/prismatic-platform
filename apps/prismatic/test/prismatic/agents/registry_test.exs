defmodule Prismatic.Agents.RegistryTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Agents.Registry

  alias Prismatic.Agents.Registry

  @moduledoc """
  Comprehensive test suite for Prismatic.Agents.Registry module.
  Tests agent registration, discovery, and lifecycle management.

  Test Coverage:
  - GenServer lifecycle and initialization (3 tests)
  - Agent registration (4 tests)
  - Agent lookup and retrieval (3 tests)
  - Agent unregistration (3 tests)
  - Agent discovery by type (2 tests)
  - Agent discovery by capability (3 tests)
  - Status updates (3 tests)
  - List operations (2 tests)
  - ETS integration (3 tests)
  - PubSub event broadcasting (2 tests)
  - Error handling (3 tests)
  - Concurrent operations (2 tests)
  """

  setup do
    # Start the registry under test supervision
    {:ok, registry_pid} = start_supervised({Registry, []})

    # Clean up any existing agents from previous tests
    Registry.list_agents()
    |> Enum.each(fn agent ->
      Registry.unregister_agent(agent.id)
    end)

    %{registry_pid: registry_pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully and registers process", %{registry_pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
      assert Process.whereis(Registry) == pid
    end

    test "initializes with empty agent list" do
      agents = Registry.list_agents()
      assert agents == []
    end

    test "creates ETS table on startup" do
      # Verify ETS table exists
      table_info = :ets.info(:agent_registry)
      assert table_info != :undefined
      assert table_info[:type] == :set
      assert table_info[:named_table] == true
      assert table_info[:read_concurrency] == true
    end
  end

  describe "register_agent/2" do
    test "registers agent with full metadata" do
      agent_id = "strategic-commander-1"

      metadata = %{
        type: :strategic_command,
        capabilities: [:planning, :coordination, :decision_making],
        pid: self(),
        status: :active,
        config: %{max_tasks: 10}
      }

      assert :ok = Registry.register_agent(agent_id, metadata)

      # Verify agent is registered
      {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.id == agent_id
      assert agent.type == :strategic_command
      assert agent.capabilities == [:planning, :coordination, :decision_making]
      assert agent.status == :active
    end

    test "registers agent with minimal metadata" do
      agent_id = "minimal-agent"

      metadata = %{
        type: :tactical_command,
        pid: self()
      }

      assert :ok = Registry.register_agent(agent_id, metadata)

      {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.id == agent_id
      assert agent.type == :tactical_command
      # Default status
      assert agent.status == :active
      assert agent.registered_at != nil
    end

    test "stores agent in both ETS and GenServer state" do
      agent_id = "dual-storage-test"

      metadata = %{
        type: :domain_specialist,
        capabilities: [:analysis],
        pid: self()
      }

      Registry.register_agent(agent_id, metadata)

      # Check ETS storage
      case :ets.lookup(:agent_registry, agent_id) do
        [{^agent_id, agent_data}] ->
          assert agent_data.id == agent_id
          assert agent_data.type == :domain_specialist

        [] ->
          flunk("Agent not found in ETS table")
      end

      # Check GenServer state (via list_agents)
      agents = Registry.list_agents()
      assert Enum.any?(agents, fn agent -> agent.id == agent_id end)
    end

    test "allows re-registration of same agent (idempotent)" do
      agent_id = "idempotent-agent"

      metadata1 = %{type: :worker, pid: self(), version: 1}
      metadata2 = %{type: :worker, pid: self(), version: 2}

      assert :ok = Registry.register_agent(agent_id, metadata1)
      assert :ok = Registry.register_agent(agent_id, metadata2)

      {:ok, agent} = Registry.get_agent(agent_id)
      # Latest registration wins
      assert agent.version == 2
    end
  end

  describe "get_agent/1" do
    test "returns agent metadata for registered agent" do
      agent_id = "test-agent-1"

      Registry.register_agent(agent_id, %{
        type: :analyzer,
        capabilities: [:data_analysis],
        pid: self()
      })

      assert {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.id == agent_id
      assert agent.type == :analyzer
      assert agent.capabilities == [:data_analysis]
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.get_agent("non-existent-agent")
    end

    test "returns complete metadata including defaults" do
      agent_id = "metadata-test"

      Registry.register_agent(agent_id, %{
        type: :coordinator,
        pid: self()
      })

      {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.id == agent_id
      assert agent.status == :active
      assert agent.registered_at != nil
    end
  end

  describe "get_agent_pid/1" do
    test "returns PID for registered agent" do
      agent_id = "pid-test-agent"
      test_pid = self()

      Registry.register_agent(agent_id, %{
        type: :worker,
        pid: test_pid
      })

      assert {:ok, pid} = Registry.get_agent_pid(agent_id)
      assert pid == test_pid
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.get_agent_pid("missing-agent")
    end

    test "returns current PID even after re-registration" do
      agent_id = "pid-update-test"
      pid1 = self()

      Registry.register_agent(agent_id, %{type: :worker, pid: pid1})

      # Simulate re-registration with new PID (in real scenario, different process)
      pid2 = spawn(fn -> :timer.sleep(1000) end)
      Registry.register_agent(agent_id, %{type: :worker, pid: pid2})

      {:ok, current_pid} = Registry.get_agent_pid(agent_id)
      assert current_pid == pid2
    end
  end

  describe "unregister_agent/1" do
    test "removes agent from registry" do
      agent_id = "unregister-test"

      Registry.register_agent(agent_id, %{type: :worker, pid: self()})

      # Verify agent exists
      assert {:ok, _agent} = Registry.get_agent(agent_id)

      # Unregister
      assert :ok = Registry.unregister_agent(agent_id)

      # Verify agent no longer exists
      assert {:error, :not_found} = Registry.get_agent(agent_id)
    end

    test "removes agent from ETS table" do
      agent_id = "ets-cleanup-test"

      Registry.register_agent(agent_id, %{type: :worker, pid: self()})

      # Verify in ETS
      assert :ets.lookup(:agent_registry, agent_id) != []

      Registry.unregister_agent(agent_id)

      # Verify removed from ETS
      assert :ets.lookup(:agent_registry, agent_id) == []
    end

    test "unregistering non-existent agent is safe" do
      # Should not raise error
      assert :ok = Registry.unregister_agent("never-registered")
    end
  end

  describe "find_by_type/1" do
    test "finds all agents of specific type" do
      # Register multiple agents with different types
      Registry.register_agent("strategic-1", %{type: :strategic_command, pid: self()})
      Registry.register_agent("strategic-2", %{type: :strategic_command, pid: self()})
      Registry.register_agent("tactical-1", %{type: :tactical_command, pid: self()})
      Registry.register_agent("domain-1", %{type: :domain_specialist, pid: self()})

      strategic_agents = Registry.find_by_type(:strategic_command)

      assert length(strategic_agents) == 2
      assert Enum.all?(strategic_agents, fn agent -> agent.type == :strategic_command end)
      assert Enum.any?(strategic_agents, fn agent -> agent.id == "strategic-1" end)
      assert Enum.any?(strategic_agents, fn agent -> agent.id == "strategic-2" end)
    end

    test "returns empty list when no agents of type exist" do
      Registry.register_agent("agent-1", %{type: :worker, pid: self()})

      agents = Registry.find_by_type(:non_existent_type)
      assert agents == []
    end
  end

  describe "find_by_capability/1" do
    test "finds all agents with specific capability" do
      Registry.register_agent("agent-1", %{
        type: :analyst,
        capabilities: [:data_analysis, :visualization],
        pid: self()
      })

      Registry.register_agent("agent-2", %{
        type: :coordinator,
        capabilities: [:coordination, :data_analysis],
        pid: self()
      })

      Registry.register_agent("agent-3", %{
        type: :worker,
        capabilities: [:computation],
        pid: self()
      })

      analysts = Registry.find_by_capability(:data_analysis)

      assert length(analysts) == 2
      assert Enum.all?(analysts, fn agent -> :data_analysis in agent.capabilities end)
    end

    test "returns empty list when no agents have capability" do
      Registry.register_agent("agent-1", %{
        type: :worker,
        capabilities: [:basic_tasks],
        pid: self()
      })

      agents = Registry.find_by_capability(:advanced_analytics)
      assert agents == []
    end

    test "handles agents without capabilities field" do
      Registry.register_agent("no-capabilities", %{
        type: :simple_worker,
        pid: self()
        # No capabilities field
      })

      agents = Registry.find_by_capability(:any_capability)
      assert agents == []
    end
  end

  describe "update_status/2" do
    test "updates agent status successfully" do
      agent_id = "status-test"

      Registry.register_agent(agent_id, %{
        type: :worker,
        pid: self(),
        status: :active
      })

      assert :ok = Registry.update_status(agent_id, :busy)

      {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.status == :busy
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.update_status("missing-agent", :busy)
    end

    test "status update is reflected in ETS" do
      agent_id = "ets-status-test"

      Registry.register_agent(agent_id, %{type: :worker, pid: self()})
      Registry.update_status(agent_id, :idle)

      # Check ETS directly
      [{^agent_id, agent_data}] = :ets.lookup(:agent_registry, agent_id)
      assert agent_data.status == :idle
    end
  end

  describe "list_agents/0" do
    test "lists all registered agents" do
      # Register several agents
      Registry.register_agent("agent-1", %{type: :worker, pid: self()})
      Registry.register_agent("agent-2", %{type: :analyst, pid: self()})
      Registry.register_agent("agent-3", %{type: :coordinator, pid: self()})

      agents = Registry.list_agents()

      assert length(agents) == 3
      agent_ids = Enum.map(agents, & &1.id)
      assert "agent-1" in agent_ids
      assert "agent-2" in agent_ids
      assert "agent-3" in agent_ids
    end

    test "returns empty list when no agents registered" do
      agents = Registry.list_agents()
      assert agents == []
    end
  end

  describe "get_agent_count/0 - Bug Fix: FunctionClauseError (ARCHER SUPREME)" do
    test "returns zero count for empty registry" do
      # Ensure registry is empty
      agents = Registry.list_agents()
      assert agents == []

      # Verify count is zero
      count = Registry.get_agent_count()
      assert count == 0
      assert is_integer(count)
    end

    test "returns correct count for single agent" do
      Registry.register_agent("single-agent", %{type: :worker, pid: self()})

      count = Registry.get_agent_count()
      assert count == 1
    end

    test "returns correct count for multiple agents" do
      # Register multiple agents
      Enum.each(1..15, fn i ->
        Registry.register_agent("agent-#{i}", %{
          type: :worker,
          pid: self(),
          index: i
        })
      end)

      count = Registry.get_agent_count()
      assert count == 15
    end

    test "count increases when agents are registered" do
      # Initial count
      initial_count = Registry.get_agent_count()
      assert initial_count == 0

      # Register first agent
      Registry.register_agent("count-test-1", %{type: :worker, pid: self()})
      count1 = Registry.get_agent_count()
      assert count1 == 1

      # Register second agent
      Registry.register_agent("count-test-2", %{type: :analyst, pid: self()})
      count2 = Registry.get_agent_count()
      assert count2 == 2

      # Register third agent
      Registry.register_agent("count-test-3", %{type: :coordinator, pid: self()})
      count3 = Registry.get_agent_count()
      assert count3 == 3
    end

    test "count decreases when agents are unregistered" do
      # Register agents
      Registry.register_agent("count-decrease-1", %{type: :worker, pid: self()})
      Registry.register_agent("count-decrease-2", %{type: :worker, pid: self()})
      Registry.register_agent("count-decrease-3", %{type: :worker, pid: self()})

      # Verify initial count
      initial_count = Registry.get_agent_count()
      assert initial_count == 3

      # Unregister one agent
      Registry.unregister_agent("count-decrease-1")
      count1 = Registry.get_agent_count()
      assert count1 == 2

      # Unregister another agent
      Registry.unregister_agent("count-decrease-2")
      count2 = Registry.get_agent_count()
      assert count2 == 1

      # Unregister final agent
      Registry.unregister_agent("count-decrease-3")
      count3 = Registry.get_agent_count()
      assert count3 == 0
    end

    test "count remains same when re-registering same agent (idempotent)" do
      agent_id = "idempotent-count-test"

      # Initial registration
      Registry.register_agent(agent_id, %{type: :worker, pid: self(), version: 1})
      count1 = Registry.get_agent_count()
      assert count1 == 1

      # Re-register same agent (should overwrite, not add)
      Registry.register_agent(agent_id, %{type: :worker, pid: self(), version: 2})
      count2 = Registry.get_agent_count()
      assert count2 == 1
    end

    test "count handles concurrent registrations correctly" do
      # Register agents concurrently
      tasks =
        Enum.map(1..25, fn i ->
          Task.async(fn ->
            Registry.register_agent("concurrent-count-#{i}", %{
              type: :worker,
              pid: self(),
              index: i
            })
          end)
        end)

      # Wait for all registrations to complete
      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify count matches expected
      final_count = Registry.get_agent_count()
      assert final_count == 25
    end

    test "count remains consistent with list_agents length" do
      # Test various scenarios to ensure consistency

      # Empty state
      count0 = Registry.get_agent_count()
      agents0 = Registry.list_agents()
      assert count0 == length(agents0)

      # Register some agents
      Enum.each(1..7, fn i ->
        Registry.register_agent("consistency-#{i}", %{type: :worker, pid: self()})
      end)

      count1 = Registry.get_agent_count()
      agents1 = Registry.list_agents()
      assert count1 == length(agents1)
      assert count1 == 7

      # Unregister some agents
      Registry.unregister_agent("consistency-3")
      Registry.unregister_agent("consistency-5")

      count2 = Registry.get_agent_count()
      agents2 = Registry.list_agents()
      assert count2 == length(agents2)
      assert count2 == 5

      # Register more agents
      Enum.each(8..12, fn i ->
        Registry.register_agent("consistency-#{i}", %{type: :analyst, pid: self()})
      end)

      final_count = Registry.get_agent_count()
      final_agents = Registry.list_agents()
      assert final_count == length(final_agents)
      assert final_count == 10
    end

    test "get_agent_count responds properly to GenServer.call format" do
      # This test validates the bug fix specifically
      # The issue was FunctionClauseError in handle_call/3 for :get_agent_count

      # Test direct GenServer call (what was failing before)
      count_result = GenServer.call(Registry, :get_agent_count, 5_000)
      assert is_integer(count_result)
      assert count_result >= 0

      # Test via public API (should be same result)
      api_count = Registry.get_agent_count()
      assert api_count == count_result
    end

    test "get_agent_count works under load" do
      # Stress test to ensure stability under concurrent access

      # Pre-register some agents
      Enum.each(1..5, fn i ->
        Registry.register_agent("load-test-#{i}", %{type: :worker, pid: self()})
      end)

      # Concurrent count queries
      count_tasks =
        Enum.map(1..50, fn _i ->
          Task.async(fn -> Registry.get_agent_count() end)
        end)

      # Concurrent registrations
      register_tasks =
        Enum.map(6..15, fn i ->
          Task.async(fn ->
            Registry.register_agent("load-test-#{i}", %{type: :worker, pid: self()})
          end)
        end)

      # Wait for all operations
      count_results = Task.await_many(count_tasks)
      register_results = Task.await_many(register_tasks)

      # All count calls should succeed and return valid integers
      assert Enum.all?(count_results, &(is_integer(&1) and &1 >= 0))
      assert Enum.all?(register_results, &(&1 == :ok))

      # Final count should be consistent
      final_count = Registry.get_agent_count()
      final_agents = Registry.list_agents()
      assert final_count == length(final_agents)
      assert final_count == 15
    end
  end

  describe "ETS integration" do
    test "supports concurrent reads from ETS" do
      # Register agents
      Enum.each(1..10, fn i ->
        Registry.register_agent("agent-#{i}", %{
          type: :worker,
          pid: self(),
          index: i
        })
      end)

      # Spawn multiple processes reading concurrently
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            agent_id = "agent-#{rem(i, 10) + 1}"

            case :ets.lookup(:agent_registry, agent_id) do
              [{^agent_id, _agent_data}] -> :ok
              [] -> :error
            end
          end)
        end)

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "ETS and state remain synchronized after operations" do
      agent_id = "sync-test"

      # Register
      Registry.register_agent(agent_id, %{type: :worker, pid: self()})

      # Check both sources
      [{^agent_id, ets_agent}] = :ets.lookup(:agent_registry, agent_id)
      {:ok, state_agent} = Registry.get_agent(agent_id)
      assert ets_agent.id == state_agent.id

      # Update status
      Registry.update_status(agent_id, :busy)

      # Verify both updated
      [{^agent_id, ets_agent_updated}] = :ets.lookup(:agent_registry, agent_id)
      {:ok, state_agent_updated} = Registry.get_agent(agent_id)
      assert ets_agent_updated.status == :busy
      assert state_agent_updated.status == :busy

      # Unregister
      Registry.unregister_agent(agent_id)

      # Verify both removed
      assert :ets.lookup(:agent_registry, agent_id) == []
      assert {:error, :not_found} = Registry.get_agent(agent_id)
    end

    test "ETS table has correct configuration" do
      table_info = :ets.info(:agent_registry)

      assert table_info[:type] == :set
      assert table_info[:named_table] == true
      assert table_info[:read_concurrency] == true
      assert table_info[:protection] == :public
    end
  end

  describe "PubSub event broadcasting" do
    test "broadcasts registration events" do
      # Subscribe to agent events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      agent_id = "broadcast-test-1"

      Registry.register_agent(agent_id, %{
        type: :worker,
        pid: self()
      })

      # Verify registration event received
      assert_receive {:agent_event, :registered, agent_data}, 1000
      assert agent_data.id == agent_id
      assert agent_data.type == :worker
    end

    test "broadcasts unregistration events" do
      # Subscribe to agent events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      agent_id = "broadcast-test-2"

      Registry.register_agent(agent_id, %{type: :worker, pid: self()})

      # Clear registration message
      receive do
        {:agent_event, :registered, _} -> :ok
      after
        100 -> :ok
      end

      Registry.unregister_agent(agent_id)

      # Verify unregistration event received
      assert_receive {:agent_event, :unregistered, event_data}, 1000
      assert event_data.id == agent_id
    end
  end

  describe "error handling" do
    test "handles nil agent_id gracefully" do
      result = Registry.register_agent(nil, %{type: :worker, pid: self()})

      # Should handle gracefully (implementation-dependent)
      assert result in [:ok] or match?({:error, _}, result)
    end

    test "handles malformed metadata gracefully" do
      agent_id = "malformed-test"

      # Register with minimal metadata (missing type)
      result = Registry.register_agent(agent_id, %{pid: self()})

      # Should not crash
      assert result in [:ok] or match?({:error, _}, result)
    end

    test "handles operations on crashed agent processes" do
      # Spawn a process that immediately exits
      dead_pid = spawn(fn -> :ok end)
      # Ensure process is dead
      :timer.sleep(50)

      agent_id = "dead-process-agent"

      # Should register even with dead PID
      assert :ok =
               Registry.register_agent(agent_id, %{
                 type: :worker,
                 pid: dead_pid
               })

      # Should still be retrievable
      {:ok, agent} = Registry.get_agent(agent_id)
      assert agent.pid == dead_pid

      # Registry doesn't monitor PIDs - that's the supervisor's job
      # This is intentional design: registry is for discovery, not lifecycle
    end
  end

  describe "concurrent operations" do
    test "handles concurrent registrations safely" do
      # Spawn multiple processes registering agents
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            Registry.register_agent("concurrent-#{i}", %{
              type: :worker,
              pid: self(),
              index: i
            })
          end)
        end)

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all agents registered
      agents = Registry.list_agents()
      assert length(agents) >= 50
    end

    test "handles concurrent reads and writes safely" do
      # Pre-register some agents
      Enum.each(1..10, fn i ->
        Registry.register_agent("mixed-#{i}", %{type: :worker, pid: self()})
      end)

      # Mix of reads and writes
      tasks =
        Enum.map(1..30, fn i ->
          Task.async(fn ->
            case rem(i, 3) do
              0 ->
                Registry.register_agent("new-#{i}", %{type: :worker, pid: self()})

              1 ->
                Registry.get_agent("mixed-#{rem(i, 10) + 1}")

              2 ->
                Registry.find_by_type(:worker)
            end
          end)
        end)

      results = Task.await_many(tasks)

      # All operations should succeed without crashes
      assert length(results) == 30
    end
  end
end
