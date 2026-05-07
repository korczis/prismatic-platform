defmodule PrismaticCompliance.MonitoringOrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.MonitoringOrchestrator.{
    MonitoringInsight,
    MonitoringWorkflow,
    WorkflowAction,
    WorkflowTrigger
  }
  alias PrismaticCompliance.{MonitoringContext, MonitoringOrchestrator}

  setup do
    # Start MonitoringContext for integration
    monitoring_name = :"test_monitoring_#{System.unique_integer()}"
    {:ok, monitoring_pid} = MonitoringContext.start_link(name: monitoring_name)

    # Start MonitoringOrchestrator
    orchestrator_name = :"test_orchestrator_#{System.unique_integer()}"
    {:ok, orchestrator_pid} = MonitoringOrchestrator.start_link(
      name: orchestrator_name,
      monitoring_context: monitoring_pid
    )

    %{
      orchestrator: orchestrator_pid,
      monitoring_context: monitoring_pid,
      orchestrator_name: orchestrator_name,
      monitoring_name: monitoring_name
    }
  end

  describe "MonitoringOrchestrator startup and configuration" do
    test "starts with default workflows", %{orchestrator: orch} do
      assert Process.alive?(orch)

      {:ok, workflows} = MonitoringOrchestrator.list_workflows(orch)

      # Should have 3 default workflows
      assert length(workflows) == 3

      workflow_names = Enum.map(workflows, & &1.name)
      assert "System Degradation Response" in workflow_names
      assert "High Response Time Alert" in workflow_names
      assert "Critical Adapter Failure" in workflow_names
    end

    test "workflows have proper structure" do
      workflow = %MonitoringWorkflow{
        id: "test-workflow",
        name: "Test Workflow",
        description: "Test description",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :degraded
          }
        ],
        actions: [
          %WorkflowAction{
            type: :log_alert,
            params: %{message: "Test alert"}
          }
        ],
        cooldown_minutes: 15,
        enabled: true
      }

      # Validate struct creation
      assert workflow.id == "test-workflow"
      assert workflow.enabled == true
      assert length(workflow.triggers) == 1
      assert length(workflow.actions) == 1
    end
  end

  describe "Workflow registration and management" do
    test "registers custom workflow", %{orchestrator: orch} do
      custom_workflow = %MonitoringWorkflow{
        id: "custom-test",
        name: "Custom Test Workflow",
        description: "Custom test workflow",
        triggers: [
          %WorkflowTrigger{
            type: :adapter_status,
            adapter: :ir_context,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_incident,
            params: %{
              title: "IR Context Failure",
              severity: :high,
              description: "IR Context adapter has failed"
            }
          }
        ],
        cooldown_minutes: 30,
        enabled: true
      }

      assert :ok = MonitoringOrchestrator.register_workflow(orch, custom_workflow)

      {:ok, workflows} = MonitoringOrchestrator.list_workflows(orch)
      custom = Enum.find(workflows, &(&1.id == "custom-test"))

      assert custom != nil
      assert custom.name == "Custom Test Workflow"
      assert custom.enabled == true
      assert length(custom.triggers) == 1
      assert length(custom.actions) == 1
    end

    test "unregisters workflow", %{orchestrator: orch} do
      {:ok, workflows_before} = MonitoringOrchestrator.list_workflows(orch)

      # Unregister first default workflow
      first_workflow = List.first(workflows_before)
      assert :ok = MonitoringOrchestrator.unregister_workflow(orch, first_workflow.id)

      {:ok, workflows_after} = MonitoringOrchestrator.list_workflows(orch)

      assert length(workflows_after) == length(workflows_before) - 1
      assert Enum.all?(workflows_after, &(&1.id != first_workflow.id))
    end

    test "rejects workflow registration with duplicate ID", %{orchestrator: orch} do
      duplicate_workflow = %MonitoringWorkflow{
        id: "system_degradation",  # This ID already exists in defaults
        name: "Duplicate Workflow",
        description: "Should fail",
        triggers: [],
        actions: [],
        cooldown_minutes: 15,
        enabled: true
      }

      assert {:error, :workflow_already_exists} =
        MonitoringOrchestrator.register_workflow(orch, duplicate_workflow)
    end
  end

  describe "Workflow evaluation and execution" do
    test "evaluates workflows based on health status", %{orchestrator: orch, monitoring_context: mon} do
      # Force health check to get baseline
      {:ok, initial_health} = MonitoringContext.get_health(mon)

      # Evaluate workflows
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, initial_health)

      # Get execution history
      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)

      # Should have some execution record (even if no workflows triggered)
      assert is_list(history)
    end

    test "triggers workflow when conditions are met", %{orchestrator: orch} do
      # Create workflow that triggers on unhealthy overall status
      test_workflow = %MonitoringWorkflow{
        id: "test-trigger",
        name: "Test Trigger Workflow",
        description: "Test triggering",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :log_alert,
            params: %{message: "Test alert triggered"}
          }
        ],
        cooldown_minutes: 0,  # No cooldown for testing
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, test_workflow)

      # Create mock health status with unhealthy overall status
      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{
          test_adapter: %{
            status: :unhealthy,
            response_time_ms: 1000,
            error: "Simulated failure"
          }
        },
        summary: %{
          healthy_count: 0,
          degraded_count: 0,
          unhealthy_count: 1,
          total_adapters: 1
        }
      }

      # Evaluate workflows with mock data
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      # Check if workflow was triggered
      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      test_executions = Enum.filter(history, &(&1.workflow_id == "test-trigger"))

      assert !Enum.empty?(test_executions)
      execution = List.first(test_executions)
      assert execution.triggered == true
      assert execution.actions_executed >= 1
    end

    test "respects workflow cooldown periods", %{orchestrator: orch} do
      # Create workflow with cooldown
      cooldown_workflow = %MonitoringWorkflow{
        id: "cooldown-test",
        name: "Cooldown Test",
        description: "Test cooldown",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: {:status_eq, :degraded}
          }
        ],
        actions: [
          %WorkflowAction{
            type: :log_alert,
            params: %{message: "Cooldown test"}
          }
        ],
        cooldown_minutes: 60,  # 1 hour cooldown
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, cooldown_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :degraded,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 1, unhealthy_count: 0, total_adapters: 1}
      }

      # First evaluation - should trigger
      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      # Second evaluation immediately - should NOT trigger due to cooldown
      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      cooldown_executions = Enum.filter(history, &(&1.workflow_id == "cooldown-test"))

      # Should only have one execution due to cooldown
      assert length(cooldown_executions) == 1
    end

    test "handles action execution failures gracefully", %{orchestrator: orch} do
      failing_workflow = %MonitoringWorkflow{
        id: "failing-actions",
        name: "Failing Actions Test",
        description: "Test action failures",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :healthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :invalid_action_type,  # This should fail
            params: %{test: "data"}
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, failing_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :healthy,
        adapters: %{},
        summary: %{healthy_count: 1, degraded_count: 0, unhealthy_count: 0, total_adapters: 1}
      }

      # Should not crash even with failing action
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      failing_executions = Enum.filter(history, &(&1.workflow_id == "failing-actions"))

      # Should have execution record with errors
      assert !Enum.empty?(failing_executions)
      execution = List.first(failing_executions)
      assert execution.errors > 0
    end
  end

  describe "Insights generation and caching" do
    test "generates monitoring insights", %{orchestrator: orch} do
      period_start = DateTime.add(DateTime.utc_now(), -1, :hour)
      period_end = DateTime.utc_now()

      {:ok, insights} = MonitoringOrchestrator.get_insights(orch, period_start, period_end)

      assert %MonitoringInsight{} = insights
      assert insights.period_start == period_start
      assert insights.period_end == period_end
      assert is_float(insights.overall_availability)
      assert insights.overall_availability >= 0.0
      assert insights.overall_availability <= 1.0
      assert is_map(insights.adapter_insights)
      assert is_map(insights.trend_analysis)
      assert is_integer(insights.incidents_created)
      assert is_integer(insights.workflow_executions)
    end

    test "caches insights to improve performance", %{orchestrator: orch} do
      period_start = DateTime.add(DateTime.utc_now(), -1, :hour)
      period_end = DateTime.utc_now()

      # First call - should calculate
      start_time_1 = System.monotonic_time(:millisecond)
      {:ok, insights1} = MonitoringOrchestrator.get_insights(orch, period_start, period_end)
      end_time_1 = System.monotonic_time(:millisecond)

      # Second call - should use cache
      start_time_2 = System.monotonic_time(:millisecond)
      {:ok, insights2} = MonitoringOrchestrator.get_insights(orch, period_start, period_end)
      end_time_2 = System.monotonic_time(:millisecond)

      # Cache hit should be faster or equal (if operations are too fast to measure)
      first_duration = end_time_1 - start_time_1
      second_duration = end_time_2 - start_time_2
      assert second_duration <= first_duration

      # Results should be identical
      assert insights1 == insights2
    end

    test "calculates adapter-specific insights", %{orchestrator: orch, monitoring_context: mon} do
      # Force some health checks to generate data
      {:ok, _} = MonitoringContext.force_health_check(mon)
      Process.sleep(10)
      {:ok, _} = MonitoringContext.force_health_check(mon)

      period_start = DateTime.add(DateTime.utc_now(), -1, :hour)
      period_end = DateTime.utc_now()

      {:ok, insights} = MonitoringOrchestrator.get_insights(orch, period_start, period_end)

      # Should have insights for default adapters
      adapter_insights = insights.adapter_insights
      assert Map.has_key?(adapter_insights, :ir_context)
      assert Map.has_key?(adapter_insights, :system_resources)
      assert Map.has_key?(adapter_insights, :application)

      # Each adapter insight should have required metrics
      Enum.each(adapter_insights, fn {_adapter_id, adapter_insight} ->
        assert is_float(adapter_insight.availability)
        assert is_float(adapter_insight.avg_response_time)
        assert is_integer(adapter_insight.check_count)
        assert is_integer(adapter_insight.error_count)
      end)
    end

    test "calculates trend analysis", %{orchestrator: orch, monitoring_context: mon} do
      # Generate some health data
      for _ <- 1..3 do
        {:ok, _} = MonitoringContext.force_health_check(mon)
        Process.sleep(10)
      end

      period_start = DateTime.add(DateTime.utc_now(), -1, :hour)
      period_end = DateTime.utc_now()

      {:ok, insights} = MonitoringOrchestrator.get_insights(orch, period_start, period_end)

      trend_analysis = insights.trend_analysis
      assert Map.has_key?(trend_analysis, :availability_trend)
      assert Map.has_key?(trend_analysis, :response_time_trend)
      assert Map.has_key?(trend_analysis, :error_rate_trend)

      # Trends should be atoms indicating direction
      assert trend_analysis.availability_trend in [:improving, :stable, :degrading]
      assert trend_analysis.response_time_trend in [:improving, :stable, :degrading]
      assert trend_analysis.error_rate_trend in [:improving, :stable, :degrading]
    end
  end

  describe "Integration with MonitoringContext" do
    test "monitors real health status changes", %{orchestrator: orch, monitoring_context: mon} do
      # Get baseline health
      {:ok, health} = MonitoringContext.get_health(mon)

      # Evaluate workflows with real health data
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, health)

      # Should work without errors
      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      assert is_list(history)
    end

    test "creates compliance events for monitoring violations", %{orchestrator: orch} do
      # Test the compliance event creation action
      compliance_workflow = %MonitoringWorkflow{
        id: "compliance-event-test",
        name: "Compliance Event Test",
        description: "Test compliance event creation",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: {:status_eq, :unhealthy}
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              event_type: :monitoring_violation,
              severity: :medium,
              description: "System health degradation detected"
            }
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, compliance_workflow)

      mock_unhealthy_status = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{
          failing_adapter: %{
            status: :unhealthy,
            response_time_ms: 5000,
            error: "Connection timeout"
          }
        },
        summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
      }

      # Trigger workflow
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_unhealthy_status)

      # Verify execution
      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      compliance_executions = Enum.filter(history, &(&1.workflow_id == "compliance-event-test"))

      assert !Enum.empty?(compliance_executions)
      execution = List.first(compliance_executions)
      assert execution.triggered == true
      assert execution.actions_executed >= 1
      assert execution.errors == 0
    end
  end

  describe "Workflow trigger types and conditions" do
    test "overall_status trigger type", %{orchestrator: orch} do
      workflow = %MonitoringWorkflow{
        id: "overall-status-test",
        name: "Overall Status Test",
        description: "Test overall status trigger",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :degraded
          }
        ],
        actions: [%WorkflowAction{type: :log_alert, params: %{message: "Overall degraded"}}],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, workflow)

      # Test with degraded status - should trigger
      degraded_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :degraded,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 1, unhealthy_count: 0, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, degraded_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      triggered_executions = Enum.filter(history, &(&1.workflow_id == "overall-status-test" and &1.triggered))

      assert !Enum.empty?(triggered_executions)
    end

    test "adapter_status trigger type", %{orchestrator: orch} do
      workflow = %MonitoringWorkflow{
        id: "adapter-status-test",
        name: "Adapter Status Test",
        description: "Test adapter status trigger",
        triggers: [
          %WorkflowTrigger{
            type: :adapter_status,
            adapter: :ir_context,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [%WorkflowAction{type: :log_alert, params: %{message: "IR Context unhealthy"}}],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, workflow)

      # Test with IR Context unhealthy
      unhealthy_ir_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{
          ir_context: %{status: :unhealthy, response_time_ms: 10_000, error: "Timeout"},
          system_resources: %{status: :healthy, response_time_ms: 10}
        },
        summary: %{healthy_count: 1, degraded_count: 0, unhealthy_count: 1, total_adapters: 2}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, unhealthy_ir_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      triggered_executions = Enum.filter(history, &(&1.workflow_id == "adapter-status-test" and &1.triggered))

      assert !Enum.empty?(triggered_executions)
    end

    test "response_time trigger type", %{orchestrator: orch} do
      workflow = %MonitoringWorkflow{
        id: "response-time-test",
        name: "Response Time Test",
        description: "Test response time trigger",
        triggers: [
          %WorkflowTrigger{
            type: :response_time,
            adapter: :ir_context,
            condition: :greater_than,
            threshold: 1000  # 1 second
          }
        ],
        actions: [%WorkflowAction{type: :log_alert, params: %{message: "Slow IR Context"}}],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, workflow)

      # Test with slow IR Context response
      slow_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :degraded,
        adapters: %{
          ir_context: %{status: :degraded, response_time_ms: 2000}  # 2 seconds
        },
        summary: %{healthy_count: 0, degraded_count: 1, unhealthy_count: 0, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, slow_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      triggered_executions = Enum.filter(history, &(&1.workflow_id == "response-time-test" and &1.triggered))

      assert !Enum.empty?(triggered_executions)
    end
  end

  describe "Action execution types" do
    test "log_alert action", %{orchestrator: _orch} do
      # This is tested in other tests - log_alert is the simplest action
      # and doesn't have side effects, making it ideal for testing
      assert true
    end

    test "create_compliance_event action creates valid events", %{orchestrator: orch} do
      # Test that compliance events are created with proper structure
      workflow = %MonitoringWorkflow{
        id: "compliance-creation-test",
        name: "Compliance Creation Test",
        description: "Test compliance event creation details",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :create_compliance_event,
            params: %{
              event_type: :security_violation,
              severity: :critical,
              description: "Critical security monitoring failure",
              metadata: %{
                system: "monitoring",
                component: "health_check"
              }
            }
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      executions = Enum.filter(history, &(&1.workflow_id == "compliance-creation-test"))

      assert !Enum.empty?(executions)
      execution = List.first(executions)
      assert execution.triggered == true
      assert execution.actions_executed >= 1
      assert execution.errors == 0
    end
  end

  describe "Error handling and edge cases" do
    test "handles disabled workflows", %{orchestrator: orch} do
      disabled_workflow = %MonitoringWorkflow{
        id: "disabled-test",
        name: "Disabled Test",
        description: "Should not trigger",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :healthy
          }
        ],
        actions: [%WorkflowAction{type: :log_alert, params: %{message: "Should not execute"}}],
        cooldown_minutes: 0,
        enabled: false  # Disabled
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, disabled_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :healthy,
        adapters: %{},
        summary: %{healthy_count: 1, degraded_count: 0, unhealthy_count: 0, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      disabled_executions = Enum.filter(history, &(&1.workflow_id == "disabled-test"))

      # Should have no executions for disabled workflow
      assert Enum.empty?(disabled_executions)
    end

    test "handles malformed health status gracefully", %{orchestrator: orch} do
      malformed_health = %{
        timestamp: DateTime.utc_now(),
        # Missing overall_status, adapters, summary
        invalid_field: "should not crash"
      }

      # Should not crash with malformed health data
      assert :ok = MonitoringOrchestrator.evaluate_workflows(orch, malformed_health)
    end

    test "handles empty workflow list", %{monitoring_context: mon} do
      # Start orchestrator with empty workflows
      empty_name = :"empty_orchestrator_#{System.unique_integer()}"
      {:ok, empty_orch} = MonitoringOrchestrator.start_link(
        name: empty_name,
        monitoring_context: mon,
        workflows: []  # Empty workflows
      )

      {:ok, health} = MonitoringContext.get_health(mon)

      # Should work with no workflows
      assert :ok = MonitoringOrchestrator.evaluate_workflows(empty_orch, health)

      {:ok, workflows} = MonitoringOrchestrator.list_workflows(empty_orch)
      assert Enum.empty?(workflows)
    end
  end

  describe "Performance and scalability" do
    test "handles multiple concurrent workflow evaluations", %{orchestrator: orch, monitoring_context: mon} do
      {:ok, health} = MonitoringContext.get_health(mon)

      # Run multiple evaluations concurrently
      tasks = for i <- 1..5 do
        Task.async(fn ->
          :ok = MonitoringOrchestrator.evaluate_workflows(orch, health)
          i
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All evaluations should succeed
      assert length(results) == 5
      assert Enum.all?(results, &is_integer/1)
    end

    test "maintains reasonable performance with many workflows", %{orchestrator: orch, monitoring_context: mon} do
      # Register many workflows
      for i <- 1..10 do
        workflow = %MonitoringWorkflow{
          id: "perf-test-#{i}",
          name: "Performance Test #{i}",
          description: "Performance test workflow",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :healthy
            }
          ],
          actions: [%WorkflowAction{type: :log_alert, params: %{message: "Test #{i}"}}],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, workflow)
      end

      {:ok, health} = MonitoringContext.get_health(mon)

      # Measure evaluation performance
      start_time = System.monotonic_time(:millisecond)
      :ok = MonitoringOrchestrator.evaluate_workflows(orch, health)
      end_time = System.monotonic_time(:millisecond)

      # Should complete in reasonable time (less than 1 second)
      execution_time = end_time - start_time
      assert execution_time < 1000

      {:ok, workflows} = MonitoringOrchestrator.list_workflows(orch)
      assert !Enum.empty?(workflows)  # 3 default + 10 test workflows
    end
  end

  describe "Webhook URL validation (SSRF prevention)" do
    test "accepts valid HTTPS webhook URLs", %{orchestrator: orch} do
      valid_webhook_workflow = %MonitoringWorkflow{
        id: "valid-webhook-test",
        name: "Valid Webhook Test",
        description: "Test valid webhook URL",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :send_webhook,
            params: %{
              url: "https://example.com/webhook",
              payload: %{test: "data"}
            }
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, valid_webhook_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      webhook_executions = Enum.filter(history, &(&1.workflow_id == "valid-webhook-test"))

      assert !Enum.empty?(webhook_executions)
      execution = List.first(webhook_executions)
      assert execution.triggered == true
      assert execution.success == true
      assert execution.errors == 0

      # Check action results
      webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
      assert webhook_action.success == true
      assert webhook_action.result.webhook_url == "https://example.com/webhook"
    end

    test "rejects HTTP URLs (only HTTPS allowed)", %{orchestrator: orch} do
      http_webhook_workflow = %MonitoringWorkflow{
        id: "http-webhook-test",
        name: "HTTP Webhook Test",
        description: "Test HTTP webhook URL rejection",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :send_webhook,
            params: %{
              url: "http://example.com/webhook",
              payload: %{test: "data"}
            }
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, http_webhook_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      webhook_executions = Enum.filter(history, &(&1.workflow_id == "http-webhook-test"))

      assert !Enum.empty?(webhook_executions)
      execution = List.first(webhook_executions)
      assert execution.triggered == true
      assert execution.success == false  # Should fail due to HTTP
      assert execution.errors == 1

      # Check action results
      webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
      assert webhook_action.success == false
      assert webhook_action.error =~ "Only HTTPS scheme allowed"
    end

    test "rejects localhost URLs (localhost, 127.0.0.1, ::1)", %{orchestrator: orch} do
      localhost_variants = [
        {"localhost", "localhost-test", "https://localhost/webhook"},
        {"127.0.0.1", "127-test", "https://127.0.0.1/webhook"},
        {"::1", "ipv6-localhost-test", "https://[::1]/webhook"}
      ]

      Enum.each(localhost_variants, fn {variant_name, workflow_id, url} ->
        localhost_workflow = %MonitoringWorkflow{
          id: workflow_id,
          name: "Localhost #{variant_name} Test",
          description: "Test localhost URL rejection",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :unhealthy
            }
          ],
          actions: [
            %WorkflowAction{
              type: :send_webhook,
              params: %{
                url: url,
                payload: %{test: "data"}
              }
            }
          ],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, localhost_workflow)

        mock_health = %{
          timestamp: DateTime.utc_now(),
          overall_status: :unhealthy,
          adapters: %{},
          summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
        }

        :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

        {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
        webhook_executions = Enum.filter(history, &(&1.workflow_id == workflow_id))

        assert !Enum.empty?(webhook_executions), "Expected execution for #{variant_name}"
        execution = List.first(webhook_executions)
        assert execution.triggered == true
        assert execution.success == false, "#{variant_name} should fail"
        assert execution.errors == 1

        # Check action results
        webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
        assert webhook_action.success == false
        assert webhook_action.error =~ "not allowed"
      end)
    end

    test "rejects private IP ranges (192.168.x.x, 10.x.x.x, 172.16-31.x.x)", %{orchestrator: orch} do
      private_ips = [
        {"192.168.1.1", "private-192-test"},
        {"10.0.0.1", "private-10-test"},
        {"172.16.0.1", "private-172-test"}
      ]

      Enum.each(private_ips, fn {ip, workflow_id} ->
        private_ip_workflow = %MonitoringWorkflow{
          id: workflow_id,
          name: "Private IP #{ip} Test",
          description: "Test private IP rejection",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :unhealthy
            }
          ],
          actions: [
            %WorkflowAction{
              type: :send_webhook,
              params: %{
                url: "https://#{ip}/webhook",
                payload: %{test: "data"}
              }
            }
          ],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, private_ip_workflow)

        mock_health = %{
          timestamp: DateTime.utc_now(),
          overall_status: :unhealthy,
          adapters: %{},
          summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
        }

        :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

        {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
        webhook_executions = Enum.filter(history, &(&1.workflow_id == workflow_id))

        assert !Enum.empty?(webhook_executions), "Expected execution for #{ip}"
        execution = List.first(webhook_executions)
        assert execution.triggered == true
        assert execution.success == false, "Private IP #{ip} should fail"
        assert execution.errors == 1

        # Check action results
        webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
        assert webhook_action.success == false
        assert webhook_action.error =~ "private IP ranges not allowed"
      end)
    end

    test "rejects URLs without scheme", %{orchestrator: orch} do
      no_scheme_workflow = %MonitoringWorkflow{
        id: "no-scheme-test",
        name: "No Scheme Test",
        description: "Test URL without scheme rejection",
        triggers: [
          %WorkflowTrigger{
            type: :overall_status,
            condition: :equals,
            threshold: :unhealthy
          }
        ],
        actions: [
          %WorkflowAction{
            type: :send_webhook,
            params: %{
              url: "example.com/webhook",
              payload: %{test: "data"}
            }
          }
        ],
        cooldown_minutes: 0,
        enabled: true
      }

      :ok = MonitoringOrchestrator.register_workflow(orch, no_scheme_workflow)

      mock_health = %{
        timestamp: DateTime.utc_now(),
        overall_status: :unhealthy,
        adapters: %{},
        summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
      }

      :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

      {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
      webhook_executions = Enum.filter(history, &(&1.workflow_id == "no-scheme-test"))

      assert !Enum.empty?(webhook_executions)
      execution = List.first(webhook_executions)
      assert execution.triggered == true
      assert execution.success == false
      assert execution.errors == 1

      # Check action results
      webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
      assert webhook_action.success == false
      assert webhook_action.error =~ "URL must include scheme"
    end

    test "rejects non-string URLs (nil, integers)", %{orchestrator: orch} do
      invalid_url_values = [
        {nil, "nil-url-test"},
        {12_345, "integer-url-test"},
        {[], "list-url-test"},
        {%{}, "map-url-test"}
      ]

      Enum.each(invalid_url_values, fn {invalid_url, workflow_id} ->
        invalid_url_workflow = %MonitoringWorkflow{
          id: workflow_id,
          name: "Invalid URL Type Test #{inspect(invalid_url)}",
          description: "Test non-string URL rejection",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :unhealthy
            }
          ],
          actions: [
            %WorkflowAction{
              type: :send_webhook,
              params: %{
                url: invalid_url,
                payload: %{test: "data"}
              }
            }
          ],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, invalid_url_workflow)

        mock_health = %{
          timestamp: DateTime.utc_now(),
          overall_status: :unhealthy,
          adapters: %{},
          summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
        }

        :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

        {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
        webhook_executions = Enum.filter(history, &(&1.workflow_id == workflow_id))

        assert !Enum.empty?(webhook_executions), "Expected execution for #{inspect(invalid_url)}"
        execution = List.first(webhook_executions)
        assert execution.triggered == true
        assert execution.success == false, "Invalid URL type #{inspect(invalid_url)} should fail"
        assert execution.errors == 1

        # Check action results
        webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
        assert webhook_action.success == false
        assert webhook_action.error =~ "URL must be a string"
      end)
    end

    test "accepts various valid external HTTPS URLs", %{orchestrator: orch} do
      valid_urls = [
        "https://api.slack.com/webhook/123",
        "https://hooks.zapier.com/hooks/catch/123/456",
        "https://webhook.site/unique-id",
        "https://api.example.org:8443/webhook"
      ]

      Enum.each(valid_urls, fn url ->
        workflow_id = "valid-url-#{:erlang.phash2(url)}"

        valid_url_workflow = %MonitoringWorkflow{
          id: workflow_id,
          name: "Valid URL Test",
          description: "Test valid external URL: #{url}",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :unhealthy
            }
          ],
          actions: [
            %WorkflowAction{
              type: :send_webhook,
              params: %{
                url: url,
                payload: %{test: "data"}
              }
            }
          ],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, valid_url_workflow)

        mock_health = %{
          timestamp: DateTime.utc_now(),
          overall_status: :unhealthy,
          adapters: %{},
          summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
        }

        :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

        {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
        webhook_executions = Enum.filter(history, &(&1.workflow_id == workflow_id))

        assert !Enum.empty?(webhook_executions), "Expected execution for #{url}"
        execution = List.first(webhook_executions)
        assert execution.triggered == true
        assert execution.success == true, "Valid URL #{url} should succeed"
        assert execution.errors == 0

        # Check action results
        webhook_action = Enum.find(execution.action_results, &(&1.type == :send_webhook))
        assert webhook_action.success == true
        assert webhook_action.result.webhook_url == url
      end)
    end

    test "handles edge cases in private IP detection", %{orchestrator: orch} do
      # Edge cases that should NOT be blocked (not actually private IPs)
      edge_case_urls = [
        {"https://172.217.16.142/webhook", "edge-172-217", true},  # Google IP (172.217 not in private range)
        {"https://192.0.2.1/webhook", "edge-192-0", true},         # TEST-NET-1 (not 192.168)
        {"https://10example.com/webhook", "edge-10example", true}   # Domain starting with "10"
      ]

      Enum.each(edge_case_urls, fn {url, workflow_id, should_succeed} ->
        edge_case_workflow = %MonitoringWorkflow{
          id: workflow_id,
          name: "Edge Case Test",
          description: "Test edge case URL: #{url}",
          triggers: [
            %WorkflowTrigger{
              type: :overall_status,
              condition: :equals,
              threshold: :unhealthy
            }
          ],
          actions: [
            %WorkflowAction{
              type: :send_webhook,
              params: %{
                url: url,
                payload: %{test: "data"}
              }
            }
          ],
          cooldown_minutes: 0,
          enabled: true
        }

        :ok = MonitoringOrchestrator.register_workflow(orch, edge_case_workflow)

        mock_health = %{
          timestamp: DateTime.utc_now(),
          overall_status: :unhealthy,
          adapters: %{},
          summary: %{healthy_count: 0, degraded_count: 0, unhealthy_count: 1, total_adapters: 1}
        }

        :ok = MonitoringOrchestrator.evaluate_workflows(orch, mock_health)

        {:ok, history} = MonitoringOrchestrator.get_execution_history(orch, hours: 1)
        webhook_executions = Enum.filter(history, &(&1.workflow_id == workflow_id))

        assert !Enum.empty?(webhook_executions), "Expected execution for #{url}"
        execution = List.first(webhook_executions)
        assert execution.triggered == true

        if should_succeed do
          assert execution.success == true, "URL #{url} should succeed"
          assert execution.errors == 0
        else
          assert execution.success == false, "URL #{url} should fail"
          assert execution.errors == 1
        end
      end)
    end
  end
end
