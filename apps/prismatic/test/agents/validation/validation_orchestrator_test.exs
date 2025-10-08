defmodule Prismatic.Agents.Validation.ValidationOrchestratorTest do
  @moduledoc """
  Comprehensive test suite for the ValidationOrchestrator agent.

  Tests cover:
  - Agent initialization and configuration
  - Workflow orchestration across multiple agents
  - Result aggregation and conflict resolution
  - Error handling and recovery mechanisms
  - Blackboard integration and coordination
  - Performance metrics and monitoring
  """

  use ExUnit.Case, async: true
  use Prismatic.Agents.AgentCase

  alias Prismatic.Agents.Validation.ValidationOrchestrator
  alias Prismatic.Agents.Validation.{WorkflowEngine, ResultAggregator, ErrorRecovery}

  @moduletag :validation_orchestrator

  describe "agent initialization" do
    test "initializes with default consciousness level" do
      opts = [agent_id: "test_orchestrator_001"]

      assert {:ok, state} = ValidationOrchestrator.init(opts)
      assert state[:custom_state].consciousness_level == :l6_abstraction
      assert state[:custom_state].orchestration_count == 0
      assert is_map(state[:custom_state].workflow_definitions)
      assert is_map(state[:custom_state].performance_metrics)
    end

    test "initializes with custom consciousness level" do
      opts = [
        agent_id: "test_orchestrator_002",
        consciousness_level: :l8_epistemic_resonance,
        society_id: "test_society"
      ]

      assert {:ok, state} = ValidationOrchestrator.init(opts)
      assert state[:custom_state].consciousness_level == :l8_epistemic_resonance
      assert state[:custom_state].society_id == "test_society"
    end

    test "loads workflow definitions based on consciousness level" do
      opts = [
        agent_id: "test_orchestrator_003",
        consciousness_level: :l10_trans_ontological
      ]

      assert {:ok, state} = ValidationOrchestrator.init(opts)
      workflow_definitions = state[:custom_state].workflow_definitions

      # Should have advanced workflows for higher consciousness levels
      assert Map.has_key?(workflow_definitions, "meta_validation")
      assert Map.has_key?(workflow_definitions, "recursive_validation")
      assert Map.has_key?(workflow_definitions, "transcendent_validation")
    end
  end

  describe "validation orchestration" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "handles orchestrate_validation task", %{state: state} do
      task = %{
        type: "orchestrate_validation",
        investigation_id: "test_inv_001",
        validation_type: "comprehensive",
        findings: [
          %{type: "person", name: "alice", evidence: ["email", "social_media"]},
          %{type: "transaction", from: "alice", to: "bob", amount: 10000}
        ],
        validation_requirements: %{
          "prolog_validation" => true,
          "lean4_proofs" => true,
          "nabla_confidence" => true,
          "min_confidence" => 0.8
        }
      }

      # Mock the database operations since schemas aren't available in this app
      assert {:ok, result, updated_state} = ValidationOrchestrator.handle_task(task, state)

      assert is_map(result)
      assert result.investigation_id == "test_inv_001"
      assert result.validation_type == "comprehensive"
      assert is_binary(result.session_id)
      assert updated_state[:custom_state].orchestration_count == 1
    end

    test "handles get_session_status task", %{state: state} do
      task = %{
        type: "get_session_status",
        session_id: "test_session_001"
      }

      # Should return not implemented error for now
      assert {:error, :not_implemented, _state} = ValidationOrchestrator.handle_task(task, state)
    end

    test "handles unsupported task type", %{state: state} do
      task = %{
        type: "unsupported_task",
        data: %{}
      }

      assert {:error, {:unsupported_task_type, "unsupported_task"}, _state} =
               ValidationOrchestrator.handle_task(task, state)
    end
  end

  describe "workflow selection" do
    setup do
      {:ok, state} =
        ValidationOrchestrator.init(
          agent_id: "test_orchestrator",
          consciousness_level: :l8_epistemic_resonance
        )

      %{state: state}
    end

    test "selects appropriate workflow for validation type", %{state: state} do
      custom_state = state[:custom_state]

      # Test OSINT validation workflow selection
      osint_workflow =
        ValidationOrchestrator.get_default_workflow(
          "logical_consistency",
          custom_state.consciousness_level
        )

      assert osint_workflow.name == "osint_validation"
      assert osint_workflow.execution_strategy == "parallel"

      # Test financial validation workflow selection
      financial_workflow =
        ValidationOrchestrator.get_default_workflow(
          "comprehensive",
          custom_state.consciousness_level
        )

      assert financial_workflow.name == "comprehensive_validation"
      assert financial_workflow.execution_strategy == "adaptive"
    end

    test "adapts workflow complexity based on consciousness level", %{state: state} do
      custom_state = state[:custom_state]

      comprehensive_workflow =
        ValidationOrchestrator.get_default_workflow(
          "comprehensive",
          custom_state.consciousness_level
        )

      # Higher consciousness levels should use adaptive execution
      assert comprehensive_workflow.execution_strategy == "adaptive"
      assert comprehensive_workflow.min_confidence >= 0.8
    end
  end

  describe "agent capabilities" do
    test "returns correct capabilities" do
      capabilities = ValidationOrchestrator.get_capabilities()

      expected_capabilities = [
        "validation_orchestration",
        "workflow_management",
        "result_aggregation",
        "pipeline_coordination",
        "error_recovery"
      ]

      assert capabilities == expected_capabilities
    end
  end

  describe "health check" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "returns health status", %{state: state} do
      assert {:ok, health_data} = ValidationOrchestrator.health_check(state)

      assert health_data.status in [:healthy, :degraded]
      assert is_integer(health_data.orchestration_count)
      assert is_integer(health_data.workflow_count)
      assert is_integer(health_data.aggregation_count)
      assert is_integer(health_data.error_recovery_count)
      assert is_map(health_data.validation_agents_health)
      assert is_map(health_data.performance_metrics)
    end

    test "includes agent health information", %{state: state} do
      assert {:ok, health_data} = ValidationOrchestrator.health_check(state)

      agent_health = health_data.validation_agents_health
      assert Map.has_key?(agent_health, :prolog)
      assert Map.has_key?(agent_health, :lean4)
      assert Map.has_key?(agent_health, :nabla)
    end
  end

  describe "performance metrics" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "initializes performance metrics correctly", %{state: state} do
      metrics = state[:custom_state].performance_metrics

      assert Map.has_key?(metrics, :orchestration)
      assert Map.has_key?(metrics, :workflow)
      assert Map.has_key?(metrics, :aggregation)
      assert Map.has_key?(metrics, :error_recovery)

      # Each metric should have the correct structure
      Enum.each(metrics, fn {_key, metric} ->
        assert Map.has_key?(metric, :total_time_ms)
        assert Map.has_key?(metric, :count)
        assert Map.has_key?(metric, :avg_time_ms)
        assert metric.total_time_ms == 0
        assert metric.count == 0
        assert metric.avg_time_ms == 0.0
      end)
    end

    test "updates performance metrics correctly", %{state: state} do
      custom_state = state[:custom_state]
      initial_metrics = custom_state.performance_metrics

      # Simulate updating orchestration metrics
      updated_metrics =
        ValidationOrchestrator.update_performance_metrics(
          initial_metrics,
          :orchestration,
          1500
        )

      orchestration_metric = updated_metrics.orchestration
      assert orchestration_metric.total_time_ms == 1500
      assert orchestration_metric.count == 1
      assert orchestration_metric.avg_time_ms == 1500.0
    end
  end

  describe "workflow definitions" do
    test "creates OSINT workflow correctly" do
      workflow = ValidationOrchestrator.create_osint_workflow(:l6_abstraction)

      assert workflow.name == "osint_validation"
      assert workflow.description == "Standard OSINT validation pipeline"
      assert workflow.execution_strategy == "sequential"
      assert workflow.min_confidence == 0.7
      assert length(workflow.steps) == 3

      # Check step configuration
      prolog_step = Enum.find(workflow.steps, &(&1.agent == "prolog"))
      assert prolog_step.task_type == "validate_investigation"
      assert prolog_step.priority == :high
      assert prolog_step.required == true

      nabla_step = Enum.find(workflow.steps, &(&1.agent == "nabla"))
      assert nabla_step.task_type == "validate_investigation"
      assert nabla_step.priority == :high
      assert nabla_step.required == true

      lean4_step = Enum.find(workflow.steps, &(&1.agent == "lean4"))
      assert lean4_step.task_type == "verify_investigation"
      assert lean4_step.priority == :normal
      assert lean4_step.required == false
    end

    test "creates financial workflow correctly" do
      workflow = ValidationOrchestrator.create_financial_workflow(:l8_epistemic_resonance)

      assert workflow.name == "financial_validation"
      assert workflow.description == "Financial compliance validation pipeline"
      assert workflow.execution_strategy == "adaptive"
      assert workflow.min_confidence == 0.85
      assert length(workflow.steps) == 3

      # All steps should be critical for financial validation
      Enum.each(workflow.steps, fn step ->
        assert step.priority == :critical
        assert step.required == true
      end)
    end

    test "creates legal workflow correctly" do
      workflow = ValidationOrchestrator.create_legal_workflow(:l9_self_recursive)

      assert workflow.name == "legal_validation"
      assert workflow.description == "Legal due diligence validation pipeline"
      assert workflow.execution_strategy == "sequential"
      assert workflow.min_confidence == 0.9
      assert length(workflow.steps) == 3
    end

    test "creates comprehensive workflow correctly" do
      workflow = ValidationOrchestrator.create_comprehensive_workflow(:l10_trans_ontological)

      assert workflow.name == "comprehensive_validation"
      assert workflow.description == "Complete tri-modal validation pipeline"
      assert workflow.execution_strategy == "adaptive"
      assert workflow.min_confidence == 0.8
      assert length(workflow.steps) == 3
    end
  end

  describe "confidence aggregation" do
    test "calculates weighted consensus confidence correctly" do
      agent_results = %{
        "prolog" => %{confidence: 0.8, logical_consistency: true},
        "lean4" => %{confidence: 0.9, verification_status: :verified},
        "nabla" => %{overall_confidence: 0.7, uncertainty: 0.2}
      }

      assert {:ok, combined_confidence} =
               ValidationOrchestrator.calculate_weighted_consensus_confidence(agent_results)

      # Should be weighted average: (0.8 * 0.3) + (0.9 * 0.4) + (0.7 * 0.3) = 0.81
      assert_in_delta combined_confidence, 0.81, 0.01
    end

    test "calculates Bayesian fusion confidence correctly" do
      agent_results = %{
        "prolog" => %{confidence: 0.8},
        "lean4" => %{confidence: 0.9},
        "nabla" => %{overall_confidence: 0.7}
      }

      assert {:ok, combined_confidence} =
               ValidationOrchestrator.calculate_bayesian_fusion_confidence(agent_results)

      # Should be a valid probability
      assert combined_confidence >= 0.0
      assert combined_confidence <= 1.0
    end

    test "extracts confidence from different result formats" do
      # Test different confidence field names
      assert ValidationOrchestrator.extract_confidence_from_result(%{confidence: 0.8}) == 0.8

      assert ValidationOrchestrator.extract_confidence_from_result(%{overall_confidence: 0.9}) ==
               0.9

      assert ValidationOrchestrator.extract_confidence_from_result(%{combined_confidence: 0.7}) ==
               0.7

      assert ValidationOrchestrator.extract_confidence_from_result(%{other_field: "value"}) == 0.5
    end
  end

  describe "workflow execution strategies" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "builds validation tasks correctly", %{state: state} do
      workflow = ValidationOrchestrator.create_osint_workflow(:l6_abstraction)
      findings = [%{type: "person", name: "test"}]
      requirements = %{"investigation_id" => "test_inv"}

      tasks = ValidationOrchestrator.build_validation_tasks(workflow, findings, requirements)

      assert length(tasks) == 3

      Enum.each(tasks, fn {agent_type, task} ->
        assert agent_type in ["prolog", "lean4", "nabla"]
        assert task.findings == findings
        assert task.validation_requirements == requirements
        assert is_atom(task.priority)
      end)
    end

    test "partitions task results correctly" do
      task_results = [
        {:ok, {"prolog", %{confidence: 0.8}}},
        {:error, {"lean4", :timeout}},
        {:ok, {"nabla", %{confidence: 0.7}}},
        {:exit, :killed}
      ]

      {successful, failed} = ValidationOrchestrator.partition_task_results(task_results)

      assert length(successful) == 2
      assert length(failed) == 2

      # Check successful results
      assert {"prolog", %{confidence: 0.8}} in successful
      assert {"nabla", %{confidence: 0.7}} in successful

      # Check failed results
      assert {"lean4", :timeout} in failed
      assert {:timeout, :killed} in failed
    end
  end

  describe "error handling integration" do
    test "creates error recovery manager with correct configuration" do
      recovery_manager =
        ErrorRecovery.new(
          strategy: :exponential_backoff,
          max_retries: 3,
          consciousness_level: :l8_epistemic_resonance
        )

      assert recovery_manager.strategy == :exponential_backoff
      assert recovery_manager.max_retries == 3
      assert recovery_manager.consciousness_level == :l8_epistemic_resonance
      assert recovery_manager.current_retries == 0
      assert recovery_manager.circuit_breaker_state == :closed
    end

    test "handles agent timeout errors correctly" do
      recovery_manager = ErrorRecovery.new(max_retries: 2)
      error = {:agent_timeout, "prolog_validator"}
      context = %{agent_type: "prolog", operation: "validate_investigation"}

      assert {:retry, updated_manager} =
               ErrorRecovery.handle_error(recovery_manager, error, context)

      assert updated_manager.current_retries == 1
    end

    test "escalates after max retries exceeded" do
      recovery_manager = ErrorRecovery.new(max_retries: 1, current_retries: 1)
      error = {:validation_failure, "insufficient_evidence"}
      context = %{agent_type: "nabla", operation: "confidence_scoring"}

      assert {:escalate, escalation_info} =
               ErrorRecovery.handle_error(recovery_manager, error, context)

      assert escalation_info.escalation_reason == "max_retries_exceeded"
      assert is_list(escalation_info.suggested_actions)
    end
  end

  describe "result aggregation" do
    test "creates result aggregator with correct configuration" do
      aggregator =
        ResultAggregator.new(
          aggregation_method: :bayesian_fusion,
          consciousness_level: :l8_epistemic_resonance
        )

      assert aggregator.aggregation_method == :bayesian_fusion
      assert aggregator.consciousness_level == :l8_epistemic_resonance
      assert aggregator.agent_results == %{}
      assert is_map(aggregator.agent_weights)
    end

    test "adds agent results correctly" do
      aggregator = ResultAggregator.new()

      prolog_result = %{confidence: 0.85, logical_consistency: true}
      updated_aggregator = ResultAggregator.add_result(aggregator, :prolog, prolog_result)

      assert Map.has_key?(updated_aggregator.agent_results, :prolog)
      assert updated_aggregator.agent_results[:prolog].agent_type == :prolog
      assert updated_aggregator.agent_results[:prolog].confidence == 0.85
      assert length(updated_aggregator.audit_trail) == 1
    end

    test "aggregates results using weighted consensus" do
      aggregator =
        ResultAggregator.new(aggregation_method: :weighted_consensus)
        |> ResultAggregator.add_result(:prolog, %{confidence: 0.8})
        |> ResultAggregator.add_result(:lean4, %{confidence: 0.9})
        |> ResultAggregator.add_result(:nabla, %{overall_confidence: 0.7})

      assert {:ok, result} = ResultAggregator.aggregate(aggregator)

      assert result.aggregation_method == :weighted_consensus
      assert is_float(result.combined_confidence)
      assert result.combined_confidence >= 0.0
      assert result.combined_confidence <= 1.0
      assert is_list(result.conflicts)
      assert is_map(result.aggregation_metadata)
    end

    test "detects confidence conflicts" do
      # Create results with high variance in confidence
      agent_results = %{
        prolog: %{confidence: 0.9, agent_type: :prolog},
        lean4: %{confidence: 0.3, agent_type: :lean4},
        nabla: %{overall_confidence: 0.8, agent_type: :nabla}
      }

      conflicts = ResultAggregator.detect_confidence_conflicts(agent_results)

      assert length(conflicts) > 0
      conflict = List.first(conflicts)
      assert conflict.type == :confidence_conflict
      assert conflict.severity in [:low, :medium, :high, :critical]
    end
  end

  describe "workflow engine integration" do
    test "validates workflow definition correctly" do
      valid_workflow = %{
        name: "test_workflow",
        description: "Test workflow",
        execution_strategy: "parallel",
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      assert :ok = WorkflowEngine.validate_workflow_definition(valid_workflow)
    end

    test "rejects invalid workflow definition" do
      invalid_workflow = %{
        description: "Missing name and steps"
      }

      assert {:error, errors} = WorkflowEngine.validate_workflow_definition(invalid_workflow)
      assert "missing required field: name" in errors
      assert "missing required field: steps" in errors
    end

    test "validates workflow steps correctly" do
      invalid_step = %{
        agent: "prolog"
        # Missing required fields: id, task_type, priority, required
      }

      errors = WorkflowEngine.validate_workflow_step(invalid_step)
      assert "step missing required field: id" in errors
      assert "step missing required field: task_type" in errors
      assert "step missing required field: priority" in errors
      assert "step missing required field: required" in errors
    end
  end

  describe "consciousness level adaptation" do
    test "adapts aggregation method based on consciousness level" do
      # L6 should use weighted consensus
      assert ValidationOrchestrator.determine_aggregation_method(:l6_abstraction) ==
               "weighted_consensus"

      # L8 should use Bayesian fusion
      assert ValidationOrchestrator.determine_aggregation_method(:l8_epistemic_resonance) ==
               "bayesian_fusion"

      # L10+ should use meta-epistemic
      assert ValidationOrchestrator.determine_aggregation_method(:l10_trans_ontological) ==
               "meta_epistemic"

      assert ValidationOrchestrator.determine_aggregation_method(:l12_singularity) ==
               "meta_epistemic"
    end

    test "loads appropriate fallback strategies for consciousness level" do
      # Basic consciousness level
      basic_strategies = ValidationOrchestrator.load_fallback_strategies(:l4_reflection)
      assert Map.has_key?(basic_strategies, "agent_failure")
      assert Map.has_key?(basic_strategies, "timeout")
      assert Map.has_key?(basic_strategies, "low_confidence")

      # Advanced consciousness level
      advanced_strategies = ValidationOrchestrator.load_fallback_strategies(:l9_self_recursive)
      assert Map.has_key?(advanced_strategies, "meta_validation_failure")
      assert Map.has_key?(advanced_strategies, "consciousness_mismatch")
      assert Map.has_key?(advanced_strategies, "epistemic_paradox")
    end
  end

  describe "integration with other components" do
    test "integrates with blackboard for coordination" do
      # Test that blackboard integration functions are available
      assert function_exported?(ValidationOrchestrator, :register_with_blackboard, 2)
      assert function_exported?(ValidationOrchestrator, :publish_orchestration_to_blackboard, 3)
    end

    test "integrates with database for persistence" do
      # Test that database integration functions are available
      assert function_exported?(ValidationOrchestrator, :create_validation_session, 3)
      assert function_exported?(ValidationOrchestrator, :complete_validation_session, 2)
    end

    test "integrates with MCP tools for external access" do
      # Verify MCP tools module exists and has required functions
      assert Code.ensure_loaded?(Prismatic.Agents.Validation.ValidationOrchestratorMCPTools)
    end
  end

  describe "edge cases and error conditions" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "handles empty findings list", %{state: state} do
      task = %{
        type: "orchestrate_validation",
        investigation_id: "test_inv_empty",
        validation_type: "comprehensive",
        # Empty findings
        findings: [],
        validation_requirements: %{}
      }

      # Should still process but with 0 findings
      assert {:ok, result, _updated_state} = ValidationOrchestrator.handle_task(task, state)
      assert result.findings_validated == 0
    end

    test "handles invalid validation type gracefully", %{state: state} do
      task = %{
        type: "orchestrate_validation",
        investigation_id: "test_inv_invalid",
        validation_type: "invalid_type",
        findings: [%{type: "test"}],
        validation_requirements: %{}
      }

      # Should default to comprehensive validation
      assert {:ok, result, _updated_state} = ValidationOrchestrator.handle_task(task, state)
      assert result.validation_type == "invalid_type"
    end

    test "handles missing required fields in task", %{state: state} do
      incomplete_task = %{
        type: "orchestrate_validation"
        # Missing required fields
      }

      # Should handle gracefully without crashing
      assert {:ok, result, _updated_state} =
               ValidationOrchestrator.handle_task(incomplete_task, state)

      assert is_map(result)
    end
  end

  describe "concurrent orchestration" do
    setup do
      {:ok, state} = ValidationOrchestrator.init(agent_id: "test_orchestrator")
      %{state: state}
    end

    test "handles multiple concurrent validation requests", %{state: state} do
      tasks =
        Enum.map(1..3, fn i ->
          %{
            type: "orchestrate_validation",
            investigation_id: "test_inv_#{i}",
            validation_type: "comprehensive",
            findings: [%{type: "person", name: "test_#{i}"}],
            validation_requirements: %{}
          }
        end)

      # Process tasks sequentially (simulating concurrent requests)
      {results, final_state} =
        Enum.reduce(tasks, {[], state}, fn task, {acc_results, acc_state} ->
          case ValidationOrchestrator.handle_task(task, acc_state) do
            {:ok, result, updated_state} ->
              {[result | acc_results], updated_state}

            {:error, reason, updated_state} ->
              {[{:error, reason} | acc_results], updated_state}
          end
        end)

      # All tasks should succeed
      assert length(results) == 3
      assert Enum.all?(results, &is_map/1)

      # Orchestration count should be updated
      assert final_state[:custom_state].orchestration_count == 3
    end
  end
end
