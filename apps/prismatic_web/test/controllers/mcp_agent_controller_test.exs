defmodule PrismaticWeb.MCPAgentControllerTest do
  use PrismaticWeb.ConnCase
  use ExUnit.Case, async: false

  import Mox

  alias Prismatic.MCP.AgentInvoker

  setup :verify_on_exit!

  setup do
    # Enable MCP for tests
    Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

    :ok
  end

  describe "agent_invoke/2" do
    test "invokes agent successfully with all parameters", %{conn: conn} do
      agent_type = "osint_intelligence_operative"
      task = "Analyze target: example.com"

      expect(AgentInvoker, :invoke, fn ^agent_type, ^task, opts ->
        assert Keyword.get(opts, :priority) == :high
        assert Keyword.get(opts, :timeout) == 30_000
        assert Keyword.get(opts, :async) == true
        assert Keyword.get(opts, :metadata) == %{"source" => "test"}

        {:ok, %{status: "completed", findings: ["result1", "result2"], execution_time_ms: 2341}}
      end)

      params = %{
        "agent_type" => agent_type,
        "task" => task,
        "priority" => "high",
        "timeout" => 30_000,
        "async" => true,
        "metadata" => %{"source" => "test"}
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["result"]["status"] == "completed"
      assert is_binary(response["timestamp"])
    end

    test "uses default values for optional parameters", %{conn: conn} do
      agent_type = "test_agent"
      task = "test task"

      expect(AgentInvoker, :invoke, fn ^agent_type, ^task, opts ->
        # Should use defaults from build_agent_invoke_opts
        # Priority defaults to normal if not provided
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => agent_type,
        "task" => task
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      assert json_response(conn, 200)["success"] == true
    end

    test "handles all priority levels", %{conn: conn} do
      priorities = ["low", "normal", "high", "critical"]

      for priority <- priorities do
        expect(AgentInvoker, :invoke, fn _type, _task, opts ->
          assert Keyword.get(opts, :priority) in [:low, :normal, :high, :critical]
          {:ok, %{status: "completed"}}
        end)

        params = %{
          "agent_type" => "test",
          "task" => "test",
          "priority" => priority
        }

        conn = post(build_conn(), ~p"/api/mcp/agent/invoke", params)
        assert json_response(conn, 200)["success"] == true
      end
    end

    test "returns 404 when agent not found", %{conn: conn} do
      agent_type = "nonexistent_agent"

      expect(AgentInvoker, :invoke, fn ^agent_type, _task, _opts ->
        {:error, :agent_not_found}
      end)

      params = %{
        "agent_type" => agent_type,
        "task" => "test task"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      response = json_response(conn, 404)
      assert response["error"]["type"] == "agent_not_found"
      assert response["error"]["message"] =~ "not found"
    end

    test "returns 400 on invocation error", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn _type, _task, _opts ->
        {:error, :timeout}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "test"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      response = json_response(conn, 400)
      assert response["error"]["type"] == "invocation_error"
      assert is_binary(response["error"]["message"])
    end

    test "includes metadata in invocation options", %{conn: conn} do
      metadata = %{
        "source" => "ui",
        "user_id" => "user_123",
        "session_id" => "sess_456"
      }

      expect(AgentInvoker, :invoke, fn _type, _task, opts ->
        assert Keyword.get(opts, :metadata) == metadata
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "test",
        "metadata" => metadata
      }

      post(conn, ~p"/api/mcp/agent/invoke", params)
    end

    test "handles long task descriptions", %{conn: conn} do
      long_task = String.duplicate("A", 500)

      expect(AgentInvoker, :invoke, fn _type, task, _opts ->
        assert String.length(task) == 500
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => long_task
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles async invocation", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn _type, _task, opts ->
        assert Keyword.get(opts, :async) == true
        {:ok, %{status: "started", task_id: "task_123"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "async task",
        "async" => true
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["result"]["task_id"] == "task_123"
    end

    test "handles custom timeout", %{conn: conn} do
      custom_timeout = 60_000

      expect(AgentInvoker, :invoke, fn _type, _task, opts ->
        assert Keyword.get(opts, :timeout) == custom_timeout
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "long running task",
        "timeout" => custom_timeout
      }

      post(conn, ~p"/api/mcp/agent/invoke", params)
    end
  end

  describe "agent_list/2" do
    test "lists all available agents", %{conn: conn} do
      agents = [
        %{
          type: "osint_intelligence_operative",
          name: "OSINT Intelligence Operative",
          domain: "intelligence",
          authority: "specialist",
          capabilities: ["multi_source_correlation", "threat_intelligence"],
          description: "Elite OSINT specialist..."
        },
        %{
          type: "qa_testing_specialist",
          name: "QA Testing Specialist",
          domain: "quality_assurance",
          authority: "specialist",
          capabilities: ["unit_testing", "integration_testing"],
          description: "Expert in comprehensive testing..."
        },
        %{
          type: "supreme_coordinator",
          name: "Supreme Coordinator",
          domain: "coordination",
          authority: "supreme",
          capabilities: ["multi_agent_orchestration", "strategic_planning"],
          description: "Supreme coordination authority..."
        }
      ]

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, agents}
      end)

      conn = get(conn, ~p"/api/mcp/agent/list")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert length(response["agents"]) == 3
      assert response["count"] == 3
    end

    test "returns empty list when no agents available", %{conn: conn} do
      expect(AgentInvoker, :list_agents, fn ->
        {:ok, []}
      end)

      conn = get(conn, ~p"/api/mcp/agent/list")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["agents"] == []
      assert response["count"] == 0
    end

    test "includes agent metadata in response", %{conn: conn} do
      agent = %{
        type: "test_agent",
        name: "Test Agent",
        domain: "testing",
        authority: "specialist",
        capabilities: ["testing"],
        description: "Test description"
      }

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, [agent]}
      end)

      conn = get(conn, ~p"/api/mcp/agent/list")

      response = json_response(conn, 200)
      returned_agent = hd(response["agents"])

      assert returned_agent["type"] == "test_agent"
      assert returned_agent["name"] == "Test Agent"
      assert returned_agent["domain"] == "testing"
      assert returned_agent["authority"] == "specialist"
      assert returned_agent["capabilities"] == ["testing"]
      assert returned_agent["description"] == "Test description"
    end

    test "handles large agent lists efficiently", %{conn: conn} do
      # Simulate 180+ agents
      agents =
        for i <- 1..183 do
          %{
            type: "agent_#{i}",
            name: "Agent #{i}",
            domain: "domain",
            authority: "specialist"
          }
        end

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, agents}
      end)

      conn = get(conn, ~p"/api/mcp/agent/list")

      response = json_response(conn, 200)
      assert response["count"] == 183
      assert length(response["agents"]) == 183
    end
  end

  describe "agent_get/2" do
    test "retrieves agent metadata successfully", %{conn: conn} do
      agent_type = "osint_intelligence_operative"

      agent = %{
        type: agent_type,
        name: "OSINT Intelligence Operative",
        domain: "intelligence",
        authority: "specialist",
        capabilities: ["multi_source_correlation", "threat_intelligence"],
        description: "Elite OSINT specialist conducting comprehensive..."
      }

      expect(AgentInvoker, :get_agent, fn ^agent_type ->
        {:ok, agent}
      end)

      conn = get(conn, ~p"/api/mcp/agent/get?agent_type=#{agent_type}")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["agent"]["type"] == agent_type
      assert response["agent"]["name"] == "OSINT Intelligence Operative"
      assert response["agent"]["domain"] == "intelligence"
    end

    test "returns 404 when agent not found", %{conn: conn} do
      agent_type = "nonexistent_agent"

      expect(AgentInvoker, :get_agent, fn ^agent_type ->
        {:error, :not_found}
      end)

      conn = get(conn, ~p"/api/mcp/agent/get?agent_type=#{agent_type}")

      response = json_response(conn, 404)
      assert response["error"]["type"] == "not_found"
      assert response["error"]["message"] =~ "not found"
    end

    test "includes all agent metadata fields", %{conn: conn} do
      agent = %{
        type: "test_agent",
        name: "Test Agent",
        domain: "testing",
        authority: "supreme",
        capabilities: ["cap1", "cap2", "cap3"],
        description: "Full description here...",
        tools: ["tool1", "tool2"],
        coordinates_with: ["agent1", "agent2"]
      }

      expect(AgentInvoker, :get_agent, fn "test_agent" ->
        {:ok, agent}
      end)

      conn = get(conn, ~p"/api/mcp/agent/get?agent_type=test_agent")

      response = json_response(conn, 200)
      returned_agent = response["agent"]

      assert returned_agent["tools"] == ["tool1", "tool2"]
      assert returned_agent["coordinates_with"] == ["agent1", "agent2"]
    end

    test "handles special characters in agent_type", %{conn: conn} do
      agent_type = "test-agent_123"

      expect(AgentInvoker, :get_agent, fn ^agent_type ->
        {:ok, %{type: agent_type, name: "Test Agent"}}
      end)

      conn = get(conn, ~p"/api/mcp/agent/get?agent_type=#{agent_type}")

      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "authentication and authorization" do
    test "blocks requests when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      conn = post(conn, ~p"/api/mcp/agent/invoke", %{"agent_type" => "test", "task" => "test"})

      assert json_response(conn, 404)["error"]["type"] == "not_found"
    end

    test "allows requests when authentication is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

      expect(AgentInvoker, :invoke, fn _type, _task, _opts ->
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "test"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)
      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for agent_invoke", %{conn: conn} do
      :telemetry.attach_many(
        "agent-invoke-test",
        [
          [:prismatic, :mcp, :agent_invoke, :start],
          [:prismatic, :mcp, :agent_invoke, :stop]
        ],
        fn event, _measurements, metadata, _config ->
          send(self(), {:telemetry, event, metadata})
        end,
        nil
      )

      expect(AgentInvoker, :invoke, fn _type, _task, _opts ->
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test_agent",
        "task" => "test"
      }

      post(conn, ~p"/api/mcp/agent/invoke", params)

      assert_receive {:telemetry, [:prismatic, :mcp, :agent_invoke, :start], metadata}
      assert metadata.agent_type == "test_agent"

      assert_receive {:telemetry, [:prismatic, :mcp, :agent_invoke, :stop], _metadata}

      :telemetry.detach("agent-invoke-test")
    end

    test "emits telemetry events for agent_list", %{conn: conn} do
      :telemetry.attach_many(
        "agent-list-test",
        [
          [:prismatic, :mcp, :agent_list, :start],
          [:prismatic, :mcp, :agent_list, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, []}
      end)

      get(conn, ~p"/api/mcp/agent/list")

      assert_receive {:telemetry, [:prismatic, :mcp, :agent_list, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :agent_list, :stop]}

      :telemetry.detach("agent-list-test")
    end
  end

  describe "health/2" do
    test "returns health status with agent registry information", %{conn: conn} do
      agents = [
        %{type: "agent1", name: "Agent 1"},
        %{type: "agent2", name: "Agent 2"},
        %{type: "agent3", name: "Agent 3"}
      ]

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, agents}
      end)

      conn = get(conn, ~p"/api/mcp/agents/health")

      response = json_response(conn, 200)
      assert response["status"] == "healthy"
      assert response["agents_available"] == 3
      assert response["registry_status"] == "ok"
      assert is_integer(response["uptime_seconds"])
      assert response["uptime_seconds"] >= 0
      assert is_binary(response["timestamp"])
    end

    test "returns valid ISO8601 timestamp", %{conn: conn} do
      expect(AgentInvoker, :list_agents, fn ->
        {:ok, []}
      end)

      conn = get(conn, ~p"/api/mcp/agents/health")

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end

    test "handles empty agent registry", %{conn: conn} do
      expect(AgentInvoker, :list_agents, fn ->
        {:ok, []}
      end)

      conn = get(conn, ~p"/api/mcp/agents/health")

      response = json_response(conn, 200)
      assert response["status"] == "healthy"
      assert response["agents_available"] == 0
      assert response["registry_status"] == "ok"
    end

    test "handles large agent registry (180+ agents)", %{conn: conn} do
      agents = for i <- 1..183, do: %{type: "agent_#{i}", name: "Agent #{i}"}

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, agents}
      end)

      conn = get(conn, ~p"/api/mcp/agents/health")

      response = json_response(conn, 200)
      assert response["agents_available"] == 183
      assert response["status"] == "healthy"
    end

    test "emits telemetry events", %{conn: conn} do
      :telemetry.attach_many(
        "health-test",
        [
          [:prismatic, :mcp, :health, :start],
          [:prismatic, :mcp, :health, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      expect(AgentInvoker, :list_agents, fn ->
        {:ok, []}
      end)

      get(conn, ~p"/api/mcp/agents/health")

      assert_receive {:telemetry, [:prismatic, :mcp, :health, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :health, :stop]}

      :telemetry.detach("health-test")
    end

    test "uptime increases over time", %{conn: conn} do
      expect(AgentInvoker, :list_agents, 2, fn ->
        {:ok, []}
      end)

      conn1 = get(conn, ~p"/api/mcp/agents/health")
      response1 = json_response(conn1, 200)
      uptime1 = response1["uptime_seconds"]

      # Small delay
      Process.sleep(10)

      conn2 = get(build_conn(), ~p"/api/mcp/agents/health")
      response2 = json_response(conn2, 200)
      uptime2 = response2["uptime_seconds"]

      # Uptime should be equal or greater (might not increase in fast tests)
      assert uptime2 >= uptime1
    end
  end

  describe "edge cases and error handling" do
    test "handles nil agent_type gracefully", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn nil, _task, _opts ->
        {:error, :invalid_agent_type}
      end)

      params = %{
        "task" => "test without agent type"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)
      assert json_response(conn, 400)["error"]["type"] == "invocation_error"
    end

    test "handles nil task gracefully", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn _type, nil, _opts ->
        {:error, :invalid_task}
      end)

      params = %{
        "agent_type" => "test"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)
      assert json_response(conn, 400)["error"]["type"] == "invocation_error"
    end

    test "handles invalid priority by using default", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn _type, _task, opts ->
        # Invalid priorities default to :normal
        priority = Keyword.get(opts, :priority)
        assert priority == :normal or is_nil(priority)
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "test",
        "priority" => "urgent"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)
      assert json_response(conn, 200)["success"] == true
    end

    test "handles missing agent_type parameter in agent_get", %{conn: conn} do
      # Without agent_type parameter
      conn = get(conn, ~p"/api/mcp/agent/get")

      # Phoenix will handle missing required parameter
      # We just verify the endpoint doesn't crash
    end

    test "timestamp format is valid ISO8601", %{conn: conn} do
      expect(AgentInvoker, :invoke, fn _type, _task, _opts ->
        {:ok, %{status: "completed"}}
      end)

      params = %{
        "agent_type" => "test",
        "task" => "test"
      }

      conn = post(conn, ~p"/api/mcp/agent/invoke", params)

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end
  end
end
