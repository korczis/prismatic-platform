defmodule PrismaticWeb.SocietyCoordinatorIntegrationTest do
  @moduledoc """
  Integration testing for Society Coordinator System.

  Tests multi-agent coordination workflows, task distribution, dependency management,
  collaboration patterns, database schema integration, and real-time monitoring.
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias Prismatic.Kernel.AiPlatform.SocietyCoordinator
  alias PrismaticWeb.Schemas.{
    LlmSocieties,
    LlmAgents,
    SocietyTask,
    SocietyWorkflow,
    SocietyExecution,
    SocietyCollaboration
  }
  alias Prismatic.Blackboard
  alias PrismaticWeb.LLM.Orchestrator

  @moduletag :integration
  @moduletag :society_coordinator
  @test_timeout 30_000

  setup do
    # Subscribe to society events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")

    # Clear test data
    cleanup_society_data()

    :ok
  end

  describe "Multi-Agent Coordination Workflows" do
    @tag timeout: @test_timeout
    test "complete coordination workflow with task distribution" do
      # 1. Create test society with specialized agents
      {:ok, society} = LlmSocieties.create_society(%{
        name: "Coordination Test Society",
        description: "Society for testing multi-agent coordination",
        settings: %{
          coordination_mode: "collaborative",
          max_concurrent_tasks: 3
        }
      })

      # 2. Create specialized agents
      agents = [
        %{name: "Analyst Agent", role: "analysis", provider: "openai", model: "gpt-4"},
        %{name: "Reviewer Agent", role: "review", provider: "anthropic", model: "claude-3-sonnet-20240229"},
        %{name: "Synthesizer Agent", role: "synthesis", provider: "openai", model: "gpt-3.5-turbo"}
      ]

      created_agents = for agent_spec <- agents do
        {:ok, agent} = LlmAgents.create_agent(Map.merge(agent_spec, %{
          society_id: society.id,
          system_prompt: "You are a #{agent_spec.role} specialist."
        }))
        agent
      end

      # 3. Create workflow with dependent tasks
      {:ok, workflow} = SocietyWorkflow.create_society_workflow(%{
        society_id: society.id,
        name: "Integration Test Workflow",
        description: "Multi-step workflow for integration testing",
        configuration: %{
          execution_mode: "sequential",
          failure_handling: "retry_once"
        }
      })

      # 4. Create dependent tasks
      {:ok, analysis_task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        workflow_id: workflow.id,
        title: "Initial Analysis",
        description: "Analyze the given problem",
        type: "analysis",
        priority: "high",
        assigned_agents: [Enum.at(created_agents, 0).id],
        requirements: %{
          input: "Complex system integration problem",
          output_format: "structured_analysis"
        }
      })

      {:ok, review_task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        workflow_id: workflow.id,
        title: "Analysis Review",
        description: "Review the initial analysis",
        type: "review",
        priority: "high",
        assigned_agents: [Enum.at(created_agents, 1).id],
        dependencies: [analysis_task.id],
        requirements: %{
          review_criteria: ["accuracy", "completeness", "clarity"]
        }
      })

      {:ok, synthesis_task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        workflow_id: workflow.id,
        title: "Final Synthesis",
        description: "Synthesize analysis and review into final result",
        type: "synthesis",
        priority: "normal",
        assigned_agents: [Enum.at(created_agents, 2).id],
        dependencies: [analysis_task.id, review_task.id]
      })

      # 5. Start workflow execution
      {:ok, execution} = SocietyExecution.create_society_execution(%{
        society_id: society.id,
        workflow_id: workflow.id,
        status: "running",
        configuration: %{
          timeout_ms: 300_000,
          max_retries: 2
        }
      })

      # 6. Trigger coordination
      :ok = SocietyCoordinator.sync_societies()

      # 7. Verify task execution order
      # Analysis task should start first
      assert_receive {:task_started, task_id}, 5_000
      assert task_id == analysis_task.id

      # 8. Complete analysis task
      {:ok, _} = SocietyTask.complete_task(analysis_task, %{
        analysis: "System shows complex integration patterns",
        confidence: 0.85,
        recommendations: ["improve error handling", "add monitoring"]
      })

      # 9. Review task should start after analysis completion
      assert_receive {:task_started, review_task_id}, 5_000
      assert review_task_id == review_task.id

      # 10. Complete review task
      {:ok, _} = SocietyTask.complete_task(review_task, %{
        review_result: "Analysis is comprehensive and accurate",
        approval: true,
        suggestions: ["add performance metrics"]
      })

      # 11. Synthesis task should start after both dependencies complete
      assert_receive {:task_started, synthesis_task_id}, 5_000
      assert synthesis_task_id == synthesis_task.id

      # 12. Verify workflow completion
      {:ok, _} = SocietyTask.complete_task(synthesis_task, %{
        final_result: "Integrated analysis with review feedback",
        quality_score: 0.92
      })

      assert_receive {:workflow_completed, workflow_id}, 10_000
      assert workflow_id == workflow.id
    end

    @tag timeout: @test_timeout
    test "collaboration pattern validation with Blackboard integration" do
      # 1. Create collaborative society
      {:ok, society} = LlmSocieties.create_society(%{
        name: "Collaboration Test Society",
        settings: %{collaboration_mode: "real_time"}
      })

      # 2. Create agents for collaboration
      {:ok, agent1} = LlmAgents.create_agent(%{
        name: "Collaborator 1",
        provider: "openai",
        model: "gpt-4",
        society_id: society.id
      })

      {:ok, agent2} = LlmAgents.create_agent(%{
        name: "Collaborator 2",
        provider: "anthropic",
        model: "claude-3-sonnet-20240229",
        society_id: society.id
      })

      # 3. Create collaboration record
      {:ok, collaboration} = SocietyCollaboration.create_society_collaboration(%{
        society_id: society.id,
        name: "Integration Test Collaboration",
        type: "problem_solving",
        participating_agents: [agent1.id, agent2.id],
        configuration: %{
          turn_based: true,
          max_turns: 4,
          consensus_required: true
        }
      })

      # 4. Start collaboration via Blackboard
      collaboration_frame = %{
        id: "collab_#{collaboration.id}",
        type: :collaboration_request,
        content: %{
          collaboration_id: collaboration.id,
          problem: "How to optimize AI system integration testing?",
          participants: [agent1.id, agent2.id]
        },
        metadata: %{
          society_id: society.id,
          coordination_type: "collaborative"
        }
      }

      :ok = Blackboard.post_frame(collaboration_frame)

      # 5. Trigger coordination
      :ok = SocietyCoordinator.sync_societies()

      # 6. Verify collaboration events
      assert_receive {:collaboration_started, collab_id}, 5_000
      assert collab_id == collaboration.id

      # 7. Simulate agent contributions
      contributions = [
        {agent1.id, "I suggest implementing comprehensive integration tests"},
        {agent2.id, "We should also add real-time monitoring and health checks"}
      ]

      for {agent_id, contribution} <- contributions do
        contribution_frame = %{
          id: "contrib_#{agent_id}_#{System.unique_integer()}",
          type: :collaboration_contribution,
          content: %{
            collaboration_id: collaboration.id,
            agent_id: agent_id,
            contribution: contribution,
            turn_number: 1
          }
        }

        :ok = Blackboard.post_frame(contribution_frame)
      end

      # 8. Verify collaboration progress
      assert_receive {:collaboration_progress, _progress_data}, 5_000

      # 9. Complete collaboration
      completion_frame = %{
        id: "collab_complete_#{collaboration.id}",
        type: :collaboration_complete,
        content: %{
          collaboration_id: collaboration.id,
          consensus: "Implement comprehensive testing with real-time monitoring",
          confidence: 0.9
        }
      }

      :ok = Blackboard.post_frame(completion_frame)

      # 10. Verify completion
      assert_receive {:collaboration_completed, _result}, 5_000
    end
  end

  describe "Database Schema Integration" do
    @tag timeout: @test_timeout
    test "society workflow and task schema integration" do
      # 1. Create society
      {:ok, society} = LlmSocieties.create_society(%{
        name: "Schema Test Society"
      })

      # 2. Create workflow
      {:ok, workflow} = SocietyWorkflow.create_society_workflow(%{
        society_id: society.id,
        name: "Schema Integration Workflow",
        steps: [
          %{step: 1, name: "Data Collection", type: "collection"},
          %{step: 2, name: "Analysis", type: "analysis"},
          %{step: 3, name: "Reporting", type: "reporting"}
        ]
      })

      # 3. Create tasks for each workflow step
      tasks = for {step_info, index} <- Enum.with_index(workflow.steps, 1) do
        {:ok, task} = SocietyTask.create_society_task(%{
          society_id: society.id,
          workflow_id: workflow.id,
          title: step_info.name,
          type: step_info.type,
          priority: "normal",
          estimated_duration_ms: 60_000
        })
        task
      end

      # 4. Verify database relationships
      loaded_workflow = SocietyWorkflow.get_society_workflow_with_associations!(workflow.id)
      assert loaded_workflow.society.id == society.id

      loaded_tasks = SocietyTask.list_tasks_by_workflow(workflow.id)
      assert length(loaded_tasks) == 3

      # 5. Test task dependency management
      first_task = hd(tasks)
      second_task = Enum.at(tasks, 1)

      # Add dependency
      {:ok, _} = SocietyTask.update_society_task(second_task, %{
        dependencies: [first_task.id]
      })

      # 6. Verify dependency checking
      assert SocietyTask.ready_to_start?(first_task) == true
      assert SocietyTask.ready_to_start?(second_task) == false

      # 7. Complete first task and verify second becomes ready
      {:ok, _} = SocietyTask.complete_task(first_task)

      updated_second_task = SocietyTask.get_society_task!(second_task.id)
      assert SocietyTask.ready_to_start?(updated_second_task) == true
    end

    @tag timeout: @test_timeout
    test "execution tracking and performance analytics" do
      # 1. Create society and workflow
      {:ok, society} = LlmSocieties.create_society(%{name: "Performance Test Society"})
      {:ok, workflow} = SocietyWorkflow.create_society_workflow(%{
        society_id: society.id,
        name: "Performance Test Workflow"
      })

      # 2. Create execution
      {:ok, execution} = SocietyExecution.create_society_execution(%{
        society_id: society.id,
        workflow_id: workflow.id,
        status: "running",
        started_at: DateTime.utc_now()
      })

      # 3. Create and execute tasks
      task_count = 5

      tasks = for i <- 1..task_count do
        {:ok, task} = SocietyTask.create_society_task(%{
          society_id: society.id,
          workflow_id: workflow.id,
          title: "Performance Task #{i}",
          type: "performance_test",
          priority: "normal",
          estimated_duration_ms: 5_000
        })

        # Start task
        {:ok, started_task} = SocietyTask.start_task(task)

        # Simulate work
        Process.sleep(100)

        # Complete task
        {:ok, completed_task} = SocietyTask.complete_task(started_task, %{
          result: "Task #{i} completed successfully",
          performance_metrics: %{
            execution_time_ms: 100 + i * 10,
            memory_usage_mb: 10 + i,
            cpu_usage_percent: 15 + i * 2
          }
        })

        completed_task
      end

      # 4. Complete execution
      {:ok, _} = SocietyExecution.update_society_execution(execution, %{
        status: "completed",
        completed_at: DateTime.utc_now(),
        result: %{
          total_tasks: task_count,
          success_rate: 1.0,
          avg_execution_time: 150
        }
      })

      # 5. Verify performance analytics
      execution_stats = SocietyExecution.get_execution_stats(execution.id)

      assert execution_stats.total_tasks == task_count
      assert execution_stats.completed_tasks == task_count
      assert execution_stats.success_rate == 1.0
      assert execution_stats.avg_duration_ms > 0

      # 6. Verify task statistics
      for task <- tasks do
        task_stats = SocietyTask.get_task_stats(task)
        assert task_stats.status == "completed"
        assert task_stats.progress_percentage == 100
        assert task_stats.actual_duration_ms > 0
      end
    end
  end

  describe "Real-Time Monitoring Integration" do
    @tag timeout: @test_timeout
    test "society dashboard real-time updates", %{conn: conn} do
      # 1. Create test society
      {:ok, society} = LlmSocieties.create_society(%{
        name: "Monitoring Test Society"
      })

      # 2. Mount society dashboard
      {:ok, view, html} = live(conn, ~p"/societies/#{society.id}")

      # 3. Verify dashboard interface
      assert html =~ "Monitoring Test Society"
      assert has_element?(view, "[data-test='society-dashboard']")
      assert has_element?(view, "[data-test='task-list']")
      assert has_element?(view, "[data-test='agent-status']")

      # 4. Create task and verify real-time update
      {:ok, task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        title: "Real-time Test Task",
        type: "monitoring_test",
        priority: "normal"
      })

      # 5. Verify task appears in dashboard
      assert_eventually(view, "[data-test='task-item'][data-task-id='#{task.id}']", 3_000)

      # 6. Update task status
      {:ok, _} = SocietyTask.start_task(task)

      # 7. Verify status update in UI
      assert_eventually(view, "[data-test='task-status'][data-status='in_progress']", 2_000)

      # 8. Complete task
      {:ok, _} = SocietyTask.complete_task(task, %{result: "Monitoring test complete"})

      # 9. Verify completion in UI
      assert_eventually(view, "[data-test='task-status'][data-status='completed']", 2_000)
    end

    @tag timeout: @test_timeout
    test "performance metrics collection and Chart.js integration", %{conn: conn} do
      # 1. Create society with agents
      {:ok, society} = LlmSocieties.create_society(%{name: "Metrics Test Society"})

      {:ok, agent} = LlmAgents.create_agent(%{
        name: "Metrics Test Agent",
        provider: "openai",
        model: "gpt-3.5-turbo",
        society_id: society.id
      })

      # 2. Mount performance dashboard
      {:ok, view, html} = live(conn, ~p"/societies/#{society.id}/performance")

      # 3. Verify Chart.js integration
      assert html =~ "chart"
      assert has_element?(view, "[phx-hook='Chart']")
      assert has_element?(view, "[data-test='performance-metrics']")

      # 4. Generate activity to create metrics
      for i <- 1..10 do
        {:ok, task} = SocietyTask.create_society_task(%{
          society_id: society.id,
          title: "Metrics Task #{i}",
          type: "metrics_generation",
          assigned_agents: [agent.id]
        })

        {:ok, started_task} = SocietyTask.start_task(task)
        Process.sleep(50)
        {:ok, _} = SocietyTask.complete_task(started_task, %{
          performance_metrics: %{
            execution_time_ms: 100 + i * 20,
            memory_usage_mb: 5 + i,
            success: true
          }
        })
      end

      # 5. Refresh metrics
      view
      |> element("[data-test='refresh-metrics']")
      |> render_click()

      # 6. Verify metrics display
      assert has_element?(view, "[data-test='task-completion-rate']")
      assert has_element?(view, "[data-test='avg-execution-time']")
      assert has_element?(view, "[data-test='resource-utilization']")
    end
  end

  describe "Error Handling and Recovery" do
    @tag timeout: @test_timeout
    test "task failure handling and workflow recovery" do
      # 1. Create society and workflow
      {:ok, society} = LlmSocieties.create_society(%{name: "Error Test Society"})
      {:ok, workflow} = SocietyWorkflow.create_society_workflow(%{
        society_id: society.id,
        name: "Error Handling Workflow",
        configuration: %{failure_handling: "retry_with_backoff"}
      })

      # 2. Create task that will fail
      {:ok, failing_task} = SocietyTask.create_society_task(%{
        society_id: society.id,
        workflow_id: workflow.id,
        title: "Failing Task",
        type: "error_simulation",
        priority: "high"
      })

      # 3. Start and fail the task
      {:ok, started_task} = SocietyTask.start_task(failing_task)
      {:ok, _} = SocietyTask.fail_task(started_task, %{
        error_type: "simulation_error",
        error_message: "Simulated failure for testing",
        retry_count: 0
      })

      # 4. Verify failure handling
      assert_receive {:task_failed, task_id}, 5_000
      assert task_id == failing_task.id

      # 5. Verify error is logged to Blackboard
      frames = Blackboard.list_frames()
      error_frame = Enum.find(frames, fn frame ->
        frame.type == :task_error && frame.content.task_id == failing_task.id
      end)

      assert error_frame != nil
      assert error_frame.content.error_message == "Simulated failure for testing"

      # 6. Test recovery mechanism
      recovery_frame = %{
        id: "recovery_#{failing_task.id}",
        type: :task_recovery,
        content: %{
          task_id: failing_task.id,
          recovery_action: "retry_with_modified_params",
          new_configuration: %{timeout_ms: 120_000}
        }
      }

      :ok = Blackboard.post_frame(recovery_frame)

      # 7. Verify recovery attempt
      assert_receive {:task_recovery_attempted, _recovery_data}, 5_000
    end
  end

  # Helper functions

  defp cleanup_society_data do
    # Clean up test societies and related data
    # In a real implementation, this would clean up test data
    :ok
  end

  defp assert_eventually(view, selector, timeout \\ 1000) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_fn ->
      if has_element?(view, selector) do
        :ok
      else
        now = System.monotonic_time(:millisecond)
        if now - start_time > timeout do
          flunk("Element #{selector} not found after #{timeout}ms")
        else
          Process.sleep(50)
          render(view)
          wait_fn.(wait_fn)
        end
      end
    end

    wait_loop.(wait_loop)
  end
end
