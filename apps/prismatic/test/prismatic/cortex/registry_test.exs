defmodule Prismatic.Cortex.RegistryTest do
  @moduledoc """
  Tests for the Cortex Registry module.
  """
  use ExUnit.Case
  doctest Prismatic.Cortex.Registry

  alias Prismatic.Cortex.Registry
  alias Prismatic.Cortex.Types.AgentMeta

  setup do
    # Start a new registry for each test
    {:ok, pid} = Registry.start_link(name: nil)
    {:ok, registry: pid}
  end

  describe "start_link/1" do
    test "starts the registry process" do
      assert {:ok, pid} = Registry.start_link()
      assert Process.alive?(pid)
    end

    test "initializes with core agents" do
      {:ok, _pid} = Registry.start_link(name: :test_registry)
      agents = GenServer.call(:test_registry, :all, 5_000)

      agent_ids = Enum.map(agents, & &1.id)
      assert :decider in agent_ids
      assert :executor in agent_ids
      assert :observer in agent_ids
    end
  end

  describe "all/0" do
    test "returns all registered agents", %{registry: _registry} do
      agents = Registry.all()

      assert is_list(agents)
      assert length(agents) >= 3
      assert Enum.all?(agents, &match?(%AgentMeta{}, &1))
    end

    test "returns agents sorted by ID", %{registry: _registry} do
      agents = Registry.all()
      ids = Enum.map(agents, & &1.id)
      assert ids == Enum.sort(ids)
    end
  end

  describe "get/1" do
    test "retrieves an existing agent", %{registry: _registry} do
      assert {:ok, agent} = Registry.get(:decider)
      assert agent.id == :decider
      assert agent.name == "Cognitive Decider"
    end

    test "returns error for non-existent agent", %{registry: _registry} do
      assert {:error, :not_found} = Registry.get(:non_existent)
    end
  end

  describe "register/2" do
    test "registers a new agent", %{registry: _registry} do
      agent = AgentMeta.new(:test_agent, "Test Agent", status: :running)
      assert :ok = Registry.register(:test_agent, agent)

      assert {:ok, retrieved} = Registry.get(:test_agent)
      assert retrieved.id == :test_agent
      assert retrieved.name == "Test Agent"
      assert retrieved.status == :running
    end

    test "updates an existing agent", %{registry: _registry} do
      # Register initial agent
      agent1 = AgentMeta.new(:test_agent, "Test Agent", status: :idle)
      assert :ok = Registry.register(:test_agent, agent1)

      # Update with new data
      agent2 = AgentMeta.new(:test_agent, "Updated Agent", status: :running)
      assert :ok = Registry.register(:test_agent, agent2)

      assert {:ok, retrieved} = Registry.get(:test_agent)
      assert retrieved.name == "Updated Agent"
      assert retrieved.status == :running
    end
  end

  describe "update_status/2" do
    test "updates the status of an existing agent", %{registry: _registry} do
      assert :ok = Registry.update_status(:decider, :running)
      assert {:ok, agent} = Registry.get(:decider)
      assert agent.status == :running

      assert :ok = Registry.update_status(:decider, :failed)
      assert {:ok, agent} = Registry.get(:decider)
      assert agent.status == :failed
    end

    test "returns error for non-existent agent", %{registry: _registry} do
      assert {:error, :not_found} = Registry.update_status(:non_existent, :running)
    end

    test "only accepts valid status values", %{registry: _registry} do
      assert_raise FunctionClauseError, fn ->
        Registry.update_status(:decider, :invalid_status)
      end
    end
  end

  describe "update_last_action/2" do
    test "updates the last action timestamp", %{registry: _registry} do
      timestamp = DateTime.utc_now()
      assert :ok = Registry.update_last_action(:decider, timestamp)

      assert {:ok, agent} = Registry.get(:decider)
      assert agent.last_action == timestamp
    end

    test "returns error for non-existent agent", %{registry: _registry} do
      assert {:error, :not_found} =
               Registry.update_last_action(:non_existent, DateTime.utc_now())
    end
  end

  describe "unregister/1" do
    test "removes an agent from the registry", %{registry: _registry} do
      # Register a test agent
      agent = AgentMeta.new(:test_agent, "Test Agent")
      assert :ok = Registry.register(:test_agent, agent)
      assert {:ok, _} = Registry.get(:test_agent)

      # Unregister it
      assert :ok = Registry.unregister(:test_agent)
      assert {:error, :not_found} = Registry.get(:test_agent)
    end

    test "returns ok even for non-existent agent", %{registry: _registry} do
      assert :ok = Registry.unregister(:non_existent)
    end
  end

  describe "stats/0" do
    test "returns registry statistics", %{registry: _registry} do
      stats = Registry.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total)
      assert Map.has_key?(stats, :running)
      assert Map.has_key?(stats, :idle)
      assert Map.has_key?(stats, :failed)
      assert stats.total >= 3
    end

    test "stats update when agents are modified", %{registry: _registry} do
      initial_stats = Registry.stats()

      # Add a new agent
      agent = AgentMeta.new(:test_agent, "Test Agent", status: :running)
      Registry.register(:test_agent, agent)

      new_stats = Registry.stats()
      assert new_stats.total == initial_stats.total + 1
      assert new_stats.running == initial_stats.running + 1

      # Update status
      Registry.update_status(:test_agent, :failed)
      updated_stats = Registry.stats()
      assert updated_stats.failed == initial_stats.failed + 1
      assert updated_stats.running == initial_stats.running
    end
  end

  describe "concurrent operations" do
    test "handles concurrent reads and writes safely", %{registry: _registry} do
      # Spawn multiple processes that read and write
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            case rem(i, 3) do
              0 ->
                # Register new agent
                agent = AgentMeta.new(:"agent_#{i}", "Agent #{i}")
                Registry.register(:"agent_#{i}", agent)

              1 ->
                # Update status
                Registry.update_status(:decider, Enum.random([:running, :idle, :failed]))

              2 ->
                # Read all agents
                Registry.all()
            end
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(tasks)
      assert length(results) == 100

      # Verify registry is still consistent
      all_agents = Registry.all()
      assert is_list(all_agents)
      stats = Registry.stats()
      assert stats.total == length(all_agents)
    end
  end

  describe "telemetry events" do
    @tag :telemetry
    test "emits telemetry events on operations", %{registry: _registry} do
      # Set up telemetry handler
      ref = make_ref()
      self_pid = self()

      handler = fn _event_name, measurements, metadata, _config ->
        send(self_pid, {:telemetry, ref, measurements, metadata})
      end

      :telemetry.attach(
        "test-handler-#{ref}",
        [:cortex, :registry, :agent_registered],
        handler,
        nil
      )

      # Register an agent
      agent = AgentMeta.new(:telemetry_test, "Telemetry Test")
      Registry.register(:telemetry_test, agent)

      # Assert telemetry event was received
      assert_receive {:telemetry, ^ref, _measurements, metadata}, 1000
      assert metadata.agent_id == :telemetry_test
      assert metadata.agent_name == "Telemetry Test"

      # Clean up
      :telemetry.detach("test-handler-#{ref}")
    end
  end
end
