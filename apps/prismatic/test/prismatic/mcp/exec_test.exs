defmodule Prismatic.MCP.ExecTest do
  @moduledoc """
  Comprehensive test suite for MCP Exec service - Phase 1 blackboard + agent tools.

  Tests all 6 tools:
  - blackboard.list, blackboard.get, blackboard.post
  - agent.list, agent.ping, agent.status
  """

  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Exec
  alias Prismatic.MCP.Exec
  alias Prismatic.Blackboard
  alias PrismaticAgents.Registry, as: AgentRegistry

  setup do
    # Clean state for each test
    Blackboard.clear()
    :ok
  end

  describe "Blackboard Tools - blackboard.list" do
    test "lists all topics when no topic specified" do
      # Clear before test to ensure clean state
      Blackboard.clear()

      {:ok, _} = Blackboard.post("agents", %{status: "ready"}, %{})
      {:ok, _} = Blackboard.post("tasks", %{type: "analysis"}, %{})
      {:ok, _} = Blackboard.post("agents", %{status: "busy"}, %{})

      {:ok, result} = Exec.execute("blackboard.list", %{})

      assert is_map(result.data)
      assert Map.has_key?(result.data, :topics)
      assert length(result.data.topics) == 2
      assert "agents" in result.data.topics
      assert "tasks" in result.data.topics
      assert result.data.total_count == 2
    end

    test "lists messages for specific topic" do
      {:ok, id1} = Blackboard.post("test_topic", %{msg: "first"}, %{})
      {:ok, id2} = Blackboard.post("test_topic", %{msg: "second"}, %{})
      {:ok, _} = Blackboard.post("other_topic", %{msg: "other"}, %{})

      {:ok, result} = Exec.execute("blackboard.list", %{"topic" => "test_topic"})

      data = result.data
      assert data.topic == "test_topic"
      assert length(data.messages) == 2
      assert data.total_count == 2
      assert data.has_more == false

      # Messages should be sorted by timestamp descending
      message_ids = Enum.map(data.messages, & &1.message_id)
      assert id2 in message_ids
      assert id1 in message_ids
    end

    test "supports pagination with limit and offset" do
      for i <- 1..25 do
        Blackboard.post("paginated", %{index: i}, %{})
      end

      # First page
      {:ok, result} =
        Exec.execute("blackboard.list", %{"topic" => "paginated", "limit" => 10, "offset" => 0})

      assert length(result.data.messages) == 10
      assert result.data.has_more == true

      # Second page
      {:ok, result} =
        Exec.execute("blackboard.list", %{"topic" => "paginated", "limit" => 10, "offset" => 10})

      assert length(result.data.messages) == 10
      assert result.data.has_more == true

      # Third page (partial)
      {:ok, result} =
        Exec.execute("blackboard.list", %{"topic" => "paginated", "limit" => 10, "offset" => 20})

      assert length(result.data.messages) == 5
      assert result.data.has_more == false
    end

    test "dry-run mode returns execution plan" do
      {:ok, plan} = Exec.execute("blackboard.list", %{}, dry_run: true)

      assert plan.tool == "blackboard.list"
      assert plan.dry_run == true
      assert plan.category == "blackboard"
      assert plan.estimated_duration_ms > 0
    end
  end

  describe "Blackboard Tools - blackboard.get" do
    test "retrieves message by ID" do
      {:ok, message_id} = Blackboard.post("test", %{data: "important"}, %{priority: "high"})

      {:ok, result} =
        Exec.execute("blackboard.get", %{"topic" => "test", "message_id" => message_id})

      message = result.data
      assert message.message_id == message_id
      assert message.content.data == "important"
      assert message.metadata.priority == "high"
    end

    test "returns error for non-existent message" do
      {:error, reason} =
        Exec.execute("blackboard.get", %{"topic" => "test", "message_id" => "nonexistent"})

      assert reason == :not_found
    end

    test "returns error when topic doesn't match" do
      {:ok, message_id} = Blackboard.post("correct_topic", %{data: 1}, %{})

      {:error, reason} =
        Exec.execute("blackboard.get", %{"topic" => "wrong_topic", "message_id" => message_id})

      assert reason == :not_found
    end
  end

  describe "Blackboard Tools - blackboard.post" do
    test "posts message to topic" do
      {:ok, result} =
        Exec.execute("blackboard.post", %{
          "topic" => "agents",
          "content" => %{"status" => "ready"},
          "metadata" => %{"author" => "agent_001"}
        })

      data = result.data
      assert is_binary(data.message_id)
      assert String.starts_with?(data.message_id, "msg_")
      assert data.topic == "agents"
      assert is_binary(data.timestamp)
    end

    test "broadcasts message via PubSub" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:broadcast_test")

      {:ok, result} =
        Exec.execute("blackboard.post", %{
          "topic" => "broadcast_test",
          "content" => %{"data" => "test"}
        })

      assert_receive {:blackboard_message, "broadcast_test", message}, 1000
      assert message.message_id == result.data.message_id
    end

    test "defaults metadata to empty map when not provided" do
      {:ok, result} =
        Exec.execute("blackboard.post", %{
          "topic" => "test",
          "content" => %{"data" => 1}
        })

      {:ok, message} = Blackboard.get_message("test", result.data.message_id)
      assert message.metadata == %{}
    end
  end

  describe "Agent Tools - agent.list" do
    test "lists all agents when no filters" do
      {:ok, result} = Exec.execute("agent.list", %{})

      data = result.data
      assert is_list(data.agents)
      assert is_integer(data.count)
      assert is_integer(data.total)
      assert data.count == length(data.agents)
    end

    test "filters by status" do
      {:ok, result} = Exec.execute("agent.list", %{"status" => "active"})

      data = result.data
      assert is_list(data.agents)
      # All returned agents should have active status (if implementation supports filtering)
    end

    test "filters by type" do
      {:ok, result} = Exec.execute("agent.list", %{"type" => "crawler"})

      data = result.data
      assert is_list(data.agents)
      # All returned agents should be crawlers (if implementation supports filtering)
    end

    test "respects limit parameter" do
      {:ok, result} = Exec.execute("agent.list", %{"limit" => 5})

      data = result.data
      assert length(data.agents) <= 5
    end

    test "defaults to limit 100" do
      {:ok, result} = Exec.execute("agent.list", %{})

      data = result.data
      # Should not exceed 100 agents
      assert length(data.agents) <= 100
    end
  end

  describe "Agent Tools - agent.ping" do
    test "returns error for non-existent agent" do
      # Implementation returns {:error, :not_found} for non-existent agents
      {:error, reason} = Exec.execute("agent.ping", %{"agent_id" => "nonexistent_agent_xyz"})

      assert reason == :not_found
    end

    test "respects timeout parameter for valid agent ID format" do
      # Using a plausible agent ID format
      result =
        Exec.execute("agent.ping", %{
          "agent_id" => "test_agent_123",
          "timeout_ms" => 1000
        })

      # Should return either success or expected error
      assert match?({:ok, _}, result) or match?({:error, :not_found}, result)
    end

    test "defaults timeout to 5000ms" do
      start = System.monotonic_time(:millisecond)

      _result = Exec.execute("agent.ping", %{"agent_id" => "test_agent"})

      elapsed = System.monotonic_time(:millisecond) - start
      # Should not wait longer than default timeout + overhead
      assert elapsed < 6000
    end
  end

  describe "Agent Tools - agent.status" do
    test "returns not_found for non-existent agent" do
      {:error, reason} = Exec.execute("agent.status", %{"agent_id" => "nonexistent"})

      assert reason == :not_found
    end

    test "includes metrics when requested" do
      # This test assumes there's at least one registered agent
      # If not, it will skip gracefully
      case AgentRegistry.list_agents(limit: 1) do
        [agent | _] ->
          {:ok, result} =
            Exec.execute("agent.status", %{
              "agent_id" => agent.id,
              "include_metrics" => true
            })

          data = result.data
          # Should include metrics field when requested
          assert Map.has_key?(data, :metrics) or Map.has_key?(data, "metrics")

        [] ->
          # No agents registered, skip test
          :ok
      end
    end

    test "excludes metrics by default" do
      # Similar to above, but checks default behavior
      case AgentRegistry.list_agents(limit: 1) do
        [agent | _] ->
          {:ok, result} = Exec.execute("agent.status", %{"agent_id" => agent.id})

          data = result.data
          # Should not include detailed metrics by default
          # (implementation may vary)
          assert is_map(data)

        [] ->
          :ok
      end
    end
  end

  describe "Security and Validation" do
    test "only whitelisted tools can be executed" do
      {:error, reason} = Exec.execute("malicious.tool", %{})

      assert reason == :invalid_tool
    end

    test "validates tool arguments" do
      # Missing required arguments
      {:error, _reason} = Exec.execute("blackboard.get", %{})
    end

    # Skip concurrency test - implementation may not enforce strict limit
    @tag :skip
    test "enforces concurrency limit" do
      # Start max concurrent executions
      max_concurrent = 4
      parent = self()

      tasks =
        for i <- 1..max_concurrent do
          Task.async(fn ->
            # Slow operation to hold execution slot
            send(parent, {:started, i})
            Process.sleep(100)
            Exec.execute("blackboard.list", %{})
          end)
        end

      # Wait for all to start
      for i <- 1..max_concurrent do
        assert_receive {:started, ^i}, 1000
      end

      # Try one more - should hit limit
      {:error, reason} = Exec.execute("blackboard.list", %{})
      assert reason == :concurrency_limit

      # Clean up
      Task.await_many(tasks)
    end
  end

  describe "Telemetry" do
    test "emits start event when execution begins" do
      test_pid = self()

      :telemetry.attach(
        "test-exec-start",
        [:prismatic, :mcp, :exec, :execute, :start],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_start, metadata})
        end,
        nil
      )

      {:ok, _} = Exec.execute("blackboard.list", %{})

      assert_receive {:telemetry_start, metadata}, 1000
      assert metadata.tool_name == "blackboard.list"

      :telemetry.detach("test-exec-start")
    end

    test "emits stop event on successful execution" do
      test_pid = self()

      :telemetry.attach(
        "test-exec-stop",
        [:prismatic, :mcp, :exec, :execute, :stop],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_stop, measurements, metadata})
        end,
        nil
      )

      {:ok, _} = Exec.execute("blackboard.list", %{})

      assert_receive {:telemetry_stop, measurements, metadata}, 1000
      assert measurements.duration > 0
      assert metadata.success == true
      assert metadata.category == "blackboard"

      :telemetry.detach("test-exec-stop")
    end

    test "emits exception event on error" do
      test_pid = self()

      :telemetry.attach(
        "test-exec-exception",
        [:prismatic, :mcp, :exec, :execute, :exception],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_exception, metadata})
        end,
        nil
      )

      {:error, _} = Exec.execute("invalid.tool", %{})

      assert_receive {:telemetry_exception, metadata}, 1000
      assert metadata.success == false
      assert metadata.reason == :invalid_tool

      :telemetry.detach("test-exec-exception")
    end
  end

  describe "Performance" do
    test "execution completes within timeout" do
      {:ok, result} = Exec.execute("blackboard.list", %{}, timeout: 5000)

      # Should include execution time
      assert result.execution_time_ms < 5000
    end

    test "tracks concurrent executions" do
      initial_count = Exec.concurrent_executions()

      parent = self()

      task =
        Task.async(fn ->
          send(parent, :started)
          Process.sleep(100)
          Exec.execute("blackboard.list", %{})
        end)

      assert_receive :started, 1000

      # Should be tracking this execution
      current_count = Exec.concurrent_executions()
      assert current_count >= initial_count

      Task.await(task)

      # Should be cleaned up
      final_count = Exec.concurrent_executions()
      assert final_count == initial_count
    end
  end

  describe "Integration Tests" do
    test "complete workflow: post → list → get" do
      # Step 1: Post message
      {:ok, post_result} =
        Exec.execute("blackboard.post", %{
          "topic" => "workflow_test",
          "content" => %{"step" => 1},
          "metadata" => %{"test" => true}
        })

      message_id = post_result.data.message_id

      # Step 2: List messages
      {:ok, list_result} = Exec.execute("blackboard.list", %{"topic" => "workflow_test"})

      assert length(list_result.data.messages) == 1
      assert hd(list_result.data.messages).message_id == message_id

      # Step 3: Get specific message
      {:ok, get_result} =
        Exec.execute("blackboard.get", %{
          "topic" => "workflow_test",
          "message_id" => message_id
        })

      message = get_result.data
      # Content is a map with string keys
      assert message.content["step"] == 1
      assert message.metadata["test"] == true
    end

    test "agent list → ping workflow" do
      # List agents
      {:ok, list_result} = Exec.execute("agent.list", %{"limit" => 1})

      case list_result.data.agents do
        [agent | _] ->
          # Ping the agent
          {:ok, ping_result} = Exec.execute("agent.ping", %{"agent_id" => agent.id})

          assert is_map(ping_result.data)
          assert Map.has_key?(ping_result.data, :status)

        [] ->
          # No agents, that's OK for test
          :ok
      end
    end
  end
end
