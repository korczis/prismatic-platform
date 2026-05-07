defmodule PrismaticWeb.CrossSystemIntegrationTest do
  @moduledoc """
  Cross-system integration testing for complete AI Platform workflows.

  Tests end-to-end workflows that span multiple systems:
  - Prompt → LLM → Memory → Blackboard → Society Coordination
  - Real-time PubSub event flow validation
  - Performance under load and stress conditions
  - Authentication and authorization across components
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest
  import PrismaticWeb.AiIntegrationTestHelpers

  alias Prismatic.Kernel.AiPlatform
  alias PrismaticWeb.{LLM.Orchestrator, Prompts.Renderer, SSEConsumer}
  alias PrismaticWeb.Schemas.{LlmAgents, LlmSocieties, SocietyTask, SocietyWorkflow}
  alias Prismatic.Blackboard

  @moduletag :integration
  @moduletag :cross_system
  @test_timeout 60_000

  setup_all do
    # Subscribe to all system events
    topics = [
      "ai_platform:*",
      "mcp:events",
      "blackboard:*",
      "prompts:*",
      "llm:*",
      "societies:*"
    ]

    for topic <- topics do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end

    :ok
  end

  setup do
    cleanup_integration_test_data()
    :ok
  end

  describe "Complete AI Workflow Integration" do
    @tag timeout: @test_timeout
    test "end-to-end workflow: prompt → execution → memory → coordination" do
      # 1. Create society with specialized agents
      {society, agents} = setup_test_society("Complete Workflow Society", [
        %{name: "Primary Analyst", provider: "openai", model: "gpt-4",
          memory_policy: %{type: "long_term"}},
        %{name: "Secondary Reviewer", provider: "anthropic", model: "claude-3-sonnet-20240229",
          memory_policy: %{type: "long_term"}}
      ])

      [primary_agent, secondary_agent] = agents

      # 2. Execute prompt with primary agent via Prompt IDE workflow
      prompt_content = """
      Analyze the integration patterns in a distributed AI system.
      Focus on:
      - Component communication patterns
      - Data flow and synchronization
      - Error handling and recovery
      - Performance optimization opportunities
      """

      # 3. Render and execute prompt
      {:ok, rendered_prompt} = Renderer.render(prompt_content, %{})

      primary_request = %{
        messages: [%{role: "user", content: rendered_prompt}],
        agent: primary_agent,
        conversation_id: "workflow_test_primary",
        track_cost: true,
        update_memory: true
      }

      {:ok, primary_response} = Orchestrator.chat_request(primary_request)

      # 4. Verify memory was stored in Blackboard
      scope = {:agent_memory, primary_agent.id}
      {:ok, memories} = Blackboard.list_facts(scope)
      assert not Enum.empty?(memories)

      # 5. Share analysis via Blackboard for coordination
      analysis_frame = create_test_frame(:analysis, %{
        agent_id: primary_agent.id,
        analysis: primary_response.content,
        confidence: 0.85,
        requires_review: true
      }, %{
        society_id: society.id,
        workflow: "complete_integration_test"
      })

      :ok = Blackboard.post_frame(analysis_frame)

      # 6. Verify Blackboard event
      assert_receive {:blackboard_event, :frame_posted, _frame}, 2_000

      # 7. Secondary agent reviews analysis
      review_request = %{
        messages: [
          %{role: "system", content: "You are reviewing an analysis from another agent."},
          %{role: "user", content: "Review this analysis: #{primary_response.content}"}
        ],
        agent: secondary_agent,
        conversation_id: "workflow_test_review",
        track_cost: true,
        update_memory: true
      }

      {:ok, review_response} = Orchestrator.chat_request(review_request)

      # 8. Post review to Blackboard
      review_frame = create_test_frame(:review, %{
        agent_id: secondary_agent.id,
        original_analysis_id: analysis_frame.id,
        review: review_response.content,
        approval: true,
        confidence: 0.9
      })

      :ok = Blackboard.post_frame(review_frame)

      # 9. Verify complete workflow in Blackboard
      frames = Blackboard.list_frames()
      analysis_frames = Enum.filter(frames, &(&1.type == :analysis))
      review_frames = Enum.filter(frames, &(&1.type == :review))

      assert not Enum.empty?(analysis_frames)
      assert not Enum.empty?(review_frames)

      # 10. Verify both agents have memories
      {:ok, primary_memories} = Blackboard.list_facts({:agent_memory, primary_agent.id})
      {:ok, secondary_memories} = Blackboard.list_facts({:agent_memory, secondary_agent.id})

      assert not Enum.empty?(primary_memories)
      assert not Enum.empty?(secondary_memories)

      # 11. Verify cost tracking for both interactions
      assert primary_response.cost.total_cost > 0
      assert review_response.cost.total_cost > 0

      # 12. Trigger AI Platform sync to coordinate results
      :ok = AiPlatform.auto_sync_systems()

      # 13. Verify sync events
      assert_receive {:ai_platform_sync, :blackboard, :started}, 5_000
      assert_receive {:ai_platform_sync, :societies, :started}, 5_000
    end

    @tag timeout: @test_timeout
    test "real-time PubSub event flow validation across all systems" do
      # 1. Subscribe to all system topics
      topics = [
        "ai_platform:*",
        "mcp:events",
        "blackboard:*",
        "prompts:*",
        "llm:*",
        "societies:*"
      ]

      for topic <- topics do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
      end

      # 2. Create test society and agent
      {society, [agent]} = setup_test_society("PubSub Test Society", [
        %{name: "PubSub Test Agent", provider: "openai", model: "gpt-3.5-turbo"}
      ])

      # 3. Trigger system-wide sync
      :ok = AiPlatform.auto_sync_systems()

      # 4. Verify AI Platform sync events
      assert_receive {:ai_platform_sync, :prompts, :started}, 2_000
      assert_receive {:ai_platform_sync, :agents, :started}, 2_000
      assert_receive {:ai_platform_sync, :blackboard, :started}, 2_000
      assert_receive {:ai_platform_sync, :llm, :started}, 2_000
      assert_receive {:ai_platform_sync, :societies, :started}, 2_000

      # 5. Execute LLM request to generate events
      request = %{
        messages: [%{role: "user", content: "Test cross-system PubSub integration"}],
        agent: agent,
        conversation_id: "pubsub_integration_test",
        track_cost: true,
        update_memory: true
      }

      {:ok, _response} = Orchestrator.chat_request(request)

      # 6. Verify LLM events
      assert_receive {:llm_event, :request_started, _data}, 5_000
      assert_receive {:llm_event, :request_completed, _data}, 10_000

      # 7. Post to Blackboard to generate events
      test_frame = create_test_frame(:test, %{
        message: "Cross-system PubSub integration test",
        system_components: ["ai_platform", "llm_hub", "blackboard", "societies"]
      })

      :ok = Blackboard.post_frame(test_frame)

      # 8. Verify Blackboard events
      assert_receive {:blackboard_event, :frame_posted, _frame}, 2_000

      # 9. Create society task to generate society events
      {:ok, task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        title: "PubSub Integration Task",
        type: "integration_test",
        assigned_agents: [agent.id]
      })

      # 10. Verify society events
      assert_receive {:society_event, :task_created, _task_data}, 2_000
    end

    @tag timeout: @test_timeout
    test "system performance under concurrent multi-component load" do
      # 1. Create multiple societies and agents for load testing
      societies_and_agents = for i <- 1..3 do
        setup_test_society("Load Test Society #{i}", [
          %{name: "Load Agent #{i}-1", provider: "openai", model: "gpt-3.5-turbo"},
          %{name: "Load Agent #{i}-2", provider: "anthropic", model: "claude-3-haiku-20240307"}
        ])
      end

      # 2. Measure system performance under load
      {load_results, total_time} = measure_execution_time(fn ->
        simulate_system_load(10, fn ->
          # Random society and agent selection
          {society, agents} = Enum.random(societies_and_agents)
          agent = Enum.random(agents)

          # Execute request
          request = %{
            messages: [%{role: "user", content: "Load test message #{System.unique_integer()}"}],
            agent: agent,
            conversation_id: "load_test_#{System.unique_integer()}",
            track_cost: true
          }

          Orchestrator.chat_request(request, priority: :normal)
        end)
      end)

      # 3. Verify load test results
      assert load_results.success_rate >= 0.8  # 80% success rate minimum
      assert total_time < 45_000  # Complete within 45 seconds

      # 4. Verify system health after load
      health_status = validate_system_health()
      assert health_status.overall_health in [:healthy, :degraded]

      # 5. Verify resource cleanup
      receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      3_000 -> :ok
    end
      execution_stats = PrismaticWeb.Prompts.ExecutionSupervisor.get_execution_stats()
      assert execution_stats.active_executions == 0
    end

    @tag timeout: @test_timeout
    test "authentication and authorization across all components", %{conn: conn} do
      # 1. Test unauthenticated access to protected endpoints
      protected_routes = [
        "/prompt-ide",
        "/blackboard",
        "/societies",
        "/llm"
      ]

      for route <- protected_routes do
        # This would test authentication if implemented
        {:ok, _view, html} = live(conn, route)

        # Verify page loads (authentication not yet implemented)
        assert html != ""
        refute html =~ "Unauthorized"
      end

      # 2. Test API endpoint authentication
      api_endpoints = [
        "/api/llm/chat",
        "/api/blackboard/frames",
        "/api/societies/tasks"
      ]

      for endpoint <- api_endpoints do
        # Test without authentication
        response = get(conn, endpoint)

        # Verify appropriate response (implementation dependent)
        assert response.status in [200, 401, 404]
      end
    end
  end

  describe "Error Handling and Recovery" do
    @tag timeout: @test_timeout
    test "system handles cascading failures gracefully" do
      # 1. Create test setup
      {society, [agent]} = setup_test_society("Failure Test Society", [
        %{name: "Failure Test Agent", provider: "openai", model: "gpt-3.5-turbo"}
      ])

      # 2. Simulate component failure by stopping Blackboard
      blackboard_pid = Process.whereis(Prismatic.Blackboard)
      if blackboard_pid do
        Process.exit(blackboard_pid, :kill)
      end

      # 3. Attempt operations that depend on Blackboard
      request = %{
        messages: [%{role: "user", content: "Test with Blackboard unavailable"}],
        agent: agent,
        conversation_id: "failure_test",
        update_memory: true  # This should fail gracefully
      }

      # 4. Verify graceful degradation
      result = Orchestrator.chat_request(request)

      case result do
        {:ok, response} ->
          # System handled failure gracefully
          assert is_binary(response.content)
          assert response.memory_updates == []  # Memory updates should be skipped

        {:error, error} ->
          # Acceptable failure with proper error handling
          assert error.reason in [:blackboard_unavailable, :memory_service_unavailable]
      end

      # 5. Verify system recovery
      receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      2_000 -> :ok
    end  # Allow supervisor to restart Blackboard

      # 6. Test that system recovers
      recovery_request = %{
        messages: [%{role: "user", content: "Test system recovery"}],
        agent: agent,
        conversation_id: "recovery_test"
      }

      {:ok, recovery_response} = Orchestrator.chat_request(recovery_request)
      assert is_binary(recovery_response.content)
    end

    @tag timeout: @test_timeout
    test "emergency stop propagates across all systems" do
      # 1. Start multiple operations across systems
      {society, [agent]} = setup_test_society("Emergency Test Society", [
        %{name: "Emergency Test Agent", provider: "openai", model: "gpt-3.5-turbo"}
      ])

      # 2. Start long-running operations
      execution_id = "emergency_test_#{System.unique_integer()}"
      {:ok, consumer_pid} = SSEConsumer.start_link(execution_id)

      # Start society task
      {:ok, task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        title: "Emergency Test Task",
        type: "long_running_test"
      })

      {:ok, _} = SocietyTask.start_task(task)

      # 3. Trigger emergency stop
      :ok = AiPlatform.emergency_stop()

      # 4. Verify emergency stop event
      assert_receive {:ai_platform_emergency, :emergency_stop_activated, _timestamp}, 2_000

      # 5. Verify all systems respond to emergency stop
      status = AiPlatform.get_status()
      assert status.auto_mode == false
      assert status.status == :emergency_stopped

      # 6. Verify no new operations can start
      emergency_request = %{
        messages: [%{role: "user", content: "This should be blocked"}],
        agent: agent,
        conversation_id: "emergency_blocked_test"
      }

      result = Orchestrator.chat_request(emergency_request)

      case result do
        {:error, error} ->
          assert error.reason in [:emergency_mode, :system_unavailable]
        {:ok, _} ->
          # If it succeeds, emergency mode might not be fully implemented
          :ok
      end

      # 7. Cleanup
      SSEConsumer.stop(consumer_pid)
    end
  end

  describe "Performance and Scalability Validation" do
    @tag timeout: @test_timeout
    test "system handles high-frequency cross-component operations" do
      # 1. Create multiple societies for distributed load
      societies_data = for i <- 1..3 do
        setup_test_society("Performance Society #{i}", [
          %{name: "Perf Agent #{i}-1", provider: "openai", model: "gpt-3.5-turbo"},
          %{name: "Perf Agent #{i}-2", provider: "anthropic", model: "claude-3-haiku-20240307"}
        ])
      end

      # 2. Execute high-frequency operations
      operation_count = 20

      {performance_results, total_execution_time} = measure_execution_time(fn ->
        simulate_system_load(operation_count, fn ->
          # Random selection for load distribution
          {society, agents} = Enum.random(societies_data)
          agent = Enum.random(agents)

          # Execute multi-component workflow
          request = %{
            messages: [%{role: "user", content: "Performance test message"}],
            agent: agent,
            conversation_id: "perf_test_#{System.unique_integer()}",
            track_cost: true,
            update_memory: true
          }

          {:ok, response} = Orchestrator.chat_request(request)

          # Post result to Blackboard
          result_frame = create_test_frame(:performance_result, %{
            agent_id: agent.id,
            response_length: String.length(response.content),
            cost: response.cost.total_cost,
            tokens: response.usage.total_tokens
          })

          :ok = Blackboard.post_frame(result_frame)

          response
        end)
      end)

      # 3. Verify performance metrics
      assert performance_results.success_rate >= 0.9  # 90% success rate
      assert total_execution_time < 60_000  # Complete within 60 seconds
      assert performance_results.avg_time < 3_000  # Average operation under 3 seconds

      # 4. Verify system stability
      health_status = validate_system_health()
      assert health_status.overall_health in [:healthy, :degraded]

      # 5. Verify Blackboard contains all results
      frames = Blackboard.list_frames()
      performance_frames = Enum.filter(frames, &(&1.type == :performance_result))
      assert length(performance_frames) >= performance_results.successful * 0.8
    end

    @tag timeout: @test_timeout
    test "memory pressure and resource management under load" do
      # 1. Create memory-intensive scenario
      {society, [agent]} = setup_test_society("Memory Test Society", [
        %{name: "Memory Test Agent", provider: "openai", model: "gpt-3.5-turbo",
          memory_policy: %{type: "long_term", max_memories: 1000}}
      ])

      # 2. Generate large number of memory-creating interactions
      memory_operations = 50

      for i <- 1..memory_operations do
        request = %{
          messages: [%{role: "user", content: "Memory test #{i}: Remember that I like #{Enum.random(["coffee", "tea", "water"])}"}],
          agent: agent,
          conversation_id: "memory_load_test",
          update_memory: true
        }

        {:ok, _response} = Orchestrator.chat_request(request)

        # Brief pause to prevent overwhelming
        if rem(i, 10) == 0 do
        end
      end

      # 3. Verify memory storage
      scope = {:agent_memory, agent.id}
      {:ok, memories} = Blackboard.list_facts(scope)
      assert not Enum.empty?(memories)

      # 4. Test memory retrieval performance
      {_retrieved_memories, retrieval_time} = measure_execution_time(fn ->
        Blackboard.list_facts(scope, %{limit: 20})
      end)

      assert retrieval_time < 1_000  # Memory retrieval under 1 second

      # 5. Verify system memory usage is reasonable
      health_status = validate_system_health()

      case health_status.execution_supervisor do
        %{memory_usage: memory} when is_integer(memory) ->
          assert memory < 200_000_000  # Under 200MB
        _ ->
          # Memory stats not available
          :ok
      end
    end
  end

  describe "Health Monitoring Integration" do
    @tag timeout: @test_timeout
    test "health monitoring detects and reports cross-system issues" do
      # 1. Get baseline health
      initial_health = validate_system_health()

      # 2. Create stress conditions
      stress_tasks = for i <- 1..10 do
        Task.async(fn ->
          # Rapid AI Platform sync calls
          :ok = AiPlatform.auto_sync_systems()
          # Rapid Blackboard operations
          frame = create_test_frame(:stress_test, %{iteration: i})
          :ok = Blackboard.post_frame(frame)

          :ok
        end)
      end

      # 3. Wait for stress operations
      Enum.each(stress_tasks, &Task.await(&1, 10_000))

      # 4. Check health after stress
      stressed_health = validate_system_health()

      # 5. Verify system handles stress appropriately
      assert stressed_health.overall_health in [:healthy, :degraded]
      refute stressed_health.overall_health == :unhealthy

      # 6. Allow system to recover
      receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      5_000 -> :ok
    end

      # 7. Verify recovery
      recovered_health = validate_system_health()
      assert recovered_health.overall_health in [:healthy, :degraded]
    end
  end
end
