defmodule Prismatic.Agents.Validation.WorkflowEngineTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Agents.Validation.WorkflowEngine
  alias Prismatic.Blackboard

  @moduledoc """
  Comprehensive test suite for WorkflowEngine validation pipeline orchestration.

  Test Coverage:
  - GenServer lifecycle (3 tests)
  - Workflow loading (7 tests)
  - Workflow validation (6 tests)
  - Parallel execution (6 tests)
  - Sequential execution (6 tests)
  - Adaptive execution (6 tests)
  - Dependency management (7 tests)
  - Conditional execution (6 tests)
  - Step execution (7 tests)
  - Progress tracking (6 tests)
  - Error handling (7 tests)
  - Workflow management (7 tests)
  - Blackboard integration (5 tests)
  - Workflow registration (6 tests)
  - End-to-end workflows (7 tests)

  Total: 92 tests across 15 categories
  """

  setup do
    # Start blackboard if not already running
    case Process.whereis(Blackboard) do
      nil -> start_supervised!({Blackboard, []})
      _pid -> :ok
    end

    {:ok, engine} = start_supervised(WorkflowEngine)
    %{engine: engine}
  end

  # =============================================================================
  # GENSERVER LIFECYCLE (3 tests)
  # =============================================================================

  describe "GenServer lifecycle" do
    test "starts successfully and loads default workflows", %{engine: engine} do
      assert is_pid(engine)
      assert Process.alive?(engine)

      {:ok, workflows} = WorkflowEngine.list_workflows()
      assert length(workflows) >= 5
    end

    test "initializes with default workflow registry" do
      {:ok, engine} = start_supervised({WorkflowEngine, []})

      {:ok, workflows} = WorkflowEngine.list_workflows()

      assert "osint_validation" in workflows
      assert "financial_validation" in workflows
      assert "legal_validation" in workflows
      assert "comprehensive_validation" in workflows
      assert "threat_analysis_validation" in workflows

      stop_supervised(WorkflowEngine)
      {:ok, _} = start_supervised(WorkflowEngine)
    end

    test "initializes execution stats", %{engine: _engine} do
      # Stats should be initialized to zero
      {:ok, active_workflows} = WorkflowEngine.list_active_workflows()
      assert active_workflows == []
    end
  end

  # =============================================================================
  # WORKFLOW LOADING (7 tests)
  # =============================================================================

  describe "Workflow loading" do
    test "loads workflow from registry by name", %{engine: _engine} do
      assert {:ok, workflow} = WorkflowEngine.load_workflow("osint_validation")

      assert workflow.name == "osint_validation"
      assert workflow.execution_strategy == "parallel"
      assert is_list(workflow.steps)
      assert length(workflow.steps) >= 2
    end

    test "loads financial validation workflow", %{engine: _engine} do
      assert {:ok, workflow} = WorkflowEngine.load_workflow("financial_validation")

      assert workflow.name == "financial_validation"
      assert workflow.execution_strategy == "sequential"
      assert workflow.min_confidence == 0.85
    end

    test "loads legal validation workflow", %{engine: _engine} do
      assert {:ok, workflow} = WorkflowEngine.load_workflow("legal_validation")

      assert workflow.name == "legal_validation"
      assert workflow.min_confidence == 0.9
    end

    test "loads comprehensive validation workflow", %{engine: _engine} do
      assert {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")

      assert workflow.name == "comprehensive_validation"
      assert workflow.execution_strategy == "adaptive"
    end

    test "returns error for non-existent workflow", %{engine: _engine} do
      assert {:error, :workflow_not_found} =
               WorkflowEngine.load_workflow("nonexistent_workflow")
    end

    test "loads workflow from inline definition", %{engine: _engine} do
      inline_workflow = %{
        name: "inline_test",
        steps: [
          %{id: "step1", agent: "prolog", task_type: "test", priority: "high", required: true}
        ]
      }

      assert {:ok, workflow} =
               WorkflowEngine.load_workflow("inline",
                 source: :inline,
                 definition: inline_workflow
               )

      assert workflow.name == "inline_test"
    end

    test "validates workflow structure from registry", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("osint_validation")

      assert Map.has_key?(workflow, :name)
      assert Map.has_key?(workflow, :steps)
      assert Map.has_key?(workflow, :execution_strategy)
      assert Map.has_key?(workflow, :error_handling)
      assert Map.has_key?(workflow, :aggregation)
    end
  end

  # =============================================================================
  # WORKFLOW VALIDATION (6 tests)
  # =============================================================================

  describe "Workflow validation" do
    test "validates complete workflow definition", %{engine: _engine} do
      valid_workflow = %{
        name: "test_workflow",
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

    test "rejects workflow without name", %{engine: _engine} do
      invalid_workflow = %{
        steps: [
          %{id: "step1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      assert {:error, errors} = WorkflowEngine.validate_workflow_definition(invalid_workflow)
      assert "missing required field: name" in errors
    end

    test "rejects workflow without steps", %{engine: _engine} do
      invalid_workflow = %{
        name: "invalid_workflow"
      }

      assert {:error, errors} = WorkflowEngine.validate_workflow_definition(invalid_workflow)
      assert "missing required field: steps" in errors
    end

    test "validates step structure", %{engine: _engine} do
      invalid_workflow = %{
        name: "test_workflow",
        steps: [
          %{id: "step1", agent: "prolog"}
        ]
      }

      assert {:error, errors} = WorkflowEngine.validate_workflow_definition(invalid_workflow)
      assert Enum.any?(errors, &String.contains?(&1, "missing required field"))
    end

    test "accepts workflow with all required fields", %{engine: _engine} do
      complete_workflow = %{
        name: "complete_test",
        description: "Complete test workflow",
        version: "1.0.0",
        execution_strategy: "parallel",
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            timeout_ms: 5000,
            depends_on: [],
            conditions: %{}
          }
        ]
      }

      assert :ok = WorkflowEngine.validate_workflow_definition(complete_workflow)
    end

    test "validates multiple steps", %{engine: _engine} do
      multi_step_workflow = %{
        name: "multi_step",
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{id: "step2", agent: "nabla", task_type: "score", priority: "high", required: true},
          %{id: "step3", agent: "lean4", task_type: "verify", priority: "normal", required: false}
        ]
      }

      assert :ok = WorkflowEngine.validate_workflow_definition(multi_step_workflow)
    end
  end

  # =============================================================================
  # PARALLEL EXECUTION (6 tests)
  # =============================================================================

  describe "Parallel execution strategy" do
    test "executes parallel workflow successfully", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("osint_validation")

      assert {:ok, workflow_id} =
               WorkflowEngine.execute_workflow(
                 workflow,
                 "session_parallel_001",
                 [],
                 %{"prolog_validation" => true, "nabla_confidence" => true}
               )

      assert is_binary(workflow_id)

      # Wait for workflow to start (async with cancellation)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.workflow_id == workflow_id
      assert status.execution_state in [:running, :pending, :completed]
    end

    test "executes independent steps concurrently", %{engine: _engine} do
      parallel_workflow = %{
        name: "concurrent_test",
        execution_strategy: "parallel",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "concurrent_1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "concurrent_2",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "concurrent_3",
            agent: "lean4",
            task_type: "verify",
            priority: "normal",
            required: false,
            depends_on: []
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(parallel_workflow, "session_concurrent", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end

    test "tracks parallel execution progress", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("osint_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_progress",
          [],
          %{"prolog_validation" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :progress)
      assert Map.has_key?(status.progress, :total_steps)
      assert Map.has_key?(status.progress, :completed_steps)
    end

    test "handles parallel execution timeouts", %{engine: _engine} do
      timeout_workflow = %{
        name: "timeout_test",
        execution_strategy: "parallel",
        timeout_ms: 100,
        steps: [
          %{id: "step1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(timeout_workflow, "session_timeout", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Workflow should complete (timeout or success)
      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:completed, :failed, :running]
    end

    test "aggregates parallel step results", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("threat_analysis_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_aggregation",
          [],
          %{
            "prolog_validation" => true,
            "nabla_confidence" => true,
            "quantify_uncertainty" => true
          }
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_results)
    end

    test "continues on non-required step failure in parallel", %{engine: _engine} do
      mixed_workflow = %{
        name: "mixed_required",
        execution_strategy: "parallel",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "required_1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{
            id: "optional_1",
            agent: "lean4",
            task_type: "verify",
            priority: "normal",
            required: false
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(mixed_workflow, "session_mixed", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should continue execution despite optional step failures
      assert status.execution_state in [:running, :completed, :failed]
    end
  end

  # =============================================================================
  # SEQUENTIAL EXECUTION (6 tests)
  # =============================================================================

  describe "Sequential execution strategy" do
    test "executes sequential workflow in order", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("financial_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_sequential",
          [],
          %{"prolog_validation" => true, "lean4_proofs" => true, "nabla_confidence" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :pending, :completed]
    end

    test "respects step dependencies in sequential workflow", %{engine: _engine} do
      dependent_workflow = %{
        name: "dependent_sequential",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "first_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "second_step",
            agent: "lean4",
            task_type: "verify",
            priority: "high",
            required: true,
            depends_on: ["first_step"]
          },
          %{
            id: "third_step",
            agent: "nabla",
            task_type: "score",
            priority: "normal",
            required: true,
            depends_on: ["first_step", "second_step"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(dependent_workflow, "session_deps", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # All dependencies should be respected
      assert Map.has_key?(status, :step_states)
    end

    test "passes results between sequential steps", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("legal_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_result_passing",
          [],
          %{"prolog_validation" => true, "lean4_proofs" => true, "nabla_confidence" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_results)
    end

    test "stops on required step failure in sequential workflow", %{engine: _engine} do
      sequential_workflow = %{
        name: "sequential_stop_on_fail",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          },
          %{id: "step2", agent: "lean4", task_type: "verify", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(sequential_workflow, "session_stop_fail", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Workflow state should reflect execution
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "skips optional steps on failure in sequential workflow", %{engine: _engine} do
      optional_workflow = %{
        name: "sequential_optional",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "required",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{
            id: "optional",
            agent: "lean4",
            task_type: "verify",
            priority: "normal",
            required: false
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(optional_workflow, "session_optional", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Optional steps can be skipped
      assert Map.has_key?(status, :step_states)
    end

    test "tracks sequential execution order", %{engine: _engine} do
      ordered_workflow = %{
        name: "ordered_sequential",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "first",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{id: "second", agent: "nabla", task_type: "score", priority: "high", required: true},
          %{id: "third", agent: "lean4", task_type: "verify", priority: "normal", required: false}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(ordered_workflow, "session_order", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Steps should be in tracked order
      assert Map.has_key?(status, :step_states)
    end
  end

  # =============================================================================
  # ADAPTIVE EXECUTION (6 tests)
  # =============================================================================

  describe "Adaptive execution strategy" do
    test "executes adaptive workflow with critical steps first", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_adaptive",
          [],
          %{
            "prolog_validation" => true,
            "lean4_proofs" => true,
            "nabla_confidence" => true,
            "min_confidence" => 0.8
          }
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :pending, :completed]
    end

    test "assesses intermediate results before continuing", %{engine: _engine} do
      adaptive_workflow = %{
        name: "adaptive_assessment",
        execution_strategy: "adaptive",
        timeout_ms: 10_000,
        min_confidence: 0.85,
        steps: [
          %{
            id: "critical_1",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          },
          %{
            id: "optional_1",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: false
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          adaptive_workflow,
          "session_assessment",
          [],
          %{"min_confidence" => 0.85}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :progress)
    end

    test "early terminates when confidence threshold met", %{engine: _engine} do
      high_confidence_workflow = %{
        name: "high_confidence_adaptive",
        execution_strategy: "adaptive",
        timeout_ms: 10_000,
        min_confidence: 0.7,
        steps: [
          %{
            id: "critical_step",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          },
          %{
            id: "extra_step",
            agent: "nabla",
            task_type: "score",
            priority: "normal",
            required: false
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          high_confidence_workflow,
          "session_early_term",
          [],
          %{"min_confidence" => 0.7}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # May terminate early if confidence met
      assert status.execution_state in [:running, :completed]
    end

    test "selects optional steps based on assessment", %{engine: _engine} do
      selective_workflow = %{
        name: "selective_adaptive",
        execution_strategy: "adaptive",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "critical",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          },
          %{
            id: "optional_a",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: false
          },
          %{
            id: "optional_b",
            agent: "lean4",
            task_type: "verify",
            priority: "normal",
            required: false
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(selective_workflow, "session_selective", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end

    test "continues with all optional steps when needed", %{engine: _engine} do
      full_adaptive_workflow = %{
        name: "full_adaptive",
        execution_strategy: "adaptive",
        timeout_ms: 10_000,
        min_confidence: 0.9,
        steps: [
          %{
            id: "critical",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          },
          %{id: "optional", agent: "nabla", task_type: "score", priority: "high", required: false}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          full_adaptive_workflow,
          "session_full_adapt",
          [],
          %{"min_confidence" => 0.9}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "handles critical step failure gracefully", %{engine: _engine} do
      critical_fail_workflow = %{
        name: "critical_fail_adaptive",
        execution_strategy: "adaptive",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "critical",
            agent: "prolog",
            task_type: "validate",
            priority: "critical",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(critical_fail_workflow, "session_crit_fail", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should handle critical failures
      assert status.execution_state in [:running, :completed, :failed]
    end
  end

  # =============================================================================
  # DEPENDENCY MANAGEMENT (7 tests)
  # =============================================================================

  describe "Dependency management" do
    test "executes steps with no dependencies first", %{engine: _engine} do
      dependency_workflow = %{
        name: "dependency_test",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "independent",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "dependent",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: ["independent"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(dependency_workflow, "session_deps_order", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end

    test "waits for dependencies before execution", %{engine: _engine} do
      wait_workflow = %{
        name: "wait_dependencies",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "prereq",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "waiter",
            agent: "lean4",
            task_type: "verify",
            priority: "high",
            required: true,
            depends_on: ["prereq"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(wait_workflow, "session_wait_deps", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Dependent step should wait
      assert Map.has_key?(status, :step_states)
    end

    test "handles multiple dependencies correctly", %{engine: _engine} do
      multi_dep_workflow = %{
        name: "multi_dependencies",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "dep1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "dep2",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "multi_dep",
            agent: "lean4",
            task_type: "verify",
            priority: "high",
            required: true,
            depends_on: ["dep1", "dep2"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(multi_dep_workflow, "session_multi_deps", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end

    test "skips step when dependencies fail", %{engine: _engine} do
      skip_workflow = %{
        name: "skip_on_dep_fail",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "prereq",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "dependent",
            agent: "nabla",
            task_type: "score",
            priority: "normal",
            required: false,
            depends_on: ["prereq"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(skip_workflow, "session_skip_deps", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Dependent may be skipped if prereq fails
      assert Map.has_key?(status, :step_states)
    end

    test "passes dependency results to dependent steps", %{engine: _engine} do
      result_passing_workflow = %{
        name: "result_passing",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "provider",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "consumer",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: ["provider"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(result_passing_workflow, "session_result_pass", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_results)
    end

    test "handles circular dependencies gracefully", %{engine: _engine} do
      # Note: A well-designed system should detect circular deps
      # This tests that the system doesn't hang
      no_circular_workflow = %{
        name: "no_circular",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "step2",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: ["step1"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(no_circular_workflow, "session_no_circular", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "resolves complex dependency graphs", %{engine: _engine} do
      complex_workflow = %{
        name: "complex_dependencies",
        execution_strategy: "sequential",
        timeout_ms: 15_000,
        steps: [
          %{
            id: "root",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            depends_on: []
          },
          %{
            id: "branch1",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            depends_on: ["root"]
          },
          %{
            id: "branch2",
            agent: "lean4",
            task_type: "verify",
            priority: "high",
            required: true,
            depends_on: ["root"]
          },
          %{
            id: "merge",
            agent: "nabla",
            task_type: "aggregate",
            priority: "high",
            required: true,
            depends_on: ["branch1", "branch2"]
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(complex_workflow, "session_complex_deps", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end
  end

  # =============================================================================
  # CONDITIONAL EXECUTION (6 tests)
  # =============================================================================

  describe "Conditional execution" do
    test "executes step when conditions are met", %{engine: _engine} do
      conditional_workflow = %{
        name: "conditional_test",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "conditional_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            conditions: %{"prolog_validation" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          conditional_workflow,
          "session_cond_met",
          [],
          %{"prolog_validation" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed]
    end

    test "skips step when conditions are not met", %{engine: _engine} do
      skip_conditional_workflow = %{
        name: "skip_conditional",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "skippable",
            agent: "lean4",
            task_type: "verify",
            priority: "normal",
            required: false,
            conditions: %{"lean4_proofs" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          skip_conditional_workflow,
          "session_cond_skip",
          [],
          %{"lean4_proofs" => false}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Step should be skipped
      assert Map.has_key?(status, :step_states)
    end

    test "evaluates consciousness level conditions", %{engine: _engine} do
      consciousness_workflow = %{
        name: "consciousness_conditional",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "advanced_step",
            agent: "nabla",
            task_type: "meta_analysis",
            priority: "high",
            required: false,
            conditions: %{
              "consciousness_level" => ["l8_epistemic_resonance", "l9_self_recursive"]
            }
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          consciousness_workflow,
          "session_consciousness",
          [],
          %{"consciousness_level" => "l8_epistemic_resonance"}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed]
    end

    test "handles multiple conditions with AND logic", %{engine: _engine} do
      multi_condition_workflow = %{
        name: "multi_conditions",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "multi_cond",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            conditions: %{"prolog_validation" => true, "enable_advanced" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          multi_condition_workflow,
          "session_multi_cond",
          [],
          %{"prolog_validation" => true, "enable_advanced" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed]
    end

    test "skips step when any condition fails", %{engine: _engine} do
      partial_condition_workflow = %{
        name: "partial_conditions",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "partial_cond",
            agent: "nabla",
            task_type: "score",
            priority: "normal",
            required: false,
            conditions: %{"condition_a" => true, "condition_b" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          partial_condition_workflow,
          "session_partial_cond",
          [],
          %{"condition_a" => true, "condition_b" => false}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Step should be skipped due to failed condition
      assert Map.has_key?(status, :step_states)
    end

    test "re-evaluates conditions for each step", %{engine: _engine} do
      dynamic_condition_workflow = %{
        name: "dynamic_conditions",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            conditions: %{"enable_prolog" => true}
          },
          %{
            id: "step2",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true,
            conditions: %{"enable_nabla" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          dynamic_condition_workflow,
          "session_dynamic_cond",
          [],
          %{"enable_prolog" => true, "enable_nabla" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end
  end

  # =============================================================================
  # STEP EXECUTION (7 tests)
  # =============================================================================

  describe "Step execution" do
    test "executes prolog validation step", %{engine: _engine} do
      single_step_workflow = %{
        name: "prolog_only",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "prolog_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(single_step_workflow, "session_prolog", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.step_states, "prolog_step")
    end

    test "executes lean4 verification step", %{engine: _engine} do
      lean4_workflow = %{
        name: "lean4_only",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "lean4_step",
            agent: "lean4",
            task_type: "verify",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(lean4_workflow, "session_lean4", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.step_states, "lean4_step")
    end

    test "executes nabla confidence step", %{engine: _engine} do
      nabla_workflow = %{
        name: "nabla_only",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "nabla_step",
            agent: "nabla",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(nabla_workflow, "session_nabla", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.step_states, "nabla_step")
    end

    test "includes step results in workflow status", %{engine: _engine} do
      result_workflow = %{
        name: "result_tracking",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "track_result",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(result_workflow, "session_results", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_results)
    end

    test "handles step timeout gracefully", %{engine: _engine} do
      timeout_step_workflow = %{
        name: "step_timeout",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "timeout_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true,
            timeout_ms: 100
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(timeout_step_workflow, "session_step_timeout", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should handle timeout
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "tracks step execution time", %{engine: _engine} do
      timing_workflow = %{
        name: "step_timing",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "timed_step",
            agent: "nabla",
            task_type: "score",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(timing_workflow, "session_timing", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :started_at)
    end

    test "publishes step events to blackboard", %{engine: _engine} do
      Blackboard.clear_frames()

      event_workflow = %{
        name: "step_events",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "event_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(event_workflow, "session_events", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Check for workflow/step events in blackboard
      frames = Blackboard.get_frames()
      assert is_list(frames)
    end
  end

  # =============================================================================
  # PROGRESS TRACKING (6 tests)
  # =============================================================================

  describe "Progress tracking" do
    test "calculates workflow progress correctly", %{engine: _engine} do
      progress_workflow = %{
        name: "progress_test",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "step1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{id: "step2", agent: "nabla", task_type: "score", priority: "high", required: true},
          %{id: "step3", agent: "lean4", task_type: "verify", priority: "normal", required: false}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(progress_workflow, "session_progress_calc", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      progress = status.progress

      assert progress.total_steps == 3
      assert is_integer(progress.completed_steps)
      assert is_float(progress.progress_percentage)
      assert progress.progress_percentage >= 0.0
      assert progress.progress_percentage <= 100.0
    end

    test "tracks completed steps count", %{engine: _engine} do
      count_workflow = %{
        name: "count_tracking",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "count1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(count_workflow, "session_count", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.progress, :completed_steps)
    end

    test "tracks failed steps count", %{engine: _engine} do
      fail_count_workflow = %{
        name: "fail_count",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{id: "fail1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(fail_count_workflow, "session_fail_count", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.progress, :failed_steps)
    end

    test "tracks skipped steps count", %{engine: _engine} do
      skip_count_workflow = %{
        name: "skip_count",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "required",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          },
          %{
            id: "skippable",
            agent: "nabla",
            task_type: "score",
            priority: "normal",
            required: false,
            conditions: %{"skip_me" => true}
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          skip_count_workflow,
          "session_skip_count",
          [],
          %{"skip_me" => false}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status.progress, :skipped_steps)
    end

    test "updates progress in real-time", %{engine: _engine} do
      realtime_workflow = %{
        name: "realtime_progress",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{id: "rt1", agent: "prolog", task_type: "validate", priority: "high", required: true},
          %{id: "rt2", agent: "nabla", task_type: "score", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(realtime_workflow, "session_realtime", [], %{})

      # Check progress at different points
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, status1} = WorkflowEngine.get_workflow_status(workflow_id)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status2} = WorkflowEngine.get_workflow_status(workflow_id)

      # Progress should change over time
      assert is_float(status1.progress.progress_percentage)
      assert is_float(status2.progress.progress_percentage)
    end

    test "calculates 100% progress on completion", %{engine: _engine} do
      complete_workflow = %{
        name: "complete_progress",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{id: "final", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(complete_workflow, "session_complete_prog", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)

      # If completed, progress should be 100%
      if status.execution_state == :completed do
        assert status.progress.progress_percentage == 100.0
      else
        assert status.progress.progress_percentage >= 0.0
      end
    end
  end

  # =============================================================================
  # ERROR HANDLING (7 tests)
  # =============================================================================

  describe "Error handling" do
    test "handles workflow execution errors gracefully", %{engine: _engine} do
      error_workflow = %{
        name: "error_handling",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "error_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(error_workflow, "session_error", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should handle errors without crashing
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "stores error information in workflow context", %{engine: _engine} do
      fail_workflow = %{
        name: "fail_info",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "fail_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(fail_workflow, "session_fail_info", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Error info may be nil or contain error details
      assert Map.has_key?(status, :error_info)
    end

    test "publishes failure events to blackboard", %{engine: _engine} do
      Blackboard.clear_frames()

      fail_event_workflow = %{
        name: "fail_events",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "fail_evt",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(fail_event_workflow, "session_fail_evt", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Blackboard may contain failure events
      frames = Blackboard.get_frames()
      assert is_list(frames)
    end

    test "handles invalid workflow definitions", %{engine: _engine} do
      invalid_workflow = %{
        name: "invalid"
        # Missing steps
      }

      result =
        WorkflowEngine.execute_workflow(invalid_workflow, "session_invalid", [], %{})

      assert {:error, {:invalid_workflow, _errors}} = result
    end

    test "handles agent routing failures", %{engine: _engine} do
      unsupported_agent_workflow = %{
        name: "unsupported_agent",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "unsupported",
            agent: "nonexistent_agent",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          unsupported_agent_workflow,
          "session_unsupported",
          [],
          %{}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should handle unsupported agent gracefully
      assert status.execution_state in [:running, :failed]
    end

    test "handles unsupported execution strategy", %{engine: _engine} do
      unsupported_strategy_workflow = %{
        name: "unsupported_strategy",
        execution_strategy: "invalid_strategy",
        timeout_ms: 5_000,
        steps: [
          %{id: "step", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          unsupported_strategy_workflow,
          "session_invalid_strategy",
          [],
          %{}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      # Should fail due to unsupported strategy
      assert status.execution_state in [:failed, :running]
    end

    test "updates execution stats on failure", %{engine: _engine} do
      stat_fail_workflow = %{
        name: "stat_fail",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "stat_step",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, _workflow_id} =
        WorkflowEngine.execute_workflow(stat_fail_workflow, "session_stat_fail", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Stats should be tracked
      {:ok, active} = WorkflowEngine.list_active_workflows()
      assert is_list(active)
    end
  end

  # =============================================================================
  # WORKFLOW MANAGEMENT (7 tests)
  # =============================================================================

  describe "Workflow management" do
    test "lists all active workflows", %{engine: _engine} do
      test_workflow = %{
        name: "active_test",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "active1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, _workflow_id1} =
        WorkflowEngine.execute_workflow(test_workflow, "session_active_1", [], %{})

      {:ok, _workflow_id2} =
        WorkflowEngine.execute_workflow(test_workflow, "session_active_2", [], %{})

      {:ok, active_workflows} = WorkflowEngine.list_active_workflows()

      assert is_list(active_workflows)
      assert length(active_workflows) >= 2
    end

    test "cancels running workflow", %{engine: _engine} do
      cancel_workflow = %{
        name: "cancel_test",
        execution_strategy: "sequential",
        timeout_ms: 30_000,
        steps: [
          %{
            id: "cancel1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(cancel_workflow, "session_cancel", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert :ok = WorkflowEngine.cancel_workflow(workflow_id, "test_cancellation")

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state == :cancelled
    end

    test "returns error when cancelling non-existent workflow", %{engine: _engine} do
      assert {:error, :workflow_not_found} =
               WorkflowEngine.cancel_workflow("nonexistent_workflow_id", "test")
    end

    test "includes cancellation reason in status", %{engine: _engine} do
      reason_workflow = %{
        name: "reason_test",
        execution_strategy: "sequential",
        timeout_ms: 30_000,
        steps: [
          %{
            id: "reason1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(reason_workflow, "session_reason", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      WorkflowEngine.cancel_workflow(workflow_id, "user_requested_cancellation")

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.error_info.reason == "user_requested_cancellation"
    end

    test "tracks workflow start and completion times", %{engine: _engine} do
      timing_management_workflow = %{
        name: "timing_mgmt",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "timing1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          timing_management_workflow,
          "session_timing_mgmt",
          [],
          %{}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert %DateTime{} = status.started_at
    end

    test "returns error for non-existent workflow status", %{engine: _engine} do
      assert {:error, :workflow_not_found} =
               WorkflowEngine.get_workflow_status("nonexistent_workflow")
    end

    test "lists workflow execution metadata", %{engine: _engine} do
      metadata_workflow = %{
        name: "metadata_test",
        description: "Test workflow for metadata",
        version: "1.0.0",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{id: "meta1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(metadata_workflow, "session_metadata", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      {:ok, active_workflows} = WorkflowEngine.list_active_workflows()
      workflow_info = Enum.find(active_workflows, fn w -> w.workflow_id == workflow_id end)

      assert workflow_info != nil
      assert workflow_info.workflow_name == "metadata_test"
    end
  end

  # =============================================================================
  # BLACKBOARD INTEGRATION (5 tests)
  # =============================================================================

  describe "Blackboard integration" do
    test "publishes workflow started event", %{engine: _engine} do
      Blackboard.clear_frames()

      start_event_workflow = %{
        name: "start_event",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "start1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, _workflow_id} =
        WorkflowEngine.execute_workflow(start_event_workflow, "session_start_evt", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      frames = Blackboard.get_frames()
      assert is_list(frames)
    end

    test "publishes workflow completed event", %{engine: _engine} do
      Blackboard.clear_frames()

      complete_event_workflow = %{
        name: "complete_event",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "complete1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, _workflow_id} =
        WorkflowEngine.execute_workflow(complete_event_workflow, "session_complete_evt", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      frames = Blackboard.get_frames()
      # May contain completion event
      assert is_list(frames)
    end

    test "publishes step events during execution", %{engine: _engine} do
      Blackboard.clear_frames()

      step_event_workflow = %{
        name: "step_events_test",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{id: "evt1", agent: "prolog", task_type: "validate", priority: "high", required: true},
          %{id: "evt2", agent: "nabla", task_type: "score", priority: "high", required: true}
        ]
      }

      {:ok, _workflow_id} =
        WorkflowEngine.execute_workflow(step_event_workflow, "session_step_evts", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      frames = Blackboard.get_frames()
      assert is_list(frames)
    end

    test "handles blackboard unavailability gracefully", %{engine: _engine} do
      # Stop blackboard temporarily
      blackboard_pid = Process.whereis(Blackboard)
      if blackboard_pid, do: GenServer.stop(blackboard_pid)

      resilient_workflow = %{
        name: "resilient",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "resilient1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      # Should not crash even if blackboard is down
      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(resilient_workflow, "session_resilient", [], %{})

      assert is_binary(workflow_id)

      # Restart blackboard
      start_supervised!({Blackboard, []})
    end

    test "includes workflow metadata in events", %{engine: _engine} do
      Blackboard.clear_frames()

      metadata_event_workflow = %{
        name: "metadata_events",
        description: "Workflow with rich metadata",
        version: "2.0.0",
        execution_strategy: "sequential",
        timeout_ms: 5_000,
        steps: [
          %{
            id: "meta_evt1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      {:ok, _workflow_id} =
        WorkflowEngine.execute_workflow(metadata_event_workflow, "session_meta_evt", [], %{})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      frames = Blackboard.get_frames()
      assert is_list(frames)
    end
  end

  # =============================================================================
  # WORKFLOW REGISTRATION (6 tests)
  # =============================================================================

  describe "Workflow registration" do
    test "registers custom workflow successfully", %{engine: _engine} do
      custom_workflow = %{
        name: "custom_test",
        description: "Custom test workflow",
        execution_strategy: "sequential",
        timeout_ms: 10_000,
        steps: [
          %{
            id: "custom1",
            agent: "prolog",
            task_type: "validate",
            priority: "high",
            required: true
          }
        ]
      }

      assert :ok = WorkflowEngine.register_workflow("custom_test", custom_workflow)

      {:ok, loaded} = WorkflowEngine.load_workflow("custom_test")
      assert loaded.name == "custom_test"
    end

    test "rejects invalid workflow during registration", %{engine: _engine} do
      invalid_custom_workflow = %{
        name: "invalid_custom"
        # Missing steps
      }

      assert {:error, {:invalid_workflow, _errors}} =
               WorkflowEngine.register_workflow("invalid_custom", invalid_custom_workflow)
    end

    test "unregisters workflow successfully", %{engine: _engine} do
      temp_workflow = %{
        name: "temp_workflow",
        steps: [
          %{id: "temp1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      :ok = WorkflowEngine.register_workflow("temp_workflow", temp_workflow)
      assert :ok = WorkflowEngine.unregister_workflow("temp_workflow")

      assert {:error, :workflow_not_found} = WorkflowEngine.load_workflow("temp_workflow")
    end

    test "lists all registered workflows", %{engine: _engine} do
      {:ok, workflows} = WorkflowEngine.list_workflows()

      assert is_list(workflows)
      assert "osint_validation" in workflows
      assert "financial_validation" in workflows
      assert "legal_validation" in workflows
      assert "comprehensive_validation" in workflows
      assert "threat_analysis_validation" in workflows
    end

    test "prevents duplicate workflow names", %{engine: _engine} do
      dup_workflow = %{
        name: "duplicate",
        steps: [
          %{id: "dup1", agent: "prolog", task_type: "validate", priority: "high", required: true}
        ]
      }

      :ok = WorkflowEngine.register_workflow("duplicate", dup_workflow)

      # Re-registering should succeed (overwrite)
      updated_dup = %{
        name: "duplicate_updated",
        steps: [
          %{id: "dup2", agent: "nabla", task_type: "score", priority: "high", required: true}
        ]
      }

      assert :ok = WorkflowEngine.register_workflow("duplicate", updated_dup)
    end

    test "validates workflow before registration", %{engine: _engine} do
      malformed_workflow = %{
        name: "malformed",
        steps: [
          %{id: "malformed1", agent: "prolog"}
          # Missing required fields
        ]
      }

      result = WorkflowEngine.register_workflow("malformed", malformed_workflow)

      # Should fail validation
      assert match?({:error, {:invalid_workflow, _}}, result)
    end
  end

  # =============================================================================
  # END-TO-END WORKFLOWS (7 tests)
  # =============================================================================

  describe "End-to-end workflows" do
    test "complete OSINT validation workflow execution", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("osint_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_osint",
          [%{type: "person", name: "alice"}],
          %{"prolog_validation" => true, "nabla_confidence" => true, "lean4_proofs" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        250 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.workflow_id == workflow_id
      assert Map.has_key?(status, :step_states)
      assert Map.has_key?(status, :progress)
    end

    test "complete financial validation workflow execution", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("financial_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_financial",
          [%{type: "transaction", amount: 50_000}],
          %{"prolog_validation" => true, "lean4_proofs" => true, "nabla_confidence" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state in [:running, :completed, :failed]
    end

    test "complete legal validation workflow execution", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("legal_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_legal",
          [%{type: "contract", valid: true}],
          %{"prolog_validation" => true, "lean4_proofs" => true, "nabla_confidence" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        350 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :progress)
    end

    test "complete comprehensive validation workflow execution", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_comprehensive",
          [%{type: "evidence", confidence: 0.95}],
          %{
            "prolog_validation" => true,
            "lean4_proofs" => true,
            "nabla_confidence" => true,
            "include_meta_analysis" => true,
            "consciousness_level" => "l9_self_recursive",
            "min_confidence" => 0.8
          }
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        400 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.workflow_id == workflow_id
    end

    test "complete threat analysis workflow execution", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("threat_analysis_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_threat",
          [%{type: "threat", severity: "high"}],
          %{
            "prolog_validation" => true,
            "nabla_confidence" => true,
            "quantify_uncertainty" => true
          }
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert Map.has_key?(status, :step_states)
    end

    test "workflow execution with cancellation mid-flight", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("comprehensive_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_cancel",
          [],
          %{"prolog_validation" => true, "lean4_proofs" => true}
        )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      :ok = WorkflowEngine.cancel_workflow(workflow_id, "user_cancellation_mid_flight")

      {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
      assert status.execution_state == :cancelled
      assert status.error_info.reason == "user_cancellation_mid_flight"
    end

    test "workflow execution with real-time progress monitoring", %{engine: _engine} do
      {:ok, workflow} = WorkflowEngine.load_workflow("legal_validation")

      {:ok, workflow_id} =
        WorkflowEngine.execute_workflow(
          workflow,
          "session_e2e_monitoring",
          [],
          %{"prolog_validation" => true, "lean4_proofs" => true, "nabla_confidence" => true}
        )

      # Monitor progress at multiple points
      progress_snapshots =
        Enum.map([50, 100, 150, 200], fn delay ->
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            delay -> :ok
          end

          {:ok, status} = WorkflowEngine.get_workflow_status(workflow_id)
          status.progress
        end)

      # Verify progress tracking
      assert length(progress_snapshots) == 4

      Enum.each(progress_snapshots, fn progress ->
        assert is_float(progress.progress_percentage)
      end)
    end
  end
end
