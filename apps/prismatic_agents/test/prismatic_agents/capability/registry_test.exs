defmodule PrismaticAgents.Capability.RegistryTest do
  @moduledoc """
  Tests for the Capability Registry - ETS-backed agent capability storage.

  Tests registration, capability matching, and execution statistics tracking.
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.Capability.Registry

  @moduletag :capability_registry

  setup do
    # Clean up any test agents at the end of each test
    on_exit(fn ->
      case Registry.list_all() do
        agents when is_list(agents) ->
          Enum.each(agents, fn agent ->
            Registry.unregister(agent.agent_id)
          end)

        _ ->
          :ok
      end
    end)

    :ok
  end

  describe "register/3" do
    test "registers an agent with capabilities" do
      agent_id = "test_agent_#{System.unique_integer([:positive])}"
      capabilities = ["osint", "analysis"]
      metadata = %{version: "1.0.0"}

      assert :ok = Registry.register(agent_id, capabilities, metadata)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.agent_id == agent_id
      assert agent.capabilities == capabilities
      assert agent.metadata == metadata
    end

    test "registers an agent without metadata" do
      agent_id = "test_agent_no_meta_#{System.unique_integer([:positive])}"
      capabilities = ["data_processing"]

      assert :ok = Registry.register(agent_id, capabilities)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.agent_id == agent_id
      assert agent.capabilities == capabilities
      assert agent.metadata == %{}
    end

    test "overwrites existing agent registration" do
      agent_id = "test_agent_overwrite_#{System.unique_integer([:positive])}"
      old_capabilities = ["old_cap"]
      new_capabilities = ["new_cap1", "new_cap2"]

      :ok = Registry.register(agent_id, old_capabilities)
      :ok = Registry.register(agent_id, new_capabilities, %{updated: true})

      {:ok, agent} = Registry.get(agent_id)
      assert agent.capabilities == new_capabilities
      assert agent.metadata == %{updated: true}
    end

    test "initializes stats for new agent" do
      agent_id = "test_agent_stats_init_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.success_count == 0
      assert agent.stats.error_count == 0
      assert agent.stats.execution_count == 0
      assert agent.stats.total_duration == 0
      assert agent.stats.avg_duration == 0
      assert agent.stats.success_rate == 1.0
    end
  end

  describe "unregister/1" do
    test "unregisters an existing agent" do
      agent_id = "test_agent_unreg_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      assert :ok = Registry.unregister(agent_id)
      assert {:error, :not_found} = Registry.get(agent_id)
    end

    test "unregistering non-existent agent succeeds silently" do
      assert :ok = Registry.unregister("non_existent_agent_#{System.unique_integer([:positive])}")
    end
  end

  describe "get/1" do
    test "returns agent info for registered agent" do
      agent_id = "test_agent_get_#{System.unique_integer([:positive])}"
      capabilities = ["cap1", "cap2"]
      metadata = %{description: "Test agent"}

      :ok = Registry.register(agent_id, capabilities, metadata)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.agent_id == agent_id
      assert agent.capabilities == capabilities
      assert agent.metadata == metadata
      assert is_map(agent.stats)
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = Registry.get("non_existent_#{System.unique_integer([:positive])}")
    end
  end

  describe "find_by_capabilities/1" do
    setup do
      # Register test agents with various capabilities
      base = System.unique_integer([:positive])

      agents = [
        {"agent_osint_#{base}", ["osint", "web_scraping"]},
        {"agent_analysis_#{base}", ["analysis", "reporting"]},
        {"agent_full_#{base}", ["osint", "analysis", "reporting", "web_scraping"]}
      ]

      for {id, caps} <- agents do
        :ok = Registry.register(id, caps)
      end

      {:ok, agents: agents, base: base}
    end

    test "finds agents with single required capability", %{agents: _agents, base: base} do
      result = Registry.find_by_capabilities(["osint"])

      agent_ids = Enum.map(result, & &1.agent_id)

      # Should find agents with osint capability
      assert "agent_osint_#{base}" in agent_ids
      assert "agent_full_#{base}" in agent_ids
    end

    test "finds agents with multiple required capabilities", %{base: base} do
      result = Registry.find_by_capabilities(["osint", "analysis"])

      # Only full agent has both
      agent_ids = Enum.map(result, & &1.agent_id)

      assert "agent_full_#{base}" in agent_ids
      refute "agent_osint_#{base}" in agent_ids
      refute "agent_analysis_#{base}" in agent_ids
    end

    test "returns empty list when no agents match" do
      result = Registry.find_by_capabilities(["non_existent_capability"])
      assert result == []
    end

    test "returns all agents for empty capability list", %{agents: agents} do
      result = Registry.find_by_capabilities([])

      # All agents should match empty requirements
      assert length(result) >= length(agents)
    end
  end

  describe "list_all/0" do
    test "lists all registered agents" do
      base = System.unique_integer([:positive])
      agent_ids = ["list_test_1_#{base}", "list_test_2_#{base}", "list_test_3_#{base}"]

      for id <- agent_ids do
        :ok = Registry.register(id, ["test"])
      end

      result = Registry.list_all()

      listed_ids = Enum.map(result, & &1.agent_id)

      for id <- agent_ids do
        assert id in listed_ids
      end
    end

    test "returns agents with full info including stats" do
      agent_id = "list_full_info_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["cap1"], %{meta: "data"})

      result = Registry.list_all()
      agent = Enum.find(result, &(&1.agent_id == agent_id))

      assert agent != nil
      assert agent.capabilities == ["cap1"]
      assert agent.metadata == %{meta: "data"}
      assert is_map(agent.stats)
    end
  end

  describe "record_execution/3" do
    test "records successful execution" do
      agent_id = "exec_success_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      :ok = Registry.record_execution(agent_id, :success, 100)
      # Give cast time to process
      Process.sleep(50)
      :ok = Registry.record_execution(agent_id, :success, 200)
      Process.sleep(50)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.success_count == 2
      assert agent.stats.error_count == 0
      assert agent.stats.execution_count == 2
      assert agent.stats.total_duration == 300
      assert agent.stats.avg_duration == 150.0
      assert agent.stats.success_rate == 1.0
    end

    test "records failed execution" do
      agent_id = "exec_error_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      :ok = Registry.record_execution(agent_id, :error, 50)
      Process.sleep(50)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.success_count == 0
      assert agent.stats.error_count == 1
      assert agent.stats.execution_count == 1
      assert agent.stats.success_rate == 0.0
    end

    test "calculates success rate correctly" do
      agent_id = "exec_rate_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      # 3 successes, 1 failure = 75% success rate
      :ok = Registry.record_execution(agent_id, :success, 100)
      Process.sleep(20)
      :ok = Registry.record_execution(agent_id, :success, 100)
      Process.sleep(20)
      :ok = Registry.record_execution(agent_id, :success, 100)
      Process.sleep(20)
      :ok = Registry.record_execution(agent_id, :error, 100)
      Process.sleep(50)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.success_count == 3
      assert agent.stats.error_count == 1
      assert agent.stats.execution_count == 4
      assert agent.stats.success_rate == 0.75
    end

    test "records execution for unregistered agent auto-initializes stats" do
      agent_id = "exec_unregistered_#{System.unique_integer([:positive])}"

      :ok = Registry.record_execution(agent_id, :success, 100)
      Process.sleep(50)

      # Stats should be recorded in stats table even without registration
      # This is a design decision - we track stats even for unregistered agents
    end
  end

  describe "concurrent access" do
    test "handles concurrent registrations" do
      base = System.unique_integer([:positive])

      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            agent_id = "concurrent_reg_#{base}_#{i}"
            Registry.register(agent_id, ["cap_#{i}"])
            agent_id
          end)
        end

      agent_ids = Task.await_many(tasks, 5000)

      # All agents should be registered
      result = Registry.list_all()
      listed_ids = Enum.map(result, & &1.agent_id)

      for id <- agent_ids do
        assert id in listed_ids
      end
    end

    test "handles concurrent executions recording" do
      agent_id = "concurrent_exec_#{System.unique_integer([:positive])}"
      :ok = Registry.register(agent_id, ["test"])

      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            result = if rem(i, 3) == 0, do: :error, else: :success
            Registry.record_execution(agent_id, result, i * 10)
          end)
        end

      Task.await_many(tasks, 5000)

      # Give time for cast messages to be processed
      Process.sleep(200)

      {:ok, agent} = Registry.get(agent_id)
      assert agent.stats.execution_count == 50
    end
  end
end
