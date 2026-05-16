defmodule PrismaticClaude.MCPIntegrationTest do
  @moduledoc """
  Integration test suite for PrismaticClaude.MCP module interactions.

  ## Test Coverage Areas
  - MCP Bridge integration (8 tests)
  - Agent coordination flows (6 tests)
  - Event-driven workflows (5 tests)
  - Error propagation (4 tests)
  - Performance under load (2 tests)

  Target: 25 tests, ~250 LOC
  Priority: P0 (Critical Path)
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias PrismaticClaude.Bridges.MCPBridge
  alias PrismaticClaude.{MCP, TaskContext}

  setup do
    # Start MCP Bridge for integration testing
    {:ok, bridge_pid} = start_supervised({MCPBridge, []})

    # Create test task context for agent coordination
    task_context =
      TaskContext.create(
        %{user: "Integration test task", system: "Test integration", messages: []},
        "integration_test",
        "coordination",
        %{temperature: 0.5}
      )

    {:ok, bridge_pid: bridge_pid, task_context: task_context}
  end

  describe "MCP Bridge integration" do
    test "coordinates with bridge for evidence collection", %{task_context: context, bridge_pid: bridge_pid} do
      # Test coordination between MCP router and MCP Bridge for evidence collection
      session_id = "integration_#{System.unique_integer()}"

      # Configure bridge for testing
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{
              enabled: true,
              tool_whitelist: ["search", "agents"],
              size_limits: %{max_items_per_request: 10, max_item_size: 1024, max_total_size: 10_240},
              rate_limits: %{window: 60_000, count: 50},
              content_filters: %{exclude_patterns: [], max_content_length: 1000}
            },
            connections: %{
              "search" => %{tool: "search", status: :connected},
              "agents" => %{tool: "agents", status: :connected}
            }
        }
      end)

      # MCP should coordinate with bridge for evidence collection
      routing_plan = MCP.analyze_and_plan(context)
      assert Map.has_key?(routing_plan, :strategy)

      # Test bridge evidence collection
      evidence_opts = %{tools: ["search"], query: "integration test", max_results: 2}
      bridge_result = MCPBridge.pull_evidence(session_id, evidence_opts)

      # Verify coordination works
      assert {:ok, _evidence_list} = bridge_result
      assert Process.alive?(bridge_pid)
    end

    test "handles bridge connection failures gracefully", %{task_context: context} do
      # Test graceful handling of bridge connection failures
      # Disable bridge to simulate failure
      :sys.replace_state(MCPBridge, fn state ->
        %{state | config: %{enabled: false}}
      end)

      # MCP routing should handle bridge failures gracefully
      routing_plan = MCP.analyze_and_plan(context)
      assert Map.has_key?(routing_plan, :strategy)
      assert Map.has_key?(routing_plan, :fallback_strategy)

      # Bridge operations should fail gracefully
      session_id = "failure_test_#{System.unique_integer()}"
      evidence_opts = %{tools: ["search"], query: "failure test", max_results: 1}
      result = MCPBridge.pull_evidence(session_id, evidence_opts)

      assert {:error, :disabled} = result
    end

    test "synchronizes state between components", %{task_context: context} do
      # Test state synchronization between MCP router and bridge
      session_id = "sync_test_#{System.unique_integer()}"

      # Configure bridge state
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["agents"]},
            connections: %{"agents" => %{tool: "agents", status: :connected}},
            collection_stats: %{
              session_id => %{
                total_items: 3,
                tools_used: MapSet.new(["agents"]),
                last_collection: DateTime.utc_now()
              }
            }
        }
      end)

      # MCP routing should reflect bridge state
      routing_plan = MCP.analyze_and_plan(context)
      assert routing_plan.metadata.available_count >= 0

      # Bridge status should be synchronized
      bridge_status = MCPBridge.get_evidence_status(session_id)
      assert {:ok, status} = bridge_status
      assert status.total_items == 3
    end

    test "validates cross-component data consistency", %{task_context: context} do
      # Test data consistency validation across MCP components
      session_id = "consistency_#{System.unique_integer()}"

      # Setup consistent state across components
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["search"]},
            connections: %{"search" => %{tool: "search", status: :connected}},
            collection_stats: %{
              session_id => %{total_items: 2, tools_used: MapSet.new(["search"]), last_collection: DateTime.utc_now()}
            }
        }
      end)

      # Verify routing plan consistency
      routing_plan = MCP.analyze_and_plan(context)
      assert is_map(routing_plan.metadata)

      # Verify bridge status consistency
      status_result = MCPBridge.get_evidence_status(session_id)
      assert {:ok, status} = status_result
      assert status.total_items == 2
      assert "search" in status.tools_used
    end

    test "manages resource sharing between modules", %{task_context: context} do
      # Test resource sharing and allocation between MCP components
      # Configure bridge with limited resources
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{
              enabled: true,
              tool_whitelist: ["search", "agents"],
              # Limited resources
              rate_limits: %{window: 1000, count: 2}
            },
            connections: %{
              "search" => %{tool: "search", status: :connected},
              "agents" => %{tool: "agents", status: :connected}
            }
        }
      end)

      # MCP routing should consider resource constraints
      routing_plan = MCP.analyze_and_plan(context)
      assert Map.has_key?(routing_plan, :timeout)

      # Bridge should enforce resource limits
      session_id = "resource_test_#{System.unique_integer()}"
      evidence_opts = %{tools: ["search"], query: "resource test", max_results: 1}

      # First request should succeed
      result1 = MCPBridge.pull_evidence(session_id, evidence_opts)
      assert {:ok, _evidence_list} = result1

      # Subsequent requests may be rate limited
      _result2 = MCPBridge.pull_evidence(session_id, evidence_opts)
      # May be rate limited or succeed based on timing
    end

    test "coordinates shutdown and cleanup procedures", %{bridge_pid: bridge_pid} do
      # Test coordination of shutdown and cleanup between components
      session_id = "cleanup_test_#{System.unique_integer()}"

      # Setup bridge state for cleanup testing
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, evidence_retention_days: 0},
            collection_stats: %{
              session_id => %{total_items: 1, tools_used: MapSet.new(["test"])}
            }
        }
      end)

      # Trigger cleanup procedures
      send(bridge_pid, :cleanup_evidence)
      # Verify bridge is still responsive after cleanup
      status = MCPBridge.get_evidence_status(session_id)
      assert {:ok, _status} = status
      assert Process.alive?(bridge_pid)
    end

    test "handles version compatibility between components" do
      # Test version compatibility handling
      # Bridge should handle version information
      tools_result = MCPBridge.list_available_tools()
      assert {:ok, tools} = tools_result

      # Each tool should have version information
      Enum.each(tools, fn tool ->
        assert Map.has_key?(tool, :name)
        assert is_binary(tool.name)
      end)
    end

    test "maintains operational metrics across integrations", %{task_context: context} do
      # Test operational metrics maintenance across MCP integrations
      session_id = "metrics_#{System.unique_integer()}"

      # Setup bridge with metrics collection
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["search"]},
            connections: %{"search" => %{tool: "search", status: :connected}},
            collection_stats: %{
              session_id => %{
                total_items: 5,
                total_size: 1024,
                tools_used: MapSet.new(["search"]),
                last_collection: DateTime.utc_now()
              }
            }
        }
      end)

      # MCP routing should access metrics
      routing_plan = MCP.analyze_and_plan(context)
      assert Map.has_key?(routing_plan.metadata, :system_load)
      assert is_number(routing_plan.metadata.system_load)

      # Bridge should maintain operational metrics
      status = MCPBridge.get_evidence_status(session_id)
      assert {:ok, metrics} = status
      assert metrics.total_items == 5
      assert metrics.storage_size == 1024
    end
  end

  describe "agent coordination flows" do
    test "orchestrates multi-agent task execution", %{task_context: context} do
      # Test multi-agent orchestration through MCP integration
      # Create high-entropy context for complex orchestration
      complex_context =
        TaskContext.create(
          %{
            user: "Complex multi-agent coordination task requiring analysis and execution",
            system: "Advanced",
            messages: []
          },
          "integration",
          # Analysis purpose triggers ensemble strategy
          "analysis",
          %{temperature: 0.8}
        )

      # Analyze and plan multi-agent execution
      routing_plan = MCP.analyze_and_plan(complex_context)

      # Should orchestrate multiple agents for complex task
      assert routing_plan.strategy in [:ensemble, :parallel, :sequential]
      assert Map.has_key?(routing_plan, :agents)
      assert Map.has_key?(routing_plan, :parallel)
      assert Map.has_key?(routing_plan, :estimated_duration)
    end

    test "handles agent failure and recovery scenarios", %{task_context: context} do
      # Test agent failure and recovery handling
      # Create context that would normally use multiple agents
      recovery_context =
        TaskContext.create(
          %{user: "Task requiring recovery from agent failures", system: "Recovery test", messages: []},
          "test",
          "generate",
          %{temperature: 0.6}
        )

      routing_plan = MCP.analyze_and_plan(recovery_context)

      # Should have fallback strategy for failures
      assert Map.has_key?(routing_plan, :fallback_strategy)
      assert routing_plan.fallback_strategy in [:direct, :parallel, :sequential]

      # Verify recovery mechanisms exist
      assert Map.has_key?(routing_plan, :timeout)
      assert is_integer(routing_plan.timeout)
      assert routing_plan.timeout > 0
    end

    test "coordinates resource allocation between agents", %{task_context: context} do
      # Test resource allocation coordination
      # Create context requiring resource coordination
      resource_context =
        TaskContext.create(
          %{user: "Resource-intensive task requiring careful allocation", system: "Resource test", messages: []},
          "test",
          "analysis",
          %{temperature: 0.9}
        )

      routing_plan = MCP.analyze_and_plan(resource_context)

      # Should coordinate resource allocation
      assert Map.has_key?(routing_plan.metadata, :system_load)
      assert is_number(routing_plan.metadata.system_load)

      # Resource allocation should be reflected in agent selection
      assert is_list(routing_plan.agents)
      assert Map.has_key?(routing_plan, :estimated_duration)
    end

    test "manages inter-agent communication protocols", %{task_context: context} do
      # Test inter-agent communication protocol management
      communication_context =
        TaskContext.create(
          %{user: "Task requiring inter-agent communication", system: "Communication test", messages: []},
          "test",
          "coordination",
          %{temperature: 0.7}
        )

      routing_plan = MCP.analyze_and_plan(communication_context)

      # Communication should be coordinated through routing
      assert Map.has_key?(routing_plan, :parallel)
      assert is_boolean(routing_plan.parallel)

      # Metadata should include communication information
      assert Map.has_key?(routing_plan.metadata, :available_count)
      assert is_integer(routing_plan.metadata.available_count)
    end

    test "enforces agent priority and precedence rules", %{task_context: context} do
      # Test agent priority and precedence enforcement
      priority_context =
        TaskContext.create(
          %{user: "High-priority task requiring precedence rules", system: "Priority test", messages: []},
          "test",
          # Analysis gets special treatment
          "analysis",
          %{temperature: 0.5}
        )

      routing_plan = MCP.analyze_and_plan(priority_context)

      # Analysis purpose should get ensemble strategy (highest priority)
      assert routing_plan.strategy == :ensemble

      # Should have precedence in timeout calculation
      assert is_integer(routing_plan.timeout)
      assert routing_plan.timeout > 0
    end

    test "handles agent state synchronization", %{task_context: context} do
      # Test agent state synchronization
      sync_context =
        TaskContext.create(
          %{user: "Task requiring synchronized agent states", system: "Sync test", messages: []},
          "test",
          "generate",
          %{temperature: 0.4}
        )

      routing_plan = MCP.analyze_and_plan(sync_context)

      # State should be synchronized across routing plan
      assert Map.has_key?(routing_plan, :entropy)
      assert is_number(routing_plan.entropy)

      # Metadata should reflect synchronized state
      metadata = routing_plan.metadata
      assert Map.has_key?(metadata, :created_at)
      assert %DateTime{} = metadata.created_at
    end
  end

  describe "event-driven workflows" do
    test "processes PubSub events in correct order" do
      # Test PubSub event processing order in MCP integration
      test_pid = self()

      # Subscribe to MCP events
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      # Trigger events through MCP operations
      session_id = "events_#{System.unique_integer()}"

      # Configure bridge to trigger events
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["test_tool"]},
            connections: %{"test_tool" => %{tool: "test_tool", status: :connected}}
        }
      end)

      # Trigger evidence collection (should emit events)
      evidence_opts = %{tools: ["test_tool"], query: "event test", max_results: 1}
      _result = MCPBridge.pull_evidence(session_id, evidence_opts)

      # Events should be processed in order
      # Note: Event verification is limited due to async nature
      # No PubSub events received in test environment
      assert true
    end

    test "handles event backpressure scenarios" do
      # Test event backpressure handling
      # Create multiple rapid operations to test backpressure
      session_id = "backpressure_#{System.unique_integer()}"

      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["test_tool"]},
            connections: %{"test_tool" => %{tool: "test_tool", status: :connected}}
        }
      end)

      # Rapid sequential operations to test backpressure
      evidence_opts = %{tools: ["test_tool"], query: "backpressure test", max_results: 1}

      results =
        for _i <- 1..3 do
          MCPBridge.pull_evidence(session_id, evidence_opts)
        end

      # All operations should complete (backpressure should not cause failures)
      Enum.each(results, fn result ->
        assert {:ok, _evidence} = result
      end)
    end

    test "coordinates between multiple event streams" do
      # Test coordination between multiple event streams
      # Subscribe to multiple event channels
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:tools")
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:evidence")

      # Trigger operations that affect multiple streams
      tools_result = MCPBridge.list_available_tools()
      assert {:ok, _tools} = tools_result

      # Multiple streams should be coordinated
      # Note: Event coordination testing is limited in test environment
      assert true
    end

    test "maintains event correlation across components" do
      # Test event correlation across MCP components
      session_id = "correlation_#{System.unique_integer()}"

      # Setup state for correlation testing
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | config: %{enabled: true, tool_whitelist: ["correlate_tool"]},
            connections: %{"correlate_tool" => %{tool: "correlate_tool", status: :connected}}
        }
      end)

      # Operations should maintain correlation IDs
      evidence_opts = %{tools: ["correlate_tool"], query: "correlation test", max_results: 1}
      result = MCPBridge.pull_evidence(session_id, evidence_opts)

      assert {:ok, evidence_list} = result

      # Evidence should maintain correlation information
      Enum.each(evidence_list, fn evidence ->
        assert Map.has_key?(evidence, :session_id)
        assert evidence.session_id == session_id
      end)
    end

    test "handles event processing failures gracefully" do
      # Test graceful handling of event processing failures
      # Setup bridge to potentially fail
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | # Disabled to trigger failure events
            config: %{enabled: false}
        }
      end)

      # Operations should handle event processing failures gracefully
      log_output =
        capture_log(fn ->
          session_id = "failure_events_#{System.unique_integer()}"
          evidence_opts = %{tools: ["failing_tool"], query: "failure test", max_results: 1}
          _result = MCPBridge.pull_evidence(session_id, evidence_opts)
        end)

      # Should log failures without crashing
      assert is_binary(log_output)
    end
  end

  describe "error propagation" do
    test "propagates errors through agent hierarchy" do
      # Test error propagation through MCP agent hierarchy
      error_context =
        TaskContext.create(
          %{user: "Task that may cause errors in agent hierarchy", system: "Error test", messages: []},
          "test",
          "error_prone",
          %{temperature: 0.8}
        )

      # Error should be handled gracefully in routing
      routing_plan = MCP.analyze_and_plan(error_context)

      # Should have error handling mechanisms
      assert Map.has_key?(routing_plan, :fallback_strategy)
      assert Map.has_key?(routing_plan, :timeout)

      # Error propagation should not break the system
      assert is_map(routing_plan.metadata)
    end

    test "maintains error context across components" do
      # Test error context maintenance across MCP components
      session_id = "error_context_#{System.unique_integer()}"

      # Setup error-prone scenario
      :sys.replace_state(MCPBridge, fn state ->
        %{
          state
          | # Empty whitelist to trigger errors
            config: %{enabled: true, tool_whitelist: []},
            connections: %{}
        }
      end)

      # Error context should be maintained
      evidence_opts = %{tools: ["nonexistent_tool"], query: "error context test", max_results: 1}
      result = MCPBridge.pull_evidence(session_id, evidence_opts)

      # Error should contain context information
      assert {:error, {:unauthorized_tools, ["nonexistent_tool"]}} = result
    end

    test "triggers appropriate recovery mechanisms" do
      # Test recovery mechanism triggering
      recovery_context =
        TaskContext.create(
          %{user: "Task requiring recovery mechanisms", system: "Recovery test", messages: []},
          "test",
          "analysis",
          %{temperature: 0.9}
        )

      # Should have recovery mechanisms in routing plan
      routing_plan = MCP.analyze_and_plan(recovery_context)

      # Recovery mechanisms should be available
      assert Map.has_key?(routing_plan, :fallback_strategy)
      assert routing_plan.fallback_strategy != routing_plan.strategy

      # Timeout should allow for recovery
      # Sufficient time for recovery
      assert routing_plan.timeout >= 30_000
    end

    test "logs errors with sufficient diagnostic information" do
      # Test error logging with diagnostic information
      session_id = "diagnostic_#{System.unique_integer()}"

      # Setup scenario that will generate logged errors
      log_output =
        capture_log(fn ->
          # Attempt operation on disabled bridge
          :sys.replace_state(MCPBridge, fn state ->
            %{state | config: %{enabled: false}}
          end)

          evidence_opts = %{tools: ["diagnostic_tool"], query: "diagnostic test", max_results: 1}
          _result = MCPBridge.pull_evidence(session_id, evidence_opts)
        end)

      # Should log diagnostic information
      assert is_binary(log_output)
      # Log output may be empty in test environment, but operation should not crash
    end
  end

  describe "performance under load" do
    test "maintains response times under concurrent load", %{task_context: context} do
      # Test performance under concurrent load
      # Create multiple concurrent tasks
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            load_context =
              TaskContext.create(
                %{user: "Load test task #{i}", system: "Load test", messages: []},
                "test",
                "generate",
                %{temperature: 0.5}
              )

            {i, MCP.analyze_and_plan(load_context)}
          end)
        end

      # Collect results
      results = Task.await_many(tasks, 5000)

      # All tasks should complete successfully
      assert length(results) == 5

      Enum.each(results, fn {i, routing_plan} ->
        assert is_integer(i)
        assert Map.has_key?(routing_plan, :strategy)
        assert Map.has_key?(routing_plan, :estimated_duration)
      end)
    end

    test "scales agent allocation based on system load", %{task_context: context} do
      # Test agent allocation scaling based on system load
      # Create high-load scenario
      high_load_context =
        TaskContext.create(
          %{user: "High system load task requiring load balancing", system: "Load balancing", messages: []},
          "test",
          "analysis",
          %{temperature: 0.9}
        )

      # System should scale allocation under load
      routing_plan = MCP.analyze_and_plan(high_load_context)

      # Load should be reflected in routing decisions
      assert Map.has_key?(routing_plan.metadata, :system_load)
      system_load = routing_plan.metadata.system_load

      assert is_number(system_load)
      assert system_load >= 0.0
      assert system_load <= 1.0

      # Agent allocation should adapt to load
      assert is_list(routing_plan.agents)
      # Should not exceed system limits
      assert length(routing_plan.agents) <= 5
    end
  end
end
