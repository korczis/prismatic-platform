defmodule PrismaticAgents.SupremeCoordination.TacticalCommandIntegrationTest do
  use ExUnit.Case, async: false
  alias PrismaticAgents.Coordination.Orchestrator
  alias PrismaticAgents.Registry
  alias PrismaticAgents.Runtime.Agent
  alias PrismaticAgents.SupremeCoordination.TacticalCommand

  @moduletag :integration

  setup_all do
    # Start dependencies
    Application.ensure_all_started(:phoenix_pubsub)

    # Start PubSub if needed using Supervisor
    case Process.whereis(PrismaticAgents.PubSub) do
      nil ->
        {:ok, _} =
          Supervisor.start_link(
            [
              {Phoenix.PubSub, name: PrismaticAgents.PubSub}
            ],
            strategy: :one_for_one
          )

      _pid ->
        :ok
    end

    # Start Orchestrator if needed
    case GenServer.whereis(Orchestrator) do
      nil -> {:ok, _} = Orchestrator.start_link()
      _pid -> :ok
    end

    :ok
  end

  describe "Tactical Operation Execution (PLAT-2008)" do
    setup do
      # Start TacticalCommand GenServer
      {:ok, tactical_pid} = TacticalCommand.start_link()

      # Create test agents for tactical operations
      test_agents = [
        %{id: "tactical_qa_1", type: "qa", capabilities: ["qa_review", "testing"]},
        %{id: "tactical_elixir_1", type: "elixir", capabilities: ["elixir_core", "refactoring"]},
        %{id: "tactical_db_1", type: "database", capabilities: ["database_core", "migration"]}
      ]

      started_agents =
        Enum.map(test_agents, fn spec ->
          {:ok, pid} = Agent.start_link(spec)
          {spec.id, pid}
        end)

      on_exit(fn ->
        if Process.alive?(tactical_pid) do
          GenServer.stop(tactical_pid)
        end

        Enum.each(started_agents, fn {agent_id, pid} ->
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end

          Registry.unregister_agent(agent_id)
        end)
      end)

      {:ok, tactical_pid: tactical_pid, agents: started_agents}
    end

    test "executes tactical operation with agent coordination" do
      {:ok, operation} =
        TacticalCommand.execute_operation(%{
          operation_type: :code_fix,
          target: "compilation_warnings",
          agents: [:qa_review, :elixir_core],
          priority: :high
        })

      assert operation.status == :completed
      assert operation.operation_id =~ "op-"
      assert operation.type == :code_fix
      assert is_map(operation.results)
      assert is_list(operation.agents_deployed)
    end

    test "handles operation with no deployed agents gracefully" do
      {:ok, operation} =
        TacticalCommand.execute_operation(%{
          operation_type: :test_operation,
          target: "test_target",
          agents: [],
          priority: :normal
        })

      assert operation.status == :completed
      assert operation.results.success == true
      # Empty agents should still complete successfully
      assert operation.results.metrics.quality_score == 100
    end

    test "tracks operation metrics" do
      {:ok, operation} =
        TacticalCommand.execute_operation(%{
          operation_type: :performance_audit,
          target: "application",
          agents: [:qa_review],
          priority: :normal
        })

      assert is_integer(operation.results.metrics.duration_ms)
      assert operation.results.metrics.quality_score >= 0
      assert operation.results.metrics.quality_score <= 100
    end

    test "retrieves operation status" do
      {:ok, operation} =
        TacticalCommand.execute_operation(%{
          operation_type: :deployment,
          target: "staging",
          agents: [:elixir_core],
          priority: :high
        })

      {:ok, status} = TacticalCommand.get_operation_status(operation.operation_id)
      assert status.operation_id == operation.operation_id
      assert status.status == :completed
    end

    test "returns not_found for invalid operation_id" do
      assert {:error, :not_found} =
               TacticalCommand.get_operation_status("invalid-operation-id")
    end
  end

  describe "Emergency Response Coordination (PLAT-2008)" do
    setup do
      {:ok, tactical_pid} = TacticalCommand.start_link()

      # Create emergency response agents
      emergency_agents = [
        %{id: "emergency_qa", type: "qa", capabilities: ["qa_review"]},
        %{id: "emergency_security", type: "security", capabilities: ["security_audit"]}
      ]

      started_agents =
        Enum.map(emergency_agents, fn spec ->
          {:ok, pid} = Agent.start_link(spec)
          {spec.id, pid}
        end)

      on_exit(fn ->
        if Process.alive?(tactical_pid) do
          GenServer.stop(tactical_pid)
        end

        Enum.each(started_agents, fn {agent_id, pid} ->
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end

          Registry.unregister_agent(agent_id)
        end)
      end)

      {:ok, tactical_pid: tactical_pid}
    end

    test "responds to build failure emergency" do
      {:ok, response} =
        TacticalCommand.emergency_response(%{
          crisis_type: :build_failure,
          severity: :critical
        })

      assert response.status == :responding
      assert response.crisis_type == :build_failure
      assert response.severity == :critical
      assert is_integer(response.agents_deployed)
      assert is_list(response.deployed_agent_types)
      assert is_binary(response.eta)
    end

    test "responds to security breach emergency" do
      {:ok, response} =
        TacticalCommand.emergency_response(%{
          crisis_type: :security_breach,
          severity: :critical
        })

      assert response.status == :responding
      assert response.deployed_agent_types == [:security_audit, :network_security, :penetration_testing]
    end

    test "estimates response time based on severity" do
      {:ok, critical_response} =
        TacticalCommand.emergency_response(%{
          crisis_type: :build_failure,
          severity: :critical
        })

      {:ok, high_response} =
        TacticalCommand.emergency_response(%{
          crisis_type: :deployment_failure,
          severity: :high
        })

      assert critical_response.eta == "2 minutes"
      assert high_response.eta == "5 minutes"
    end
  end

  describe "Agent Deployment" do
    setup do
      {:ok, tactical_pid} = TacticalCommand.start_link()

      on_exit(fn ->
        if Process.alive?(tactical_pid) do
          GenServer.stop(tactical_pid)
        end
      end)

      {:ok, tactical_pid: tactical_pid}
    end

    test "deploys multiple agent types" do
      {:ok, deployed} =
        TacticalCommand.deploy_agents([:qa_review, :elixir_core, :security_audit], %{
          priority: :high
        })

      assert length(deployed) == 3
      assert Enum.all?(deployed, &is_binary/1)
    end

    test "deploys agents with unique identifiers" do
      {:ok, deployed1} = TacticalCommand.deploy_agents([:qa_review], %{priority: :normal})
      {:ok, deployed2} = TacticalCommand.deploy_agents([:qa_review], %{priority: :normal})

      assert deployed1 != deployed2
    end
  end

  describe "Operation Adjustment" do
    setup do
      {:ok, tactical_pid} = TacticalCommand.start_link()

      {:ok, operation} =
        TacticalCommand.execute_operation(%{
          operation_type: :test,
          target: "test",
          agents: [],
          priority: :normal
        })

      on_exit(fn ->
        if Process.alive?(tactical_pid) do
          GenServer.stop(tactical_pid)
        end
      end)

      {:ok, tactical_pid: tactical_pid, operation_id: operation.operation_id}
    end

    test "adjusts active operation", %{operation_id: operation_id} do
      assert :ok =
               TacticalCommand.adjust_operation(operation_id, %{
                 status: :adjusted,
                 custom_field: "test_value"
               })

      {:ok, adjusted} = TacticalCommand.get_operation_status(operation_id)
      assert adjusted.status == :adjusted
      assert adjusted.custom_field == "test_value"
    end

    test "returns error for nonexistent operation" do
      assert {:error, :not_found} =
               TacticalCommand.adjust_operation("invalid-id", %{status: :test})
    end
  end
end
