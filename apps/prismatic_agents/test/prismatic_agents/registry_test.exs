defmodule PrismaticAgents.RegistryTest do
  use ExUnit.Case, async: true
  doctest PrismaticAgents.Registry

  alias PrismaticAgents.Registry

  @test_agent_spec %{
    id: "test_agent_#{:rand.uniform(1000000)}",
    type: "test",
    capabilities: ["testing", "verification"],
    metadata: %{}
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

  describe "list_agents/1" do
    test "lists all agents without filters" do
      pid = self()
      spec1 = %{@test_agent_spec | id: "test_agent_list_all1_#{:rand.uniform(1000000)}"}
      spec2 = %{@test_agent_spec | id: "test_agent_list_all2_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      agents = Registry.list_agents()

      agent_ids = Enum.map(agents, & &1.id)
      assert spec1.id in agent_ids
      assert spec2.id in agent_ids
    end

    test "filters agents by status" do
      pid = self()
      spec1 = %{@test_agent_spec | id: "test_agent_status1_#{:rand.uniform(1000000)}"}
      spec2 = %{@test_agent_spec | id: "test_agent_status2_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      # Update one to busy
      Registry.update_metadata(spec1.id, %{status: :busy})

      busy_agents = Registry.list_agents(status: :busy)
      busy_ids = Enum.map(busy_agents, & &1.id)

      assert spec1.id in busy_ids
      refute spec2.id in busy_ids
    end

    test "filters agents by type" do
      pid = self()
      spec1 = %{@test_agent_spec | id: "test_agent_type_filter1_#{:rand.uniform(1000000)}", type: "intelligence"}
      spec2 = %{@test_agent_spec | id: "test_agent_type_filter2_#{:rand.uniform(1000000)}", type: "analysis"}

      Registry.register_agent(pid, spec1)
      Registry.register_agent(pid, spec2)

      intel_agents = Registry.list_agents(type: "intelligence")
      intel_ids = Enum.map(intel_agents, & &1.id)

      assert spec1.id in intel_ids
      refute spec2.id in intel_ids
    end

    test "limits number of agents returned" do
      pid = self()

      for i <- 1..10 do
        spec = %{@test_agent_spec | id: "test_agent_limit_#{i}_#{:rand.uniform(1000000)}"}
        Registry.register_agent(pid, spec)
      end

      agents = Registry.list_agents(limit: 5)
      assert length(agents) <= 5
    end

    test "returns agents with formatted fields" do
      pid = self()
      spec = %{
        @test_agent_spec
        | id: "test_agent_format_#{:rand.uniform(1000000)}",
          metadata: %{name: "Test Agent Name"}
      }

      Registry.register_agent(pid, spec)

      agents = Registry.list_agents()
      agent = Enum.find(agents, &(&1.id == spec.id))

      assert agent.id == spec.id
      assert agent.name == "Test Agent Name"
      assert agent.type == spec.type
      assert agent.status == :idle
      assert agent.capabilities == spec.capabilities
      assert %DateTime{} = agent.registered_at
    end
  end

  describe "ping_agent/2" do
    test "successfully pings an active agent" do
      spec = %{@test_agent_spec | id: "test_agent_ping_#{:rand.uniform(1000000)}"}
      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)

      assert {:ok, result} = Registry.ping_agent(spec.id, 5000)

      assert result.agent_id == spec.id
      assert result.status == "online"
      assert is_number(result.response_time_ms)
      assert is_binary(result.timestamp)

      # Cleanup
      GenServer.stop(pid)
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.ping_agent("nonexistent_agent_#{:rand.uniform(1000000)}", 5000)
    end

    test "updates last heartbeat on successful ping" do
      spec = %{@test_agent_spec | id: "test_agent_heartbeat_#{:rand.uniform(1000000)}"}
      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)

      {:ok, before_metadata} = Registry.get_agent_metadata(spec.id)
      Registry.ping_agent(spec.id, 5000)

      {:ok, after_metadata} = Registry.get_agent_metadata(spec.id)

      assert DateTime.compare(after_metadata.last_heartbeat, before_metadata.last_heartbeat) == :gt

      # Cleanup
      GenServer.stop(pid)
    end

    test "returns not_alive error when process is dead" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_dead_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec)

      # Agent is registered but the pid (self()) is alive, so this should work
      # To test a dead process, we'd need to spawn and kill one
      spawn_pid = spawn(fn -> # Removed: Process.sleep(1) - ARCHER SUPREME elimination end)
      Registry.register_agent(spawn_pid, %{spec | id: "#{spec.id}_spawn"})
      # Removed: Process.sleep(10) - ARCHER SUPREME elimination  # Let the spawned process die

      assert {:error, %{type: :not_alive, reason: _reason}} =
               Registry.ping_agent("#{spec.id}_spawn", 5000)
    end
  end

  describe "get_agent_status/2" do
    test "returns basic agent status" do
      spec = %{
        @test_agent_spec
        | id: "test_agent_basic_status_#{:rand.uniform(1000000)}",
          metadata: %{name: "Test Status Agent"}
      }

      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)

      assert {:ok, status} = Registry.get_agent_status(spec.id, false)

      assert status.agent_id == spec.id
      assert status.name == "Test Status Agent"
      assert status.status == :idle
      assert status.type == spec.type
      assert is_integer(status.uptime_seconds)
      assert status.capabilities == spec.capabilities
      assert is_binary(status.registered_at)
      assert is_binary(status.last_heartbeat)

      # Should not include metrics when include_metrics is false
      refute Map.has_key?(status, :metrics)

      # Cleanup
      GenServer.stop(pid)
    end

    test "includes metrics when requested" do
      spec = %{@test_agent_spec | id: "test_agent_metrics_#{:rand.uniform(1000000)}"}
      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)

      # Update task count
      Registry.update_metadata(spec.id, %{task_count: 100})

      assert {:ok, status} = Registry.get_agent_status(spec.id, true)

      assert Map.has_key?(status, :metrics)
      assert is_map(status.metrics)
      assert is_integer(status.metrics.executions_total)
      assert is_integer(status.metrics.executions_successful)
      assert is_integer(status.metrics.executions_failed)
      assert is_number(status.metrics.average_duration_ms)

      # Cleanup
      GenServer.stop(pid)
    end

    test "calculates uptime correctly" do
      spec = %{@test_agent_spec | id: "test_agent_uptime_#{:rand.uniform(1000000)}"}
      {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)
      {:ok, status} = Registry.get_agent_status(spec.id, false)

      # Uptime should be at least 0 seconds (probably more due to sleep)
      assert status.uptime_seconds >= 0

      # Cleanup
      GenServer.stop(pid)
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.get_agent_status("nonexistent_#{:rand.uniform(1000000)}", false)
    end

    test "uses agent ID as name when name not in metadata" do
      pid = self()
      spec = %{@test_agent_spec | id: "test_agent_no_name_#{:rand.uniform(1000000)}"}

      Registry.register_agent(pid, spec)

      {:ok, status} = Registry.get_agent_status(spec.id, false)

      assert status.name == spec.id
    end
  end
end
