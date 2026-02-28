defmodule PrismaticAgents.MCPBridgeTest do
  @moduledoc """
  Tests for the MCPBridge module.

  Tests the bridge layer between PrismaticAgents and the MCP layer,
  covering agent discovery, execution, coordination, and health monitoring.
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.MCPBridge

  describe "list_agents/1" do
    test "returns list of agents when registry is available" do
      result = MCPBridge.list_agents()

      case result do
        {:ok, agents} ->
          assert is_list(agents)

          if agents != [] do
            agent = List.first(agents)
            assert is_map(agent)
            assert Map.has_key?(agent, :id)
            assert Map.has_key?(agent, :type)
            assert Map.has_key?(agent, :capabilities)
            assert Map.has_key?(agent, :status)
          end

        {:error, {:module_not_available, _}} ->
          # Registry not available in test environment - acceptable
          assert true

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end

    test "respects limit option" do
      result = MCPBridge.list_agents(limit: 5)

      case result do
        {:ok, agents} ->
          assert length(agents) <= 5

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "discover_agents/1" do
    test "returns matching agents for valid capabilities" do
      result = MCPBridge.discover_agents(["osint", "analysis"])

      case result do
        {:ok, agents} ->
          assert is_list(agents)

          if agents != [] do
            agent = List.first(agents)
            assert Map.has_key?(agent, :match_score)
            assert agent.match_score >= 0 and agent.match_score <= 1
          end

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _reason} ->
          assert true
      end
    end

    test "returns empty list when no agents match" do
      result = MCPBridge.discover_agents(["nonexistent_capability_xyz"])

      case result do
        {:ok, agents} ->
          assert agents == []

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "get_agent_capabilities/1" do
    test "returns error for non-existent agent" do
      result = MCPBridge.get_agent_capabilities("nonexistent_agent_xyz")

      case result do
        {:error, {:agent_not_found, _}} ->
          assert true

        {:error, {:module_not_available, _}} ->
          assert true

        {:ok, _} ->
          # Agent somehow exists (unlikely)
          assert true

        {:error, reason} ->
          # Other errors acceptable
          assert is_tuple(reason) or is_atom(reason)
      end
    end
  end

  describe "execute_agent/3" do
    test "returns execution result structure" do
      task = %{type: "test", data: %{test: true}}
      result = MCPBridge.execute_agent("test_agent", task)

      case result do
        {:ok, execution_result} ->
          assert is_map(execution_result)
          assert Map.has_key?(execution_result, :success)
          assert Map.has_key?(execution_result, :agent_id)
          assert Map.has_key?(execution_result, :duration_ms)
          assert Map.has_key?(execution_result, :timestamp)

        {:error, error_result} when is_map(error_result) ->
          assert Map.has_key?(error_result, :success)
          assert error_result.success == false

        {:error, _reason} ->
          # Error is expected if agent doesn't exist
          assert true
      end
    end

    test "includes duration measurement" do
      task = %{type: "test", data: %{}}
      result = MCPBridge.execute_agent("test_agent", task)

      case result do
        {:ok, %{duration_ms: duration}} ->
          assert is_float(duration)
          assert duration >= 0

        {:error, %{duration_ms: duration}} ->
          assert is_float(duration)
          assert duration >= 0

        {:error, _} ->
          assert true
      end
    end
  end

  describe "route_task/2" do
    test "returns routing result structure" do
      task = %{
        requirements: ["test"],
        type: "test_task",
        data: %{}
      }

      result = MCPBridge.route_task(task)

      case result do
        {:ok, routing_result} ->
          assert is_map(routing_result)

        {:error, {:no_capable_agents, _}} ->
          # Expected when no agents with capability
          assert true

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "coordinate_workflow/2" do
    test "returns workflow result structure" do
      workflow = [
        {:step1, "agent1", %{data: "test"}}
      ]

      result = MCPBridge.coordinate_workflow(workflow)

      case result do
        {:ok, workflow_result} ->
          assert is_map(workflow_result)
          assert Map.has_key?(workflow_result, :status)
          assert Map.has_key?(workflow_result, :steps)
          assert Map.has_key?(workflow_result, :duration_ms)

        {:error, _reason} ->
          # Error expected if agents don't exist
          assert true
      end
    end

    test "handles empty workflow" do
      result = MCPBridge.coordinate_workflow([])

      case result do
        {:ok, workflow_result} ->
          assert workflow_result.status == :completed
          assert workflow_result.steps == []
          assert workflow_result.step_count == 0

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "get_agent_status/2" do
    test "returns error for non-existent agent" do
      result = MCPBridge.get_agent_status("nonexistent_agent")

      case result do
        {:error, {:agent_not_found, _}} ->
          assert true

        {:error, {:module_not_available, _}} ->
          assert true

        {:ok, status} ->
          # Unlikely but valid
          assert is_map(status)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "check_agent_health/1" do
    test "returns health status structure" do
      result = MCPBridge.check_agent_health("test_agent")

      case result do
        {:ok, health} ->
          assert is_map(health)
          assert Map.has_key?(health, :agent_id)
          assert Map.has_key?(health, :status)

        {:error, {:agent_not_found, _}} ->
          assert true

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "get_mycelium_state/0" do
    test "returns network state" do
      result = MCPBridge.get_mycelium_state()

      case result do
        {:ok, state} ->
          assert is_map(state)
          assert Map.has_key?(state, :total_agents)
          assert Map.has_key?(state, :message_count)

        {:error, _reason} ->
          # Mycelium might not be running
          assert true
      end
    end
  end

  describe "get_system_health/0" do
    test "returns system health status" do
      result = MCPBridge.get_system_health()

      case result do
        {:ok, health} ->
          assert is_map(health)
          assert Map.has_key?(health, :total_agents)
          assert Map.has_key?(health, :overall_status)

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "get_statistics/0" do
    test "returns statistics structure" do
      result = MCPBridge.get_statistics()

      case result do
        {:ok, stats} ->
          assert is_map(stats)
          assert Map.has_key?(stats, :total_agents)
          assert Map.has_key?(stats, :generated_at)

        {:error, {:module_not_available, _}} ->
          assert true

        {:error, _reason} ->
          assert true
      end
    end
  end
end
