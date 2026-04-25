defmodule PrismaticBifurcation.DIL.BidirectionalValidatorTest do
  @moduledoc """
  Comprehensive tests for DIL Bidirectional Validator.

  Validates that the bidirectional validation framework correctly:
  - Creates and manages validation contexts
  - Validates inbound requests against NABLA axioms
  - Performs pre-execution validation with risk assessment
  - Executes operations with checkpoint management
  - Validates post-execution outcomes
  - Integrates feedback for learning
  - Manages rollback points and recovery
  - Creates DIL-compliant DecisionEnvelopes

  ## Validation Flow

  ```
  User Request --> Inbound Validation --> Pre-Execution --> Execution with Checkpoints
       ^                                                           |
       |                                                           v
       +-------- Feedback Integration <------ Post-Execution <-----+
  ```
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DIL.BidirectionalValidator

  # ---------------------------------------------------------------------------
  # Test Fixtures
  # ---------------------------------------------------------------------------

  defp valid_request do
    %{
      type: :analyze,
      payload: %{data: [1, 2, 3, 4, 5]},
      metadata: %{source: "test_source"},
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ]
    }
  end

  defp minimal_valid_request do
    %{
      type: :query,
      payload: %{},
      source: "test_source",
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
        %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
      ]
    }
  end

  defp request_missing_type do
    %{
      payload: %{data: [1, 2, 3]},
      metadata: %{source: "test_source"},
      signals: []
    }
  end

  defp request_missing_payload do
    %{
      type: :analyze,
      metadata: %{source: "test_source"},
      signals: []
    }
  end

  defp request_missing_provenance do
    %{
      type: :analyze,
      payload: %{data: [1, 2, 3]},
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
        %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
      ]
    }
  end

  defp request_single_signal do
    %{
      type: :analyze,
      payload: %{data: [1, 2, 3]},
      metadata: %{source: "test_source"},
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}
      ]
    }
  end

  defp valid_outcome do
    %{
      success: true,
      result: %{analyzed: true},
      duration_ms: 150,
      side_effects: [],
      confidence_actual: 0.85
    }
  end

  defp failed_outcome do
    %{
      success: false,
      result: {:error, :analysis_failed},
      duration_ms: 50,
      side_effects: [],
      confidence_actual: 0.3
    }
  end

  defp slow_outcome do
    %{
      success: true,
      result: %{analyzed: true},
      duration_ms: 6000,
      side_effects: [],
      confidence_actual: 0.75
    }
  end

  # ---------------------------------------------------------------------------
  # create_context/1 Tests
  # ---------------------------------------------------------------------------

  describe "create_context/1" do
    test "creates context with required fields" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test_interface"
        })

      assert context.request_type == :orchestration_command
      assert context.source == "test_interface"
      assert context.current_phase == :inbound
      assert context.confidence_threshold == 0.80
      assert context.checkpoints == []
      assert context.validation_history == []
      assert context.rollback_points == []
      assert String.starts_with?(context.id, "dil_ctx_")
    end

    test "creates context with custom confidence threshold" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :data_mutation,
          source: "api",
          confidence_threshold: 0.95
        })

      assert context.confidence_threshold == 0.95
    end

    test "creates context with rollback disabled" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "query",
          enable_rollback: false
        })

      assert context.enable_rollback == false
    end

    test "creates context with custom checkpoint interval" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test",
          checkpoint_interval: 5
        })

      assert context.checkpoint_interval == 5
    end

    test "creates context with default request type when not provided" do
      context = BidirectionalValidator.create_context(%{source: "test"})

      assert context.request_type == :unknown
    end

    test "creates context with default source when not provided" do
      context = BidirectionalValidator.create_context(%{})

      assert context.source == "unknown"
    end

    test "initializes nabla_context with correct defaults" do
      context =
        BidirectionalValidator.create_context(%{
          confidence_threshold: 0.9
        })

      assert context.nabla_context.axiom_enforcement == true
      assert context.nabla_context.time_decay_enabled == true
      assert context.nabla_context.signal_plurality_min == 2
      assert context.nabla_context.provenance_required == true
      assert context.nabla_context.confidence_threshold == 0.9
    end

    test "generates unique context IDs" do
      ids =
        for _ <- 1..100 do
          context = BidirectionalValidator.create_context(%{})
          context.id
        end

      assert length(Enum.uniq(ids)) == 100
    end
  end

  # ---------------------------------------------------------------------------
  # validate_inbound/2 Tests
  # ---------------------------------------------------------------------------

  describe "validate_inbound/2" do
    test "validates request with all required fields" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test"
        })

      assert {:ok, validated} = BidirectionalValidator.validate_inbound(context, valid_request())
      assert validated.current_phase == :pre_execution
      assert Map.has_key?(validated, :inbound_request)
    end

    test "validates request with minimal valid structure" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :query,
          source: "test"
        })

      assert {:ok, validated} = BidirectionalValidator.validate_inbound(context, minimal_valid_request())
      assert validated.current_phase == :pre_execution
    end

    test "records validation event in history" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :analyze,
          source: "test"
        })

      {:ok, validated} = BidirectionalValidator.validate_inbound(context, valid_request())

      assert length(validated.validation_history) == 1
      [event] = validated.validation_history
      assert event.phase == :inbound
      assert {:ok, _} = event.result
    end

    test "rejects request missing type field" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test"
        })

      assert {:error, {:missing_required_keys, [:type]}} =
               BidirectionalValidator.validate_inbound(context, request_missing_type())
    end

    test "rejects request missing payload field" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test"
        })

      assert {:error, {:missing_required_keys, [:payload]}} =
               BidirectionalValidator.validate_inbound(context, request_missing_payload())
    end

    test "rejects request missing provenance" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test"
        })

      assert {:error, :missing_provenance} =
               BidirectionalValidator.validate_inbound(context, request_missing_provenance())
    end

    test "rejects request with single signal (signal plurality violation)" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test"
        })

      assert {:error, {:nabla_axiom_violation, :signal_plurality, _reason}} =
               BidirectionalValidator.validate_inbound(context, request_single_signal())
    end

    test "tracks signal count in validation event" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :analyze,
          source: "test"
        })

      {:ok, validated} = BidirectionalValidator.validate_inbound(context, valid_request())

      [event] = validated.validation_history
      assert event.details.signal_count == 2
    end
  end

  # ---------------------------------------------------------------------------
  # validate_pre_execution/2 Tests
  # ---------------------------------------------------------------------------

  describe "validate_pre_execution/2" do
    setup do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test",
          confidence_threshold: 0.80
        })

      {:ok, validated} = BidirectionalValidator.validate_inbound(context, valid_request())
      %{context: validated}
    end

    test "passes pre-execution validation for low-risk request", %{context: context} do
      assert {:ok, validated} = BidirectionalValidator.validate_pre_execution(context)
      assert validated.current_phase == :executing
    end

    test "records pre-execution event in history", %{context: context} do
      {:ok, validated} = BidirectionalValidator.validate_pre_execution(context)

      pre_exec_events =
        Enum.filter(validated.validation_history, &(&1.phase == :pre_execution))

      assert length(pre_exec_events) == 1
      [event] = pre_exec_events
      assert {:ok, %{risk_level: :low}} = event.result
    end

    test "creates rollback point when enabled", %{context: context} do
      {:ok, validated} = BidirectionalValidator.validate_pre_execution(context)

      assert length(validated.rollback_points) == 1
      [rollback] = validated.rollback_points
      assert String.starts_with?(rollback.id, "rbk_")
      assert rollback.reason == "pre_execution_state"
    end

    test "does not create rollback point when disabled" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test",
          enable_rollback: false
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, validated} = BidirectionalValidator.validate_pre_execution(inbound)

      assert validated.rollback_points == []
    end

    test "rejects when not in pre_execution phase" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      # Still in :inbound phase
      assert {:error, {:invalid_phase, :inbound, :expected, :pre_execution}} =
               BidirectionalValidator.validate_pre_execution(context)
    end
  end

  # ---------------------------------------------------------------------------
  # Risk Level Assessment Tests
  # ---------------------------------------------------------------------------

  describe "risk level assessment" do
    test "system_modification has high risk" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :system_modification,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())

      # High risk triggers checkpoint_required
      assert {:checkpoint_required, validated, reason} =
               BidirectionalValidator.validate_pre_execution(inbound)

      assert validated.current_phase == :checkpoint
      assert String.contains?(reason, "High risk")
    end

    test "data_mutation has high risk" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :data_mutation,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())

      assert {:checkpoint_required, validated, _reason} =
               BidirectionalValidator.validate_pre_execution(inbound)

      assert validated.current_phase == :checkpoint
    end

    test "low confidence threshold increases risk" do
      # Use confidence threshold of 0.65 - above VETO threshold (0.6) but low enough to increase risk
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test",
          confidence_threshold: 0.65
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())

      # Medium risk increased to high due to low confidence threshold
      # This triggers checkpoint_required for high risk
      assert {:checkpoint_required, _validated, _reason} =
               BidirectionalValidator.validate_pre_execution(inbound)
    end

    test "read_only has low risk" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      assert {:ok, _validated} = BidirectionalValidator.validate_pre_execution(inbound)
    end
  end

  # ---------------------------------------------------------------------------
  # execute_with_checkpoints/3 Tests
  # ---------------------------------------------------------------------------

  describe "execute_with_checkpoints/3" do
    setup do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)
      %{context: pre_exec}
    end

    test "executes function and captures result", %{context: context} do
      execution_fn = fn -> {:success, %{result: "test"}} end

      assert {:ok, result, validated} =
               BidirectionalValidator.execute_with_checkpoints(context, execution_fn)

      assert result == {:success, %{result: "test"}}
      assert validated.current_phase == :post_execution
    end

    test "records execution result in context", %{context: context} do
      execution_fn = fn -> %{computed: true} end

      {:ok, _result, validated} =
        BidirectionalValidator.execute_with_checkpoints(context, execution_fn)

      assert validated.execution_result == %{computed: true}
    end

    test "tracks execution duration", %{context: context} do
      execution_fn = fn ->
        Process.sleep(10)
        :done
      end

      {:ok, _result, validated} =
        BidirectionalValidator.execute_with_checkpoints(context, execution_fn)

      assert validated.execution_duration_ms >= 10
    end

    test "creates post-execution checkpoint", %{context: context} do
      execution_fn = fn -> :executed end

      {:ok, _result, validated} =
        BidirectionalValidator.execute_with_checkpoints(context, execution_fn)

      assert length(validated.checkpoints) == 1
      [checkpoint] = validated.checkpoints
      assert checkpoint.phase == :post_execution
      assert String.starts_with?(checkpoint.id, "chkpt_")
    end

    test "handles execution error with rollback", %{context: context} do
      execution_fn = fn -> raise "Execution failed!" end

      assert {:error, error, validated} =
               BidirectionalValidator.execute_with_checkpoints(context, execution_fn)

      assert %RuntimeError{message: "Execution failed!"} = error
      # Should have attempted rollback
      assert validated.current_phase in [:rolled_back, :post_execution]
    end

    test "handles execution error without rollback when disabled" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test",
          enable_rollback: false
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      execution_fn = fn -> raise "Error!" end

      assert {:error, _error, validated} =
               BidirectionalValidator.execute_with_checkpoints(pre_exec, execution_fn)

      assert validated.current_phase == :post_execution
    end

    test "rejects when not in executing phase" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      execution_fn = fn -> :done end

      assert {:error, {:invalid_phase, :inbound, :expected, :executing}, _context} =
               BidirectionalValidator.execute_with_checkpoints(context, execution_fn)
    end
  end

  # ---------------------------------------------------------------------------
  # validate_post_execution/1 Tests
  # ---------------------------------------------------------------------------

  describe "validate_post_execution/1" do
    setup do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      %{context: executed}
    end

    test "validates successful execution outcome", %{context: context} do
      assert {:ok, validated} = BidirectionalValidator.validate_post_execution(context)
      assert validated.current_phase == :feedback
    end

    test "calculates actual confidence from result", %{context: context} do
      {:ok, validated} = BidirectionalValidator.validate_post_execution(context)

      assert Map.has_key?(validated, :actual_confidence)
      assert validated.actual_confidence >= 0.0
      assert validated.actual_confidence <= 1.0
    end

    test "records post-execution event in history", %{context: context} do
      {:ok, validated} = BidirectionalValidator.validate_post_execution(context)

      post_exec_events =
        Enum.filter(validated.validation_history, &(&1.phase == :post_execution))

      assert length(post_exec_events) == 1
      [event] = post_exec_events
      assert {:ok, _} = event.result
      assert Map.has_key?(event.details, :duration_ms)
      assert Map.has_key?(event.details, :actual_confidence)
    end

    test "fails validation for nil result" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> nil end)

      assert {:error, {:post_execution_failed, :nil_result}} =
               BidirectionalValidator.validate_post_execution(executed)
    end

    test "fails validation for error result" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> {:error, :failed} end)

      assert {:error, {:post_execution_failed, {:execution_returned_error, {:error, :failed}}}} =
               BidirectionalValidator.validate_post_execution(executed)
    end

    test "rejects when not in post_execution phase" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      assert {:error, {:invalid_phase, :inbound, :expected, :post_execution}} =
               BidirectionalValidator.validate_post_execution(context)
    end
  end

  # ---------------------------------------------------------------------------
  # integrate_feedback/2 Tests
  # ---------------------------------------------------------------------------

  describe "integrate_feedback/2" do
    setup do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      %{context: post_exec}
    end

    test "integrates successful outcome feedback", %{context: context} do
      assert {:ok, completed} = BidirectionalValidator.integrate_feedback(context, valid_outcome())
      assert completed.current_phase == :complete
      assert completed.feedback_integrated == true
    end

    test "calculates confidence calibration", %{context: context} do
      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, valid_outcome())

      assert Map.has_key?(completed, :calibration)
      calibration = completed.calibration
      assert Map.has_key?(calibration, :predicted_confidence)
      assert Map.has_key?(calibration, :actual_confidence)
      assert Map.has_key?(calibration, :delta)
      assert calibration.calibration_quality in [:well_calibrated, :needs_adjustment]
    end

    test "generates learning insights for successful outcome", %{context: context} do
      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, valid_outcome())

      assert Map.has_key?(completed, :learning_insights)
      insights = completed.learning_insights
      assert is_list(insights)

      # Should have success pattern insight
      success_insights = Enum.filter(insights, &(&1.type == :success_pattern))
      assert success_insights != []
    end

    test "generates learning insights for failed outcome", %{context: context} do
      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, failed_outcome())

      insights = completed.learning_insights
      failure_insights = Enum.filter(insights, &(&1.type == :failure_pattern))
      assert failure_insights != []
    end

    test "generates performance insight for slow execution", %{context: context} do
      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, slow_outcome())

      insights = completed.learning_insights
      performance_insights = Enum.filter(insights, &(&1.type == :performance))
      assert performance_insights != []
    end

    test "generates calibration adjustment insight when needed", %{context: context} do
      # Outcome with large confidence delta
      outcome_with_delta = %{
        success: true,
        result: %{},
        duration_ms: 100,
        side_effects: [],
        # Far from 0.80 threshold
        confidence_actual: 0.3
      }

      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, outcome_with_delta)

      calibration_insights =
        Enum.filter(completed.learning_insights, &(&1.type == :calibration_adjustment))

      assert calibration_insights != []
    end

    test "records feedback event in history", %{context: context} do
      {:ok, completed} = BidirectionalValidator.integrate_feedback(context, valid_outcome())

      feedback_events =
        Enum.filter(completed.validation_history, &(&1.phase == :feedback))

      assert length(feedback_events) == 1
      [event] = feedback_events
      assert {:ok, %{calibration: _}} = event.result
    end

    test "rejects when not in feedback phase" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      assert {:error, {:invalid_phase, :inbound, :expected, :feedback}} =
               BidirectionalValidator.integrate_feedback(context, valid_outcome())
    end
  end

  # ---------------------------------------------------------------------------
  # perform_rollback/2 Tests
  # ---------------------------------------------------------------------------

  describe "perform_rollback/2" do
    test "rolls back to previous state" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      # Now we have a rollback point
      assert length(pre_exec.rollback_points) == 1

      {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test_rollback")
      assert rolled_back.current_phase == :rolled_back
    end

    test "records rollback event in history" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)
      {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test reason")

      rollback_events =
        Enum.filter(rolled_back.validation_history, &(&1.phase == :rolled_back))

      assert length(rollback_events) == 1
      [event] = rollback_events
      assert event.details.reason == "test reason"
    end

    test "removes used rollback point" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      original_count = length(pre_exec.rollback_points)
      {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test")

      assert length(rolled_back.rollback_points) == original_count - 1
    end

    test "fails when no rollback points available" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test",
          enable_rollback: false
        })

      assert {:error, :no_rollback_points} =
               BidirectionalValidator.perform_rollback(context, "test")
    end
  end

  # ---------------------------------------------------------------------------
  # Checkpoint Management Tests
  # ---------------------------------------------------------------------------

  describe "checkpoint management" do
    test "create_execution_checkpoint creates valid checkpoint" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      state_snapshot = %{current_step: 5, partial_result: [1, 2, 3]}
      checkpoint = BidirectionalValidator.create_execution_checkpoint(context, state_snapshot)

      assert checkpoint.phase == :checkpoint
      assert checkpoint.state_snapshot == state_snapshot
      assert String.starts_with?(checkpoint.id, "chkpt_")
      assert checkpoint.decision in [:continue, :abort, :modify, :rollback]
    end

    test "evaluate_checkpoint returns :continue for ok result" do
      checkpoint = %{
        id: "test_chkpt",
        phase: :checkpoint,
        timestamp: DateTime.utc_now(),
        state_snapshot: %{},
        validation_result: {:ok, %{state_size: 1}},
        decision: :continue
      }

      assert :continue = BidirectionalValidator.evaluate_checkpoint(checkpoint)
    end

    test "evaluate_checkpoint returns :continue for low severity warning" do
      checkpoint = %{
        id: "test_chkpt",
        phase: :checkpoint,
        timestamp: DateTime.utc_now(),
        state_snapshot: %{},
        validation_result: {:warning, %{severity: :low, reason: "minor issue"}},
        decision: :continue
      }

      assert :continue = BidirectionalValidator.evaluate_checkpoint(checkpoint)
    end

    test "evaluate_checkpoint returns :modify for high severity warning" do
      checkpoint = %{
        id: "test_chkpt",
        phase: :checkpoint,
        timestamp: DateTime.utc_now(),
        state_snapshot: %{},
        validation_result: {:warning, %{severity: :high, reason: "significant issue"}},
        decision: :modify
      }

      assert :modify = BidirectionalValidator.evaluate_checkpoint(checkpoint)
    end

    test "evaluate_checkpoint returns :abort for error" do
      checkpoint = %{
        id: "test_chkpt",
        phase: :checkpoint,
        timestamp: DateTime.utc_now(),
        state_snapshot: %{},
        validation_result: {:error, :critical_failure},
        decision: :abort
      }

      assert :abort = BidirectionalValidator.evaluate_checkpoint(checkpoint)
    end

    test "evaluate_checkpoint returns :modify for checkpoint_required" do
      checkpoint = %{
        id: "test_chkpt",
        phase: :checkpoint,
        timestamp: DateTime.utc_now(),
        state_snapshot: %{},
        validation_result: {:checkpoint_required, %{reason: "human review needed"}},
        decision: :modify
      }

      assert :modify = BidirectionalValidator.evaluate_checkpoint(checkpoint)
    end
  end

  # ---------------------------------------------------------------------------
  # to_decision_envelope/1 Tests
  # ---------------------------------------------------------------------------

  describe "to_decision_envelope/1" do
    test "creates valid envelope from completed context" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())

      assert {:ok, envelope} = BidirectionalValidator.to_decision_envelope(completed)
      assert envelope.sealed == true
      assert envelope.decision_type == :state_change
    end

    test "envelope has correct confidence bounds" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())
      {:ok, envelope} = BidirectionalValidator.to_decision_envelope(completed)

      assert envelope.confidence >= 0.0
      assert envelope.confidence <= 1.0
      assert envelope.uncertainty >= 0.0
      assert envelope.uncertainty <= 1.0
      assert envelope.confidence + envelope.uncertainty <= 1.0 + 1.0e-10
    end

    test "envelope includes context metadata" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "api_endpoint"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())
      {:ok, envelope} = BidirectionalValidator.to_decision_envelope(completed)

      assert envelope.metadata.request_type == :orchestration_command
      assert envelope.metadata.source == "api_endpoint"
      assert is_binary(envelope.metadata.context_id)
    end

    test "envelope has halt decision type for rolled back context" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)
      {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test rollback")

      {:ok, envelope} = BidirectionalValidator.to_decision_envelope(rolled_back)
      assert envelope.decision_type == :halt
    end

    test "envelope includes uncertainty sources" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end)

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())
      {:ok, envelope} = BidirectionalValidator.to_decision_envelope(completed)

      assert "bidirectional_validation" in envelope.uncertainty_sources
    end
  end

  # ---------------------------------------------------------------------------
  # Full Flow Integration Tests
  # ---------------------------------------------------------------------------

  describe "full bidirectional validation flow" do
    test "completes full happy path flow" do
      # Create context
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "integration_test",
          confidence_threshold: 0.80
        })

      assert context.current_phase == :inbound

      # Inbound validation
      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      assert inbound.current_phase == :pre_execution

      # Pre-execution validation
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)
      assert pre_exec.current_phase == :executing

      # Execution with checkpoints
      {:ok, result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn ->
          Process.sleep(5)
          %{analyzed: true, data: [1, 2, 3]}
        end)

      assert result == %{analyzed: true, data: [1, 2, 3]}
      assert executed.current_phase == :post_execution

      # Post-execution validation
      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      assert post_exec.current_phase == :feedback

      # Feedback integration
      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())
      assert completed.current_phase == :complete
      assert completed.feedback_integrated == true

      # Create decision envelope
      {:ok, envelope} = BidirectionalValidator.to_decision_envelope(completed)
      assert envelope.sealed == true

      # Verify validation history covers all phases
      phases = Enum.map(completed.validation_history, & &1.phase) |> Enum.uniq()
      assert :inbound in phases
      assert :pre_execution in phases
      assert :post_execution in phases
      assert :feedback in phases
    end

    test "handles high-risk flow with checkpoint" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :system_modification,
          source: "admin_interface",
          confidence_threshold: 0.90
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())

      # High risk should require checkpoint
      {:checkpoint_required, checkpointed, reason} =
        BidirectionalValidator.validate_pre_execution(inbound)

      assert checkpointed.current_phase == :checkpoint
      assert String.contains?(reason, "High risk")
      assert checkpointed.checkpoints != []
    end

    test "handles error recovery flow" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      # Execution fails
      {:error, _error, failed_context} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn ->
          raise "Simulated failure"
        end)

      # Context should be in a recoverable state
      assert failed_context.current_phase in [:rolled_back, :post_execution]
    end
  end

  # ---------------------------------------------------------------------------
  # Validation History Tests
  # ---------------------------------------------------------------------------

  describe "validation history tracking" do
    test "history accumulates across phases" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      assert length(inbound.validation_history) == 1

      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)
      assert length(pre_exec.validation_history) == 2

      {:ok, _result, executed} =
        BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> :done end)

      # Checkpoints added
      assert executed.checkpoints != []

      {:ok, post_exec} = BidirectionalValidator.validate_post_execution(executed)
      assert length(post_exec.validation_history) == 3

      {:ok, completed} = BidirectionalValidator.integrate_feedback(post_exec, valid_outcome())
      assert length(completed.validation_history) == 4
    end

    test "history events have timestamps" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, validated} = BidirectionalValidator.validate_inbound(context, valid_request())

      for event <- validated.validation_history do
        assert %DateTime{} = event.timestamp
      end
    end

    test "history is in reverse chronological order" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :read_only,
          source: "test"
        })

      {:ok, inbound} = BidirectionalValidator.validate_inbound(context, valid_request())
      {:ok, pre_exec} = BidirectionalValidator.validate_pre_execution(inbound)

      [latest, older] = pre_exec.validation_history

      assert DateTime.compare(latest.timestamp, older.timestamp) in [:gt, :eq]
    end
  end
end
