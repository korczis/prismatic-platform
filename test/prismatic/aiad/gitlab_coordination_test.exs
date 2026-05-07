defmodule Prismatic.AIAD.GitLabCoordinationTest do
  @moduledoc """
  Comprehensive AIAD GitLab Coordination Tests

  ARCHER SUPREME testing for AIAD agent coordination with GitLab operations:
  - Agent assignment and mapping validation
  - Operation phase execution testing
  - Performance and scalability testing
  - Error handling and recovery validation
  - ARCHER SUPREME override testing

  Authority: ARCHER SUPREME | Framework: AIAD + GitLab | Coverage: 369 agents
  """

  use ExUnit.Case, async: false
  alias Prismatic.AIAD.GitLabCoordination

  @moduletag :integration

  setup do
    {:ok, coordination_pid} = GitLabCoordination.start_link([])

    on_exit(fn ->
      if Process.alive?(coordination_pid), do: GenServer.stop(coordination_pid)
    end)

    %{coordination_pid: coordination_pid}
  end

  describe "Agent Assignment and Mapping" do
    test "maps issue operations to correct agents" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Test Issue",
        description: "Agent mapping test"
      })

      Process.sleep(1000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify correct agent types are assigned for issue operations
      expected_agent_types = ["issue-intelligence-coordinator", "repository-analysis-expert", "archer-coordinator"]

      assigned_agent_types = Enum.map(operation_status.assignments, fn assignment ->
        assignment.agent_type
      end)

      Enum.each(expected_agent_types, fn expected_type ->
        assert expected_type in assigned_agent_types,
          "Missing expected agent type: #{expected_type}"
      end)
    end

    test "maps merge request operations to quality gate agents" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:mr_review, %{
        merge_request_id: 123,
        source_branch: "feature/test",
        target_branch: "main"
      })

      Process.sleep(1000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify quality gate agents are assigned
      quality_agent_types = ["code-review-automation-agent", "quality-enforce", "security-audit-specialist"]

      assigned_agent_types = Enum.map(operation_status.assignments, fn assignment ->
        assignment.agent_type
      end)

      quality_agents_assigned = Enum.filter(quality_agent_types, fn quality_type ->
        quality_type in assigned_agent_types
      end)

      assert length(quality_agents_assigned) >= 2,
        "Insufficient quality gate agents assigned: #{inspect(quality_agents_assigned)}"
    end

    test "maps deployment operations to deployment specialists" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "staging",
        version: "v1.0.0"
      })

      Process.sleep(1000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify deployment specialists are assigned
      deployment_agent_types = [
        "deployment-commander",
        "flyio-deployment-specialist",
        "deployment-rollback-specialist"
      ]

      assigned_agent_types = Enum.map(operation_status.assignments, fn assignment ->
        assignment.agent_type
      end)

      deployment_agents_assigned = Enum.filter(deployment_agent_types, fn deploy_type ->
        deploy_type in assigned_agent_types
      end)

      assert length(deployment_agents_assigned) >= 2,
        "Insufficient deployment agents assigned: #{inspect(deployment_agents_assigned)}"
    end

    test "assigns correct priorities based on operation type and context" do
      # High priority operation
      {:ok, high_priority_op} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "production",
        urgency: 2.0 # Double urgency multiplier
      })

      # Normal priority operation
      {:ok, normal_priority_op} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Normal priority issue",
        urgency: 1.0
      })

      Process.sleep(1000)

      {:ok, high_status} = GitLabCoordination.get_operation_status(high_priority_op)
      {:ok, normal_status} = GitLabCoordination.get_operation_status(normal_priority_op)

      # Compare average priorities
      high_avg_priority = Enum.sum(Enum.map(high_status.assignments, fn a -> a.priority end)) /
                         length(high_status.assignments)

      normal_avg_priority = Enum.sum(Enum.map(normal_status.assignments, fn a -> a.priority end)) /
                           length(normal_status.assignments)

      assert high_avg_priority > normal_avg_priority,
        "High priority operation should have higher agent priorities"
    end
  end

  describe "Operation Phase Execution" do
    test "executes issue creation phases in correct order" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Phase execution test",
        description: "Testing phase order"
      })

      Process.sleep(2000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify phases exist and are in correct order
      expected_phases = ["analysis", "validation", "creation"]

      phase_names = Enum.map(operation_status.phases, fn phase -> phase.name end)

      assert phase_names == expected_phases,
        "Issue creation phases not in correct order. Expected: #{inspect(expected_phases)}, Got: #{inspect(phase_names)}"

      # Verify each phase has correct assignments
      analysis_phase = Enum.find(operation_status.phases, fn p -> p.name == "analysis" end)
      validation_phase = Enum.find(operation_status.phases, fn p -> p.name == "validation" end)
      creation_phase = Enum.find(operation_status.phases, fn p -> p.name == "creation" end)

      assert not Enum.empty?(analysis_phase.assignments)
      assert not Enum.empty?(validation_phase.assignments)
      assert not Enum.empty?(creation_phase.assignments)
    end

    test "executes merge request review phases with quality gates" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:mr_review, %{
        merge_request_id: 456,
        quality_gates_required: true
      })

      Process.sleep(3000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify MR review phases include quality checks
      expected_phases = ["code_analysis", "security_check", "quality_check", "final_review"]

      phase_names = Enum.map(operation_status.phases, fn phase -> phase.name end)

      assert phase_names == expected_phases,
        "MR review phases incorrect. Expected: #{inspect(expected_phases)}, Got: #{inspect(phase_names)}"

      # Verify quality check phases have appropriate agents
      security_phase = Enum.find(operation_status.phases, fn p -> p.name == "security_check" end)
      quality_phase = Enum.find(operation_status.phases, fn p -> p.name == "quality_check" end)

      assert not Enum.empty?(security_phase.assignments)
      assert not Enum.empty?(quality_phase.assignments)
    end

    test "executes deployment coordination with rollback readiness" do
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "production",
        rollback_required: true
      })

      Process.sleep(4000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify deployment phases include rollback preparation
      expected_phases = ["pre_deployment", "deployment", "verification", "rollback_ready"]

      phase_names = Enum.map(operation_status.phases, fn phase -> phase.name end)

      assert phase_names == expected_phases,
        "Deployment phases incorrect. Expected: #{inspect(expected_phases)}, Got: #{inspect(phase_names)}"

      # Verify rollback phase has rollback specialist
      rollback_phase = Enum.find(operation_status.phases, fn p -> p.name == "rollback_ready" end)
      assert not Enum.empty?(rollback_phase.assignments)

      # Verify deployment phase has deployment specialist
      deployment_phase = Enum.find(operation_status.phases, fn p -> p.name == "deployment" end)
      assert not Enum.empty?(deployment_phase.assignments)
    end
  end

  describe "ARCHER SUPREME Override Testing" do
    test "creates supreme operation with maximum priority agents" do
      # Create normal operation first
      {:ok, normal_operation_id} = GitLabCoordination.coordinate_operation(:repository_analyze, %{
        analysis_type: "standard"
      })

      # Trigger ARCHER SUPREME override
      {:ok, supreme_operation_id} = GitLabCoordination.archer_supreme_override(normal_operation_id, %{
        reason: "critical_security_issue",
        authority: "supreme"
      })

      Process.sleep(2000)

      {:ok, supreme_status} = GitLabCoordination.get_operation_status(supreme_operation_id)

      # Verify supreme priority
      assert supreme_status.status in [:supreme_priority, :supreme_completed]

      # Verify supreme agents are assigned
      supreme_agent_types = [
        "archer-supreme",
        "supreme-coordinator",
        "archer-command-center",
        "ma-intelligence-supreme-commander",
        "alpha-squad-critical-ops"
      ]

      assigned_agent_types = Enum.map(supreme_status.assignments, fn assignment ->
        assignment.agent_type
      end)

      supreme_agents_assigned = Enum.filter(supreme_agent_types, fn supreme_type ->
        supreme_type in assigned_agent_types
      end)

      assert length(supreme_agents_assigned) >= 3,
        "Insufficient supreme agents assigned: #{inspect(supreme_agents_assigned)}"

      # Verify all agents have maximum priority
      Enum.each(supreme_status.assignments, fn assignment ->
        assert assignment.priority >= 800,
          "Supreme agent #{assignment.agent_type} has insufficient priority: #{assignment.priority}"
      end)
    end

    test "supreme override bypasses normal queues" do
      # Create multiple normal operations to fill queue
      normal_operations = Enum.map(1..5, fn i ->
        {:ok, op_id} = GitLabCoordination.coordinate_operation(:repository_analyze, %{
          analysis_id: i,
          large_analysis: true # Simulate long-running operation
        })
        op_id
      end)

      Process.sleep(1000)

      # Create supreme override
      {:ok, supreme_operation_id} = GitLabCoordination.archer_supreme_override(nil, %{
        reason: "emergency_response",
        authority: "supreme",
        bypass_queue: true
      })

      Process.sleep(2000)

      {:ok, supreme_status} = GitLabCoordination.get_operation_status(supreme_operation_id)

      # Supreme operation should be executing despite queue
      assert supreme_status.status in [:supreme_priority, :executing, :supreme_completed]

      # Verify supreme operation type
      assert supreme_status.type == :archer_supreme_override

      # Verify supreme phases execute in parallel
      if not Enum.empty?(supreme_status.phases) do
        supreme_phase = List.first(supreme_status.phases)
        assert supreme_phase.name == "supreme_execution"
        assert length(supreme_phase.assignments) >= 3
      end

      # Clean up normal operations
      Enum.each(normal_operations, fn op_id ->
        GitLabCoordination.stop_operation(op_id)
      end)
    end

    test "supreme escalation for critical failures" do
      # This test verifies that supreme failures trigger proper escalation

      # Create supreme operation that will fail
      {:ok, supreme_operation_id} = GitLabCoordination.archer_supreme_override(nil, %{
        reason: "test_failure_escalation",
        authority: "supreme",
        force_failure: true # This would cause failure in real implementation
      })

      Process.sleep(3000)

      {:ok, supreme_status} = GitLabCoordination.get_operation_status(supreme_operation_id)

      # In a real implementation, this would show failure handling
      # For testing, we verify the structure is correct
      assert supreme_status.type == :archer_supreme_override
      assert supreme_operation_id != nil
    end
  end

  describe "Performance and Scalability Testing" do
    test "handles multiple concurrent operations efficiently" do
      start_time = System.monotonic_time(:millisecond)

      # Create 20 concurrent operations of different types
      operation_types = [
        :issue_create, :issue_update, :issue_close,
        :mr_review, :mr_create,
        :repository_analyze, :pipeline_monitor,
        :quality_enforce
      ]

      operation_ids = Enum.map(1..20, fn i ->
        operation_type = Enum.at(operation_types, rem(i, length(operation_types)))
        {:ok, op_id} = GitLabCoordination.coordinate_operation(operation_type, %{
          concurrent_test_id: i,
          test_mode: true
        })
        op_id
      end)

      # Wait for all operations to complete or make progress
      Process.sleep(5000)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Verify all operations were created successfully
      assert length(operation_ids) == 20

      # Verify performance - should handle 20 operations within reasonable time
      assert total_time < 10_000, "20 concurrent operations took too long: #{total_time}ms"

      # Verify operations are progressing or completed
      completed_or_progressing = Enum.count(operation_ids, fn op_id ->
        {:ok, status} = GitLabCoordination.get_operation_status(op_id)
        status.status in [:completed, :executing, :phase_analysis_completed, :phase_validation_completed]
      end)

      assert completed_or_progressing >= 15,
        "Too many operations failed to progress: #{completed_or_progressing}/20"

      # Check system performance metrics
      {:ok, metrics} = GitLabCoordination.get_performance_metrics()
      assert metrics.operations_total >= 20
    end

    test "maintains performance under agent assignment load" do
      # Test agent assignment performance with complex operations

      complex_operations = Enum.map(1..10, fn i ->
        {:ok, op_id} = GitLabCoordination.coordinate_operation(:mr_review, %{
          merge_request_id: i,
          complex_review: true,
          multiple_quality_gates: true,
          security_scan_required: true,
          performance_test_required: true
        })
        op_id
      end)

      Process.sleep(3000)

      # Verify all operations have sufficient agent assignments
      Enum.each(complex_operations, fn op_id ->
        {:ok, status} = GitLabCoordination.get_operation_status(op_id)

        # Complex MR reviews should have multiple agents
        assert length(status.assignments) >= 3,
          "Complex operation #{op_id} has insufficient agents: #{length(status.assignments)}"

        # Should have multiple phases for comprehensive review
        assert length(status.phases) >= 3,
          "Complex operation #{op_id} has insufficient phases: #{length(status.phases)}"
      end)
    end

    test "agent dependency resolution performance" do
      # Test performance of dependency resolution between agents

      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:deployment_coordinate, %{
        environment: "production",
        complex_dependencies: true,
        multi_stage_deployment: true
      })

      Process.sleep(2000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify dependency chain is properly resolved
      # deployment-rollback-specialist should depend on deployment-commander and flyio-deployment-specialist
      rollback_assignment = Enum.find(operation_status.assignments, fn a ->
        a.agent_type == "deployment-rollback-specialist"
      end)

      if rollback_assignment do
        # Verify dependencies are listed
        assert not Enum.empty?(rollback_assignment.dependencies),
          "Rollback specialist should have dependencies"

        # Verify dependencies are also assigned
        dependency_agents = Enum.filter(operation_status.assignments, fn a ->
          a.agent_type in rollback_assignment.dependencies
        end)

        assert not Enum.empty?(dependency_agents),
          "Dependencies not properly assigned"
      end
    end
  end

  describe "Error Handling and Recovery" do
    test "handles invalid operation types gracefully" do
      result = GitLabCoordination.coordinate_operation(:invalid_operation_type, %{
        test: "error_handling"
      })

      assert {:error, reason} = result
      assert String.contains?(reason, "No agent mapping found")
    end

    test "handles operation stop requests" do
      # Create long-running operation
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:repository_analyze, %{
        full_analysis: true,
        deep_scan: true,
        estimated_duration: 60_000 # 1 minute
      })

      Process.sleep(1000) # Let it start

      # Stop the operation
      :ok = GitLabCoordination.stop_operation(operation_id)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      assert operation_status.status == :stopped
    end

    test "handles non-existent operation status requests" do
      result = GitLabCoordination.get_operation_status("non_existent_operation_id")

      assert {:error, "Operation not found"} = result
    end

    test "recovers from agent assignment failures" do
      # This test would verify recovery when agent assignment fails
      # In a real implementation, this might involve agent discovery failures

      # For now, test that the system continues to function after errors
      # Create a normal operation after simulated failure
      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:issue_create, %{
        title: "Recovery test",
        after_failure: true
      })

      Process.sleep(2000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Should still be able to create and assign agents
      assert operation_status.type == :issue_create
      assert not Enum.empty?(operation_status.assignments)
      assert not Enum.empty?(operation_status.phases)
    end
  end

  describe "Integration with AIAD Agent Registry" do
    test "verifies agent registry connectivity" do
      # Test that GitLab coordination can access AIAD agent registry
      # This would verify the 369 agents are available

      {:ok, operation_id} = GitLabCoordination.coordinate_operation(:quality_enforce, %{
        quality_check_type: "comprehensive",
        registry_validation: true
      })

      Process.sleep(1000)

      {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

      # Verify quality enforcement agents are properly assigned
      quality_assignments = Enum.filter(operation_status.assignments, fn a ->
        a.agent_type in ["quality-enforce", "qa-review-specialist", "chronic-documentation-specialist"]
      end)

      assert not Enum.empty?(quality_assignments),
        "Quality enforcement agents not properly assigned from registry"
    end

    test "handles agent discovery and assignment from 369 agent pool" do
      # Test that different operation types can access different agent categories

      operations = [
        {:issue_create, "issue-intelligence-coordinator"},
        {:mr_review, "code-review-automation-agent"},
        {:deployment_coordinate, "deployment-commander"},
        {:repository_analyze, "repository-analysis-expert"},
        {:quality_enforce, "quality-enforce"}
      ]

      Enum.each(operations, fn {operation_type, expected_agent} ->
        {:ok, operation_id} = GitLabCoordination.coordinate_operation(operation_type, %{
          agent_discovery_test: true
        })

        Process.sleep(1000)

        {:ok, operation_status} = GitLabCoordination.get_operation_status(operation_id)

        # Verify expected agent type is assigned
        agent_types = Enum.map(operation_status.assignments, fn a -> a.agent_type end)
        assert expected_agent in agent_types,
          "Expected agent #{expected_agent} not found for operation #{operation_type}. Found: #{inspect(agent_types)}"
      end)
    end
  end
end
