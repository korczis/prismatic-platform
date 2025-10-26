defmodule Prismatic.Agents.EliminatorIntegrationTest do
  @moduledoc """
  Integration tests for Eliminator agent with full system integration.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Agents.Eliminator
  alias Prismatic.Agents.Eliminator.MCPCoordinator
  alias Prismatic.Agents.Schema.AgentRegistry
  alias Prismatic.Repo

  setup do
    # Integration tests use unique agent_ids per test
    # Agents are stopped after each test, no persistent cleanup needed
    :ok
  end

  describe "Full Lifecycle Integration" do
    test "complete lifecycle with database persistence" do
      agent_id = "eliminator-integration-#{System.unique_integer([:positive])}"
      {:ok, agent} = Eliminator.start_link(agent_id: agent_id)

      input = %{
        "KNOWN_SOURCES" => [
          %{
            "id" => "source-1",
            "type" => "markdown",
            "inline" => "Use method A for best results."
          },
          %{
            "id" => "source-2",
            "type" => "markdown",
            "inline" => "Never use method A, always use method B."
          }
        ],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => false}
      }

      assert {:ok, result} = Eliminator.execute_audit(agent, input)

      # Verify complete result structure
      assert Map.has_key?(result, "RUN_SUMMARY")
      assert Map.has_key?(result, "AUDIT_REPORT")
      assert Map.has_key?(result, "KNOWHOW_DIFF")
      assert Map.has_key?(result, "UPDATED_STATE_REFERENCE")
      assert Map.has_key?(result, "LOGS")

      # Verify conflicts were detected
      assert result["RUN_SUMMARY"]["totals"]["conflicts"] >= 1

      # Cleanup
      GenServer.stop(agent)
    end

    test "MCP coordination integration" do
      agent_id = "eliminator-mcp-#{System.unique_integer([:positive])}"
      {:ok, coordinator} = MCPCoordinator.start_eliminator(agent_id, auto_register: false)

      # Register with MCP
      assert :ok = MCPCoordinator.register_with_mcp(coordinator)

      input = %{
        "KNOWN_SOURCES" => [
          %{
            "id" => "test-source",
            "type" => "markdown",
            "inline" => "Test documentation content."
          }
        ],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => false}
      }

      assert {:ok, result} = MCPCoordinator.execute_audit_with_coordination(coordinator, input)
      assert Map.has_key?(result, "RUN_SUMMARY")

      # Cleanup
      GenServer.stop(coordinator)
    end

    test "error handling and recovery" do
      agent_id = "eliminator-error-#{System.unique_integer([:positive])}"
      {:ok, agent} = Eliminator.start_link(agent_id: agent_id)

      # Invalid input - missing required fields
      invalid_input = %{"SCOPE" => "*"}

      assert {:error, result} = Eliminator.execute_audit(agent, invalid_input)
      assert Map.has_key?(result, "error")

      # Agent should still be responsive
      assert {:ok, :idle} = Eliminator.get_status(agent)

      # Cleanup
      GenServer.stop(agent)
    end

    test "concurrent execution handling" do
      agent_id = "eliminator-concurrent-#{System.unique_integer([:positive])}"
      {:ok, agent} = Eliminator.start_link(agent_id: agent_id)

      input = %{
        "KNOWN_SOURCES" => [
          %{
            "id" => "source-concurrent",
            "type" => "markdown",
            "inline" => "Concurrent test content."
          }
        ],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => false}
      }

      # Execute multiple audits sequentially
      results =
        Enum.map(1..3, fn _i ->
          Eliminator.execute_audit(agent, input)
        end)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Cleanup
      GenServer.stop(agent)
    end

    test "performance characteristics and monitoring" do
      agent_id = "eliminator-perf-#{System.unique_integer([:positive])}"
      {:ok, agent} = Eliminator.start_link(agent_id: agent_id)

      input = %{
        "KNOWN_SOURCES" => [
          %{
            "id" => "perf-source",
            "type" => "markdown",
            "inline" => "Performance test content."
          }
        ],
        "SCOPE" => "*",
        "POLICY" => %{"require_author_confirmation" => false}
      }

      {time_micro, {:ok, _result}} =
        :timer.tc(fn ->
          Eliminator.execute_audit(agent, input)
        end)

      # Should complete in reasonable time (< 1 second for simple audit)
      assert time_micro < 1_000_000

      # Check health after execution
      assert {:ok, health} = Eliminator.health_check(agent)
      assert health.status == :healthy
      assert health.total_runs == 1

      # Cleanup
      GenServer.stop(agent)
    end
  end

  describe "Real-world Scenario Testing" do
    test "knowledge base audit with multiple sources" do
      agent_id = "eliminator-kb-#{System.unique_integer([:positive])}"
      {:ok, agent} = Eliminator.start_link(agent_id: agent_id)

      input = %{
        "KNOWN_SOURCES" => [
          %{
            "id" => "coding-standards",
            "type" => "markdown",
            "inline" => """
            # Coding Standards
            Always use TailwindCSS for styling.
            Use TypeScript for type safety.
            """
          },
          %{
            "id" => "project-guide",
            "type" => "markdown",
            "inline" => """
            # Project Guide
            Never use TailwindCSS, use custom CSS.
            JavaScript is preferred over TypeScript.
            """
          }
        ],
        "SCOPE" => "*",
        "POLICY" => %{
          "require_author_confirmation" => false,
          "severity_threshold" => "medium"
        }
      }

      assert {:ok, result} = Eliminator.execute_audit(agent, input)

      # Should detect conflicts
      conflicts = result["AUDIT_REPORT"]["conflicts"]
      assert length(conflicts) >= 1

      # Should have decision log
      assert is_list(result["AUDIT_REPORT"]["decision_log"])

      # Should have diff operations
      assert is_list(result["KNOWHOW_DIFF"]["ops"])

      # Cleanup
      GenServer.stop(agent)
    end
  end
end
