defmodule Prismatic.Autonomous.SelfEvolveOrchestratorTest do
  @moduledoc """
  Comprehensive Self-Evolve Cycle Tests

  ARCHER SUPREME rock-solid testing for the complete self-evolve loop:
  - GitLab webhook integration
  - 3NL intelligence layers (L1, L2, L3)
  - AIAD agent coordination
  - Error recovery and fallback mechanisms
  - Performance validation
  - End-to-end workflow validation

  Authority: ARCHER SUPREME | Framework: 3NL + AIAD + GitLab | Coverage: Complete cycle
  """

  use ExUnit.Case, async: false
  alias Prismatic.AIAD.GitLabCoordination
  alias Prismatic.Autonomous.SelfEvolveOrchestrator
  alias Prismatic.GitLab.WebhookHandler

  @moduletag :integration

  setup do
    # Start the orchestrator for testing
    {:ok, orchestrator_pid} = SelfEvolveOrchestrator.start_link([])

    # Start GitLab coordination
    {:ok, coordination_pid} = GitLabCoordination.start_link([])

    # Start webhook handler
    {:ok, webhook_pid} = WebhookHandler.start_link([])

    on_exit(fn ->
      if Process.alive?(orchestrator_pid), do: GenServer.stop(orchestrator_pid)
      if Process.alive?(coordination_pid), do: GenServer.stop(coordination_pid)
      if Process.alive?(webhook_pid), do: GenServer.stop(webhook_pid)
    end)

    %{
      orchestrator_pid: orchestrator_pid,
      coordination_pid: coordination_pid,
      webhook_pid: webhook_pid
    }
  end

  describe "Self-Evolve Orchestrator Initialization" do
    test "starts with correct initial state", %{orchestrator_pid: pid} do
      status = SelfEvolveOrchestrator.get_status()

      assert status.state == :idle
      assert status.evolution_cycles_completed >= 0
      assert status.last_3nl_analysis == nil
      assert status.active_gitlab_operations == []
      assert is_pid(pid)
    end

    test "accepts evolution triggers correctly" do
      # Test all supported evolution triggers
      triggers = [
        :webhook_push,
        :webhook_mr,
        :webhook_issue,
        :scheduled,
        :quality_degradation,
        :security_alert,
        :manual_override
      ]

      Enum.each(triggers, fn trigger ->
        context = %{trigger: trigger, test: true}
        {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(trigger, context)
        assert is_binary(evolution_id)
        assert String.starts_with?(evolution_id, "evo_")
      end)
    end
  end

  describe "3NL Intelligence Layer Integration" do
    test "L1 Logic validation integration" do
      trigger_context = %{
        trigger: :manual_override,
        test_mode: true,
        l1_validation_required: true
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:manual_override, trigger_context)

      # Wait for L1 validation to complete
      Process.sleep(2000)

      status = SelfEvolveOrchestrator.get_status()
      assert status.state in [:analyzing, :deciding, :executing, :idle]

      # Check that L1 validation was triggered
      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)
      assert evolution_data != nil
      assert evolution_data.phases.l1_validation != nil
    end

    test "L2 Learning analysis integration" do
      trigger_context = %{
        trigger: :manual_override,
        test_mode: true,
        l2_analysis_required: true,
        analysis_patterns: ["coverage_patterns", "performance_regression"]
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:manual_override, trigger_context)

      # Wait for L2 analysis to complete
      Process.sleep(3000)

      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)
      assert evolution_data.phases.l2_analysis != nil
      assert evolution_data.phases.l2_analysis.patterns_analyzed >= 2
    end

    test "L3 Language synthesis integration" do
      trigger_context = %{
        trigger: :manual_override,
        test_mode: true,
        l3_synthesis_required: true,
        gitlab_context: true
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:manual_override, trigger_context)

      # Wait for L3 synthesis to complete
      Process.sleep(3000)

      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)
      assert evolution_data.phases.l3_synthesis != nil
      assert evolution_data.phases.l3_synthesis.gitlab_response != nil
    end

    test "complete 3NL cycle integration" do
      trigger_context = %{
        trigger: :webhook_push,
        test_mode: true,
        full_3nl_cycle: true,
        gitlab_webhook: %{
          event: "push",
          branch: "main",
          commits: 3
        }
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:webhook_push, trigger_context)

      # Wait for complete 3NL cycle
      Process.sleep(5000)

      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)

      # Verify all 3NL layers were executed
      assert evolution_data.phases.l1_validation.status == :completed
      assert evolution_data.phases.l2_analysis.status == :completed
      assert evolution_data.phases.l3_synthesis.status == :completed

      # Verify layer integration
      assert evolution_data.phases.l2_analysis.l1_input != nil
      assert evolution_data.phases.l3_synthesis.l1_input != nil
      assert evolution_data.phases.l3_synthesis.l2_input != nil
    end
  end

  describe "AIAD Agent Coordination" do
    test "agent coordination for GitLab operations", %{coordination_pid: _pid} do
      # Test issue creation coordination
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Test Issue",
        description: "Integration test issue",
        labels: ["test", "integration"]
      })

      # Wait for operation to initialize
      Process.sleep(1000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)
      assert operation_status.id == operation_id
      assert operation_status.type == :issue_create
      assert operation_status.status in [:initializing, :phase_analysis_completed, :completed]
      assert not Enum.empty?(operation_status.assignments)
    end

    test "merge request coordination with quality gates" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:mr_review, %{
        merge_request_id: 123,
        source_branch: "feature/test-integration",
        target_branch: "main",
        quality_gates_required: true
      })

      Process.sleep(2000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)
      assert operation_status.type == :mr_review

      # Check that quality enforcement agents are assigned
      quality_agents = Enum.filter(operation_status.assignments, fn assignment ->
        assignment.agent_type in ["quality-enforce", "security-audit-specialist"]
      end)

      assert not Enum.empty?(quality_agents)
    end

    test "ARCHER SUPREME override coordination" do
      # First create a normal operation
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "production",
        priority: "normal"
      })

      # Trigger ARCHER SUPREME override
      {:ok, supreme_operation_id} = GitLabCoordination.archer_supreme_override(operation_id, %{
        reason: "critical_security_patch",
        authority: "supreme"
      })

      {:ok, supreme_status} = GitLabCoordination.get_operation_status(supreme_operation_id)

      # Verify SUPREME priority assignment
      assert supreme_status.status in [:supreme_priority, :supreme_completed]

      # Check that SUPREME agents are assigned
      supreme_agents = Enum.filter(supreme_status.assignments, fn assignment ->
        assignment.agent_type in ["archer-supreme", "supreme-coordinator"]
      end)

      assert not Enum.empty?(supreme_agents)

      # Verify priority levels
      Enum.each(supreme_status.assignments, fn assignment ->
        assert assignment.priority >= 800 # Supreme priority threshold
      end)
    end
  end

  describe "GitLab Webhook Integration" do
    test "webhook processing triggers self-evolve cycle", %{webhook_pid: _pid} do
      # Simulate GitLab push webhook
      webhook_payload = %{
        "object_kind" => "push",
        "event_name" => "push",
        "ref" => "refs/heads/main",
        "total_commits_count" => 2,
        "commits" => [
          %{
            "id" => "abc123",
            "message" => "feat: Add new feature",
            "added" => ["lib/new_feature.ex"],
            "modified" => ["mix.exs"],
            "removed" => []
          }
        ],
        "repository" => %{
          "name" => "prismatic-platform",
          "url" => "https://gitlab.com/test/repo"
        }
      }

      # Process webhook (this should trigger self-evolve cycle)
      :ok = WebhookHandler.process_webhook(:push, webhook_payload)

      # Wait for webhook processing and self-evolve trigger
      Process.sleep(3000)

      # Verify that self-evolve cycle was triggered
      status = SelfEvolveOrchestrator.get_status()
      assert status.evolution_cycles_completed > 0
    end

    test "merge request webhook integration" do
      mr_webhook_payload = %{
        "object_kind" => "merge_request",
        "event_name" => "merge_request",
        "object_attributes" => %{
          "id" => 456,
          "state" => "opened",
          "source_branch" => "feature/new-capability",
          "target_branch" => "main",
          "title" => "Add new capability",
          "description" => "This MR adds a new capability to the system"
        },
        "changes" => %{
          "files_count" => 5,
          "additions" => 234,
          "deletions" => 12
        }
      }

      :ok = WebhookHandler.process_webhook(:merge_request, mr_webhook_payload)

      Process.sleep(2000)

      # Check that MR coordination was triggered
      {:ok, active_operations} = GitLabCoordination.get_active_operations()

      mr_operations = Enum.filter(active_operations, fn op ->
        op.type in [:mr_review, :mr_create]
      end)

      assert not Enum.empty?(mr_operations)
    end

    test "issue webhook integration" do
      issue_webhook_payload = %{
        "object_kind" => "issue",
        "event_name" => "issue",
        "object_attributes" => %{
          "id" => 789,
          "state" => "opened",
          "title" => "Bug: System crashes on startup",
          "description" => "The system crashes when starting up",
          "labels" => ["bug", "critical"]
        }
      }

      :ok = WebhookHandler.process_webhook(:issue, issue_webhook_payload)

      Process.sleep(2000)

      # Verify issue coordination
      {:ok, active_operations} = GitLabCoordination.get_active_operations()

      issue_operations = Enum.filter(active_operations, fn op ->
        op.type in [:issue_create, :issue_update]
      end)

      assert not Enum.empty?(issue_operations)
    end
  end

  describe "Error Recovery and Fallback Mechanisms" do
    test "handles L1 validation failures gracefully" do
      # Trigger evolution with invalid context to cause L1 failure
      trigger_context = %{
        trigger: :manual_override,
        test_mode: true,
        force_l1_failure: true
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:manual_override, trigger_context)

      Process.sleep(3000)

      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)

      # Should have triggered error recovery
      assert evolution_data.error_recovery != nil
      assert evolution_data.error_recovery.l1_failure_handled == true
      assert evolution_data.fallback_executed == true
    end

    test "handles agent coordination failures" do
      # Trigger operation that will fail agent coordination
      result = GitLabCoordination.coordinate_operation(:invalid_operation, %{})

      assert {:error, _reason} = result
    end

    test "implements operation timeout handling" do
      # Create operation with very short timeout
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        timeout: 100, # 100ms timeout
        large_deployment: true # This would normally take longer
      })

      # Wait longer than timeout
      Process.sleep(500)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Operation should have been stopped or handled timeout
      assert operation_status.status in [:failed, :timeout, :stopped]
    end

    test "ARCHER SUPREME emergency stop" do
      # Create long-running operation
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:repository_analyze, %{
        full_analysis: true,
        deep_scan: true
      })

      Process.sleep(500) # Let it start

      # Emergency stop
      :ok = GitLabCoordination.stop_operation(operation_id)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)
      assert operation_status.status == :stopped
    end
  end

  describe "Performance Validation" do
    test "measures self-evolve cycle performance" do
      start_time = System.monotonic_time(:millisecond)

      trigger_context = %{
        trigger: :performance_test,
        test_mode: true,
        measure_performance: true
      }

      {:ok, evolution_id} = SelfEvolveOrchestrator.trigger_evolution(:performance_test, trigger_context)

      # Wait for completion
      Process.sleep(5000)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)

      # Performance validations
      assert duration < 10_000 # Should complete within 10 seconds
      assert evolution_data.performance_metrics != nil
      assert evolution_data.performance_metrics.total_duration < 10_000
    end

    test "validates agent coordination performance" do
      {:ok, metrics_before} = GitLabCoordination.get_performance_metrics()

      # Execute multiple operations
      operations = Enum.map(1..5, fn i ->
        {:ok, op_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
          title: "Performance Test Issue #{i}",
          test_mode: true
        })
        op_id
      end)

      # Wait for operations to complete
      Process.sleep(3000)

      {:ok, metrics_after} = GitLabCoordination.get_performance_metrics()

      # Performance should be tracked
      assert metrics_after.operations_total >= metrics_before.operations_total + 5

      # Check individual operation performance
      Enum.each(operations, fn operation_id ->
        {:ok, status} = GitLabCoordination.get_operation_status(operation_id)
        assert status.duration < 5000 # Should complete within 5 seconds
      end)
    end

    test "validates webhook processing performance" do
      start_time = System.monotonic_time(:millisecond)

      # Process multiple webhooks rapidly
      webhooks = [
        {:push, %{"object_kind" => "push", "total_commits_count" => 1}},
        {:issue, %{"object_kind" => "issue", "object_attributes" => %{"state" => "opened"}}},
        {:merge_request, %{"object_kind" => "merge_request", "object_attributes" => %{"state" => "opened"}}}
      ]

      Enum.each(webhooks, fn {type, payload} ->
        :ok = WebhookHandler.process_webhook(type, payload)
      end)

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      # All webhooks should be processed quickly
      assert processing_time < 1000 # Within 1 second
    end
  end

  describe "End-to-End Workflow Validation" do
    test "complete GitLab issue self-evolve cycle" do
      # Step 1: Create GitLab issue via webhook
      issue_payload = %{
        "object_kind" => "issue",
        "object_attributes" => %{
          "id" => 999,
          "state" => "opened",
          "title" => "E2E Test: Implement new feature",
          "description" => "Full end-to-end test of self-evolve cycle",
          "labels" => ["enhancement", "test"]
        }
      }

      :ok = WebhookHandler.process_webhook(:issue, issue_payload)

      # Step 2: Wait for self-evolve cycle to process
      Process.sleep(5000)

      # Step 3: Verify that all components were triggered
      status = SelfEvolveOrchestrator.get_status()
      assert status.evolution_cycles_completed > 0

      {:ok, active_operations} = GitLabCoordination.get_active_operations()
      issue_ops = Enum.filter(active_operations, fn op -> op.type in [:issue_create, :issue_update] end)
      assert not Enum.empty?(issue_ops)

      # Step 4: Verify 3NL processing occurred
      latest_evolution = SelfEvolveOrchestrator.get_latest_evolution()
      assert latest_evolution.phases.l1_validation.status == :completed
      assert latest_evolution.phases.l2_analysis.status == :completed
      assert latest_evolution.phases.l3_synthesis.status == :completed

      # Step 5: Verify GitLab response was generated
      assert latest_evolution.gitlab_response != nil
      assert latest_evolution.gitlab_response.issue_processed == true
    end

    test "merge request quality gate workflow" do
      # Step 1: MR created webhook
      mr_payload = %{
        "object_kind" => "merge_request",
        "object_attributes" => %{
          "id" => 777,
          "state" => "opened",
          "source_branch" => "feature/e2e-test",
          "target_branch" => "main",
          "title" => "E2E: Quality gate validation"
        }
      }

      :ok = WebhookHandler.process_webhook(:merge_request, mr_payload)

      # Step 2: Wait for processing
      Process.sleep(6000)

      # Step 3: Verify quality gates were triggered
      {:ok, active_operations} = GitLabCoordination.get_active_operations()

      mr_ops = Enum.filter(active_operations, fn op -> op.type == :mr_review end)
      assert not Enum.empty?(mr_ops)

      mr_operation = List.first(mr_ops)
      {:ok, mr_status} = GitLabCoordination.get_operation_status(mr_operation.id)

      # Verify quality gate agents were assigned
      quality_agents = Enum.filter(mr_status.assignments, fn a ->
        a.agent_type in ["quality-enforce", "code-review-automation-agent", "security-audit-specialist"]
      end)

      assert length(quality_agents) >= 2

      # Verify phases include quality checks
      quality_phases = Enum.filter(mr_status.phases, fn phase ->
        phase.name in ["security_check", "quality_check", "code_analysis"]
      end)

      assert length(quality_phases) >= 2
    end

    test "deployment coordination with rollback readiness" do
      # Step 1: Trigger deployment
      {:ok, deploy_op_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "production",
        version: "v1.2.3",
        rollback_required: true
      })

      # Step 2: Wait for deployment coordination
      Process.sleep(4000)

      {:ok, deploy_status} = GitLabCoordination.get_operation_status(deploy_op_id)

      # Step 3: Verify deployment phases
      expected_phases = ["pre_deployment", "deployment", "verification", "rollback_ready"]

      Enum.each(expected_phases, fn expected_phase ->
        phase_exists = Enum.any?(deploy_status.phases, fn phase ->
          phase.name == expected_phase
        end)
        assert phase_exists, "Missing deployment phase: #{expected_phase}"
      end)

      # Step 4: Verify rollback specialist is assigned
      rollback_agents = Enum.filter(deploy_status.assignments, fn a ->
        a.agent_type == "deployment-rollback-specialist"
      end)

      assert not Enum.empty?(rollback_agents)

      # Step 5: Verify deployment health monitoring
      health_agents = Enum.filter(deploy_status.assignments, fn a ->
        a.agent_type == "deployment-health-monitor"
      end)

      assert not Enum.empty?(health_agents)
    end
  end

  describe "Rock-Solid Validation" do
    test "NO MERCY, NO DOUBTS - comprehensive system validation" do
      # This test validates the entire system under stress conditions

      # Step 1: Multiple concurrent operations
      operations = Enum.map(1..10, fn i ->
        operation_type = Enum.random([:issue_create, :mr_review, :repository_analyze])
        {:ok, op_id} = GitLabCoordination.coordinate_operation(operation_type, %{
          test_id: i,
          concurrent_test: true
        })
        op_id
      end)

      # Step 2: Multiple self-evolve triggers
      evolution_ids = Enum.map(1..5, fn i ->
        trigger = Enum.random([:webhook_push, :webhook_mr, :manual_override])
        {:ok, evo_id} = SelfEvolveOrchestrator.trigger_evolution(trigger, %{
          test_id: i,
          stress_test: true
        })
        evo_id
      end)

      # Step 3: Wait for all operations to complete
      Process.sleep(10_000)

      # Step 4: Validate all operations completed successfully
      Enum.each(operations, fn operation_id ->
        {:ok, status} = GitLabCoordination.get_operation_status(operation_id)
        assert status.status in [:completed, :supreme_completed],
          "Operation #{operation_id} failed with status: #{status.status}"
      end)

      # Step 5: Validate all evolutions completed
      Enum.each(evolution_ids, fn evolution_id ->
        evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)
        assert evolution_data.status in [:completed, :supreme_completed],
          "Evolution #{evolution_id} failed with status: #{evolution_data.status}"
      end)

      # Step 6: System health validation
      orchestrator_status = SelfEvolveOrchestrator.get_status()
      assert orchestrator_status.state == :idle, "Orchestrator not in idle state after operations"

      {:ok, coordination_metrics} = GitLabCoordination.get_performance_metrics()
      success_rate = coordination_metrics.operations_successful / coordination_metrics.operations_total
      assert success_rate >= 0.95, "Success rate below 95%: #{success_rate}"

      # Step 7: No memory leaks or resource exhaustion
      {:ok, active_operations} = GitLabCoordination.get_active_operations()
      assert Enum.empty?(active_operations), "Operations still active after completion"
    end

    test "error recovery under extreme conditions" do
      # Test system resilience under failure conditions

      # Trigger multiple failures simultaneously
      failure_contexts = [
        %{trigger: :manual_override, force_l1_failure: true},
        %{trigger: :webhook_push, force_l2_failure: true},
        %{trigger: :webhook_mr, force_l3_failure: true},
        %{trigger: :manual_override, force_agent_failure: true},
        %{trigger: :webhook_issue, force_timeout: true}
      ]

      evolution_ids = Enum.map(failure_contexts, fn context ->
        {:ok, evo_id} = SelfEvolveOrchestrator.trigger_evolution(context.trigger, context)
        evo_id
      end)

      # Wait for error recovery
      Process.sleep(8000)

      # Verify system recovered from all failures
      status = SelfEvolveOrchestrator.get_status()
      assert status.state == :idle, "System not recovered to idle state"

      # Verify error recovery was triggered for each failure
      Enum.each(evolution_ids, fn evolution_id ->
        evolution_data = SelfEvolveOrchestrator.get_evolution_details(evolution_id)
        assert evolution_data.error_recovery != nil, "Error recovery not triggered for #{evolution_id}"
      end)

      # Verify system can still process normal operations after recovery
      {:ok, test_op_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Post-recovery test",
        recovery_validation: true
      })

      Process.sleep(2000)

      {:ok, test_status} = GitLabCoordination.get_operation_status(test_op_id)
      assert test_status.status in [:completed, :initializing, :phase_analysis_completed],
        "System not functional after error recovery"
    end
  end
end
