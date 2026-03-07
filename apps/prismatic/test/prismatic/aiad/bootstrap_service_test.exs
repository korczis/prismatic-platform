defmodule Prismatic.AIAD.BootstrapServiceTest do
  use ExUnit.Case, async: false

  alias Prismatic.AIAD.BootstrapService

  @test_base_path Path.expand("../../support/aiad_fixtures", __DIR__)

  setup do
    # Create test fixture directories
    agents_dir = Path.join(@test_base_path, ".aiad/agents")
    commands_dir = Path.join(@test_base_path, ".aiad/commands")
    policies_dir = Path.join(@test_base_path, ".aiad/policies")

    File.mkdir_p!(agents_dir)
    File.mkdir_p!(commands_dir)
    File.mkdir_p!(policies_dir)

    # Create test agent file
    File.write!(Path.join(agents_dir, "test-agent.agent.md"), """
    # Test Agent

    A test agent for unit testing.

    ## Purpose

    This agent is used for testing the bootstrap service.

    ## Usage

    Use this agent in tests.
    """)

    # Create test command file
    File.write!(Path.join(commands_dir, "test-cmd.cmd.md"), """
    # Test Command

    A test command for unit testing.

    ## Usage

    Run this command in tests.
    """)

    # Create test policy file
    File.write!(Path.join(policies_dir, "test-policy.policy.md"), """
    # Test Policy

    A test policy for unit testing.

    ## Rules

    1. Always pass tests.
    """)

    on_exit(fn ->
      File.rm_rf!(@test_base_path)

      # Stop the service if running under test name
      if pid = Process.whereis(BootstrapService) do
        GenServer.stop(pid, :normal, 1000)
      end

      # Clean up ETS tables
      for table <- [:aiad_agents, :aiad_commands, :aiad_policies] do
        try do
          :ets.delete(table)
        rescue
          ArgumentError -> :ok
        end
      end
    end)

    {:ok, base_path: @test_base_path}
  end

  describe "start_link/1" do
    test "starts the bootstrap service", %{base_path: base_path} do
      assert {:ok, pid} = BootstrapService.start_link(base_path: base_path)
      assert Process.alive?(pid)

      # Give time for async loading
      Process.sleep(100)

      assert BootstrapService.ready?()
    end
  end

  describe "health/0" do
    test "returns health status after loading", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      health = BootstrapService.health()

      assert health.status == :healthy
      assert health.ready == true
      assert health.agents == 1
      assert health.commands == 1
      assert health.policies == 1
      assert is_integer(health.load_duration_ms)
    end
  end

  describe "get_agent/1" do
    test "returns agent by ID", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      assert {:ok, agent} = BootstrapService.get_agent("test-agent")
      assert agent.id == "test-agent"
      assert agent.name == "Test Agent"
      assert agent.type == :agents
    end

    test "returns error for unknown agent", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      assert {:error, :not_found} = BootstrapService.get_agent("nonexistent")
    end
  end

  describe "list_agents/0" do
    test "lists all loaded agents", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      agents = BootstrapService.list_agents()
      assert length(agents) == 1
      assert hd(agents).id == "test-agent"
    end
  end

  describe "search_agents/1" do
    test "finds agents by capability keyword", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      results = BootstrapService.search_agents(capability: "test")
      assert length(results) == 1

      results = BootstrapService.search_agents(capability: "nonexistent")
      assert results == []
    end
  end

  describe "get_command/1" do
    test "returns command by name", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      assert {:ok, cmd} = BootstrapService.get_command("test-cmd")
      assert cmd.id == "test-cmd"
      assert cmd.type == :commands
    end
  end

  describe "get_policy/1" do
    test "returns policy by name", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      assert {:ok, policy} = BootstrapService.get_policy("test-policy")
      assert policy.id == "test-policy"
      assert policy.type == :policies
    end
  end

  describe "reload/0" do
    test "reloads all entities", %{base_path: base_path} do
      {:ok, _pid} = BootstrapService.start_link(base_path: base_path)
      Process.sleep(100)

      assert BootstrapService.health().agents == 1

      # Add another agent
      agents_dir = Path.join(base_path, ".aiad/agents")

      File.write!(Path.join(agents_dir, "new-agent.agent.md"), """
      # New Agent

      Another test agent.

      ## Purpose

      Testing reload.
      """)

      BootstrapService.reload()
      Process.sleep(200)

      assert BootstrapService.health().agents == 2
    end
  end

  describe "ready?/0" do
    test "returns false when service not started" do
      refute BootstrapService.ready?()
    end
  end
end
