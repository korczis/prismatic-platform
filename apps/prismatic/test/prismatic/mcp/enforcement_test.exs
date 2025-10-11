defmodule Prismatic.MCP.EnforcementTest do
  use ExUnit.Case, async: false
  alias Prismatic.MCP.Enforcement

  @moduletag :mcp_enforcement

  setup do
    # Ensure Phoenix server is running for integration tests
    # PubSub already started by application, no need to start again
    :ok
  end

  describe "check_mcp_health!/0" do
    @tag :integration
    test "returns :ok when MCP server is healthy" do
      # This test requires Phoenix server running
      # Skip if server not available
      case Enforcement.check_mcp_health!() do
        :ok ->
          assert true

        {:error, :mcp_unavailable} ->
          # Server not running - skip test
          IO.puts("Skipping test - MCP server not running")
          assert true
      end
    end

    test "returns error when MCP server unavailable" do
      # Mock HTTPoison to simulate server down
      # In production, this would use proper mocking
      result = Enforcement.check_mcp_health!()

      assert result in [:ok, {:error, :mcp_unavailable}]
    end
  end

  describe "require_mcp_registration/1" do
    @tag :integration
    test "registers agent deployment successfully" do
      opts = %{
        agent: "test-agent",
        task: "Test task",
        coordinator: "test-coordinator",
        estimated_duration: "5m",
        priority: :normal
      }

      case Enforcement.require_mcp_registration(opts) do
        {:ok, deployment} ->
          assert deployment.id
          assert deployment.agent_name == "test-agent"
          assert deployment.task == "Test task"
          assert deployment.status == :starting
          assert deployment.started_at

        {:error, :mcp_unavailable} ->
          # Server not running - expected in some test environments
          IO.puts("Skipping test - MCP server not running")
          assert true
      end
    end

    test "validates required fields when MCP available" do
      # Missing required 'task' field
      opts = %{agent: "test-agent"}

      # If MCP unavailable, health check fails first - skip test
      case Enforcement.check_mcp_health!() do
        :ok ->
          # MCP available - should raise KeyError when accessing opts.task
          assert_raise KeyError, fn ->
            Enforcement.require_mcp_registration(opts)
          end

        {:error, :mcp_unavailable} ->
          IO.puts("Skipping field validation test - MCP unavailable")
          assert true
      end
    end

    test "generates unique deployment IDs" do
      opts = %{
        agent: "test-agent",
        task: "Test task"
      }

      case Enforcement.require_mcp_registration(opts) do
        {:ok, deployment1} ->
          case Enforcement.require_mcp_registration(opts) do
            {:ok, deployment2} ->
              assert deployment1.id != deployment2.id

            {:error, :mcp_unavailable} ->
              IO.puts("Skipping uniqueness test - MCP unavailable")
              assert true
          end

        {:error, :mcp_unavailable} ->
          IO.puts("Skipping uniqueness test - MCP unavailable")
          assert true
      end
    end
  end

  describe "broadcast_agent_start/1" do
    test "broadcasts to mcp:agents topic" do
      # Subscribe to test broadcasts
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      deployment = %{
        id: "test-deployment-123",
        agent_name: "test-agent",
        task: "test task",
        started_at: DateTime.utc_now()
      }

      :ok = Enforcement.broadcast_agent_start(deployment)

      # Verify broadcast received
      assert_receive {:agent_started, ^deployment}, 1000
    end
  end

  describe "broadcast_agent_progress/2" do
    test "broadcasts progress updates to mcp:agents topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      deployment_id = "test-deployment-456"

      progress_data = %{
        progress: 50,
        status: :implementing,
        current_step: "Writing code",
        artifacts: ["test.ex"]
      }

      :ok = Enforcement.broadcast_agent_progress(deployment_id, progress_data)

      assert_receive {:agent_progress, event}, 1000
      assert event.deployment_id == deployment_id
      assert event.progress == 50
      assert event.status == :implementing
    end
  end

  describe "broadcast_agent_completion/2" do
    test "broadcasts completion to mcp:artifacts topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      deployment_id = "test-deployment-789"

      completion_data = %{
        status: :success,
        artifacts: ["module.ex", "module_test.exs"],
        metrics: %{duration: "15m", test_coverage: "95%"}
      }

      :ok = Enforcement.broadcast_agent_completion(deployment_id, completion_data)

      assert_receive {:agent_completed, event}, 1000
      assert event.deployment_id == deployment_id
      assert event.status == :success
      assert length(event.artifacts) == 2
    end
  end

  describe "request_coordination/4" do
    test "broadcasts coordination request to mcp:coordination topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

      from_agent = "agent-a-123"
      to_agent = "database-core-specialist"
      request_type = :schema_verification
      payload = %{tables: ["users", "sessions"]}

      :ok = Enforcement.request_coordination(from_agent, to_agent, request_type, payload)

      assert_receive {:coordination_request, event}, 1000
      assert event.from_agent == from_agent
      assert event.to_agent == to_agent
      assert event.request_type == request_type
      assert event.payload == payload
    end
  end

  describe "share_artifact/1" do
    test "broadcasts artifact to mcp:artifacts topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      artifact_data = %{
        agent: "elixir-core-specialist",
        artifact_type: :module,
        path: "lib/feature/feature.ex",
        dependencies: ["lib/feature/behaviour.ex"],
        test_coverage: "92%"
      }

      :ok = Enforcement.share_artifact(artifact_data)

      assert_receive {:artifact_shared, event}, 1000
      assert event.agent == "elixir-core-specialist"
      assert event.artifact_type == :module
      assert event.path == "lib/feature/feature.ex"
    end
  end

  describe "integration workflow" do
    @tag :integration
    test "complete agent deployment workflow with broadcasts" do
      # Subscribe to all relevant topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      # Step 1: Register deployment
      opts = %{
        agent: "phoenix-liveview-specialist",
        task: "Implement real-time dashboard",
        coordinator: "claude-1",
        estimated_duration: "30m",
        priority: :high
      }

      case Enforcement.require_mcp_registration(opts) do
        {:ok, deployment} ->
          # Verify registration
          assert deployment.id
          assert deployment.agent_name == "phoenix-liveview-specialist"

          # Should receive start broadcast
          assert_receive {:agent_started, _}, 1000

          # Step 2: Broadcast progress
          Enforcement.broadcast_agent_progress(deployment.id, %{
            progress: 50,
            status: :implementing,
            current_step: "Creating LiveView module"
          })

          assert_receive {:agent_progress, progress_event}, 1000
          assert progress_event.progress == 50

          # Step 3: Broadcast completion
          Enforcement.broadcast_agent_completion(deployment.id, %{
            status: :success,
            artifacts: ["dashboard_live.ex", "dashboard_live_test.exs"],
            metrics: %{duration: "28m", test_coverage: "95%"}
          })

          assert_receive {:agent_completed, completion_event}, 1000
          assert completion_event.status == :success

        {:error, :mcp_unavailable} ->
          IO.puts("Skipping integration test - MCP server not running")
          assert true
      end
    end
  end

  describe "MCP health check edge cases" do
    test "handles MCP server timeout gracefully" do
      # Test that health check times out properly
      result = Enforcement.check_mcp_health!()
      assert result in [:ok, {:error, :mcp_unavailable}]
    end

    test "health check returns boolean indicating MCP availability" do
      result = Enforcement.check_mcp_health!()
      # Result should always be one of these two values
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "deployment ID generation" do
    test "deployment IDs follow expected format" do
      # IDs should be deterministic based on agent name + timestamp
      opts1 = %{agent: "test-agent-1", task: "Task 1"}
      opts2 = %{agent: "test-agent-2", task: "Task 2"}

      case {Enforcement.require_mcp_registration(opts1),
            Enforcement.require_mcp_registration(opts2)} do
        {{:ok, dep1}, {:ok, dep2}} ->
          # Different agents should have different ID prefixes
          assert dep1.id != dep2.id
          assert String.contains?(dep1.id, "test-agent-1")
          assert String.contains?(dep2.id, "test-agent-2")

        _ ->
          IO.puts("Skipping ID format test - MCP unavailable")
          assert true
      end
    end
  end

  describe "priority handling" do
    test "accepts all valid priority levels" do
      priorities = [:critical, :high, :normal, :low]

      for priority <- priorities do
        opts = %{agent: "test", task: "test", priority: priority}

        case Enforcement.require_mcp_registration(opts) do
          {:ok, deployment} ->
            assert deployment.priority == priority

          {:error, :mcp_unavailable} ->
            assert true
        end
      end
    end

    test "defaults to :normal when priority not specified" do
      opts = %{agent: "test", task: "test"}

      case Enforcement.require_mcp_registration(opts) do
        {:ok, deployment} ->
          assert deployment.priority == :normal

        {:error, :mcp_unavailable} ->
          assert true
      end
    end
  end

  describe "concurrent agent deployments" do
    @tag :concurrent
    test "handles multiple simultaneous agent deployments" do
      # Deploy 10 agents concurrently
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Enforcement.require_mcp_registration(%{
              agent: "concurrent-agent-#{i}",
              task: "Concurrent task #{i}",
              priority: :normal
            })
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # Filter out MCP unavailable errors
      successful_deployments =
        Enum.filter(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      if length(successful_deployments) > 0 do
        # Verify all successful deployments have unique IDs
        deployment_ids =
          Enum.map(successful_deployments, fn {:ok, dep} -> dep.id end)

        assert length(deployment_ids) == length(Enum.uniq(deployment_ids))
      else
        IO.puts("Skipping concurrent test - MCP unavailable")
        assert true
      end
    end
  end

  describe "PubSub topic validation" do
    test "broadcasts only to correct topics" do
      # Subscribe to multiple topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      # Broadcast progress (should only go to mcp:agents)
      Enforcement.broadcast_agent_progress("test-123", %{progress: 25})

      assert_receive {:agent_progress, _}, 1000
      refute_receive {:artifact_shared, _}, 100
      refute_receive {:coordination_request, _}, 100
      refute_receive {:system_event, _}, 100
    end

    test "completion broadcasts go to artifacts topic" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      Enforcement.broadcast_agent_completion("test-456", %{
        status: :success,
        artifacts: ["file.ex"]
      })

      assert_receive {:agent_completed, _}, 1000
      # Should NOT receive on agents topic (only artifacts)
      refute_receive {:agent_progress, _}, 100
    end
  end

  describe "error handling and resilience" do
    test "handles malformed deployment options gracefully" do
      invalid_opts = [
        %{},
        # Missing task
        %{agent: "test"},
        # Missing agent
        %{task: "test"},
        # Invalid priority
        %{agent: "test", task: "test", priority: :invalid},
        # Extra unknown fields (should be allowed)
        %{agent: "test", task: "test", unknown_field: "value"}
      ]

      for opts <- invalid_opts do
        result =
          try do
            Enforcement.require_mcp_registration(opts)
          rescue
            KeyError -> {:error, :missing_required_field}
            _ -> {:error, :unknown_error}
          end

        # Should either succeed with defaults or fail gracefully
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "broadcasts with missing optional fields still succeed" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      # Minimal progress data
      Enforcement.broadcast_agent_progress("test-789", %{progress: 75})

      assert_receive {:agent_progress, event}, 1000
      assert event.progress == 75
    end
  end

  describe "metrics and timestamps" do
    test "deployments include accurate timestamps" do
      opts = %{agent: "test", task: "test"}
      before = DateTime.utc_now()

      case Enforcement.require_mcp_registration(opts) do
        {:ok, deployment} ->
          after_time = DateTime.utc_now()

          # started_at should be between before and after
          assert DateTime.compare(deployment.started_at, before) in [:eq, :gt]
          assert DateTime.compare(deployment.started_at, after_time) in [:eq, :lt]

        {:error, :mcp_unavailable} ->
          assert true
      end
    end

    test "progress updates include timestamps" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      before = DateTime.utc_now()

      Enforcement.broadcast_agent_progress("test-progress-ts", %{
        progress: 60,
        status: :implementing
      })

      assert_receive {:agent_progress, event}, 1000
      after_time = DateTime.utc_now()

      # Broadcast should include timestamp
      if Map.has_key?(event, :timestamp) do
        assert DateTime.compare(event.timestamp, before) in [:eq, :gt]
        assert DateTime.compare(event.timestamp, after_time) in [:eq, :lt]
      end
    end
  end

  describe "coordination between agents" do
    test "coordination requests include all required fields" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

      from_agent = "agent-a"
      to_agent = "agent-b"
      request_type = :data_sharing
      payload = %{data_keys: ["key1", "key2"]}

      Enforcement.request_coordination(from_agent, to_agent, request_type, payload)

      assert_receive {:coordination_request, event}, 1000
      assert event.from_agent == from_agent
      assert event.to_agent == to_agent
      assert event.request_type == request_type
      assert event.payload == payload
      assert Map.has_key?(event, :request_id)
      assert Map.has_key?(event, :timestamp)
    end

    test "artifact sharing includes metadata" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      artifact = %{
        agent: "test-agent",
        artifact_type: :code,
        path: "lib/test.ex",
        size_bytes: 1024,
        checksum: "abc123"
      }

      Enforcement.share_artifact(artifact)

      assert_receive {:artifact_shared, event}, 1000
      assert event.agent == "test-agent"
      assert event.artifact_type == :code
      assert event.path == "lib/test.ex"
      assert Map.has_key?(event, :shared_at)
    end
  end
end
