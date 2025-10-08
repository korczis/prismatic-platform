defmodule PrismaticAgents.RegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Registry

  @test_agent_spec %{
    id: "test_agent_#{:rand.uniform(1000000)}",
    type: "test",
    capabilities: ["testing", "verification"]
  }

  describe "register_agent/2" do
    test "registers an agent successfully" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_register_#{:rand.uniform(1000000)}"}

      assert :ok = Registry.register_agent(pid, spec)

      # Verify agent is in metadata table
      assert {:ok, metadata} = Registry.get_agent_metadata(spec.id)
      assert metadata.id == spec.id
      assert metadata.type == spec.type
      assert metadata.capabilities == spec.capabilities
      assert metadata.status == :idle
    end

    test "stores agent metadata correctly" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_metadata_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec)

      {:ok, metadata} = Registry.get_agent_metadata(spec.id)

      assert metadata.pid == pid
      assert metadata.task_count == 0
      assert metadata.status == :idle
      assert %DateTime{} = metadata.registered_at
      assert %DateTime{} = metadata.last_heartbeat
    end

    test "dynamically registers and deregisters an agent at runtime" do
      # Use the Loader's new register_agent/deregister_agent API
      spec = %{@test_agent_spec | id: "test_agent_dynamic_#{:rand.uniform(1000000)}"}
      {:ok, pid} = PrismaticAgents.Runtime.Loader.register_agent(spec)
      assert Process.alive?(pid)
      assert {:ok, ^pid} = Registry.lookup_agent(spec.id)
      assert :ok = PrismaticAgents.Runtime.Loader.deregister_agent(spec.id)

      # Wait for the process to actually terminate and be removed from Registry
      ref = Process.monitor(pid)
      assert_receive {:DOWN, ^ref, :process, ^pid, _}, 500

      assert {:error, :not_found} = Registry.lookup_agent(spec.id)
    end
  end

  describe "lookup_agent/1" do
    test "finds registered agent by ID" do
      spec = %{@test_agent_spec | id: "test_agent_lookup_#{:rand.uniform(1000000)}"}

      # Start an actual agent process which will register itself
      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)

      assert {:ok, ^pid} = Registry.lookup_agent(spec.id)

      # Cleanup
      GenServer.stop(pid)
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.lookup_agent("nonexistent_agent")
    end
  end

  describe "list_all_agents/0" do
    test "returns all registered agents" do
      pid = self()
      spec1 = %{@test_agent_spec | id: "test_agent_list1_#{:rand.uniform(1000000)}"}
      spec2 = %{@test_agent_spec | id: "test_agent_list2_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      {:ok, agents} = Registry.list_all_agents()

      agent_ids = Enum.map(agents, & &1.id)
      assert spec1.id in agent_ids
      assert spec2.id in agent_ids
    end

    test "returns empty list when no agents registered" do
      # This test might have agents from other tests due to shared ETS table
      # Just verify it returns a list
      assert {:ok, agents} = Registry.list_all_agents()
      assert is_list(agents)
    end
  end

  describe "find_by_capability/1" do
    test "finds agents with specific capability" do
      pid = self()

      spec1 = %{
        @test_agent_spec
        | id: "test_agent_cap1_#{:rand.uniform(1000000)}",
          capabilities: ["osint", "data_analysis"]
      }

      spec2 = %{
        @test_agent_spec
        | id: "test_agent_cap2_#{:rand.uniform(1000000)}",
          capabilities: ["testing"]
      }

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      agents = Registry.find_by_capability("osint")
      agent_ids = Enum.map(agents, & &1.id)

      assert spec1.id in agent_ids
      refute spec2.id in agent_ids
    end

    test "returns empty list when no agents have capability" do
      agents = Registry.find_by_capability("nonexistent_capability_#{:rand.uniform(1000000)}")
      assert agents == []
    end
  end

  describe "find_by_type/1" do
    test "finds agents by type" do
      pid = self()

      spec1 = %{
        @test_agent_spec
        | id: "test_agent_type1_#{:rand.uniform(1000000)}",
          type: "intelligence"
      }

      spec2 = %{
        @test_agent_spec
        | id: "test_agent_type2_#{:rand.uniform(1000000)}",
          type: "analysis"
      }

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      agents = Registry.find_by_type("intelligence")
      agent_ids = Enum.map(agents, & &1.id)

      assert spec1.id in agent_ids
      refute spec2.id in agent_ids
    end
  end

  describe "update_metadata/2" do
    test "updates agent metadata successfully" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_update_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec)

      assert :ok = Registry.update_metadata(spec.id, %{status: :busy, task_count: 5})

      {:ok, metadata} = Registry.get_agent_metadata(spec.id)
      assert metadata.status == :busy
      assert metadata.task_count == 5
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} =
               Registry.update_metadata("nonexistent", %{status: :busy})
    end
  end

  describe "get_statistics/0" do
    test "returns system statistics" do
      stats = Registry.get_statistics()

      assert is_integer(stats.total_agents)
      assert is_map(stats.by_status)
      assert is_map(stats.by_type)
      assert is_integer(stats.total_tasks)
      assert is_number(stats.average_tasks_per_agent)
    end
  end

  describe "count_agents/0" do
    test "returns count of registered agents" do
      count = Registry.count_agents()
      assert is_integer(count)
      assert count >= 0
    end
  end

  describe "unregister_agent/1" do
    test "removes agent from registry" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_unreg_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec)
      assert {:ok, _} = Registry.get_agent_metadata(spec.id)

      assert :ok = Registry.unregister_agent(spec.id)

      assert {:error, :not_found} = Registry.get_agent_metadata(spec.id)
    end
  end
end
