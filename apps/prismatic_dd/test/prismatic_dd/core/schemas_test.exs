defmodule PrismaticDd.Core.SchemasTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticDd.Core.CalibrationEvent
  alias PrismaticDd.Core.Decision
  alias PrismaticDd.Core.DecisionInput
  alias PrismaticDd.Core.Evaluation
  alias PrismaticDd.Core.Hypothesis
  alias PrismaticDd.Core.Outcome

  describe "DecisionInput changeset" do
    test "valid changeset with required fields" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        title: "Test",
        problem_statement: "Should we proceed?"
      })

      assert cs.valid?
    end

    test "invalid without title" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        problem_statement: "Test"
      })

      refute cs.valid?
      assert %{title: _} = errors_on(cs)
    end

    test "invalid without problem_statement" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        title: "Test"
      })

      refute cs.valid?
      assert %{problem_statement: _} = errors_on(cs)
    end

    test "rejects invalid status" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        title: "T",
        problem_statement: "P",
        status: "invalid_status"
      })

      refute cs.valid?
    end

    test "rejects invalid source_type" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        title: "T",
        problem_statement: "P",
        source_type: "invalid_source"
      })

      refute cs.valid?
    end

    test "accepts all valid statuses" do
      for status <- ~w(pending processing decided outcome_recorded) do
        cs = DecisionInput.changeset(%DecisionInput{}, %{
          title: "T",
          problem_statement: "P",
          status: status
        })

        assert cs.valid?, "Expected #{status} to be valid"
      end
    end

    test "accepts all valid source_types" do
      for source <- ~w(manual api system) do
        cs = DecisionInput.changeset(%DecisionInput{}, %{
          title: "T",
          problem_statement: "P",
          source_type: source
        })

        assert cs.valid?, "Expected #{source} to be valid"
      end
    end

    test "defaults to pending status and manual source" do
      cs = DecisionInput.changeset(%DecisionInput{}, %{
        title: "T",
        problem_statement: "P"
      })

      assert cs.valid?
      # Schema defaults
      assert %DecisionInput{}.status == "pending"
      assert %DecisionInput{}.source_type == "manual"
    end
  end

  describe "Hypothesis changeset" do
    test "valid changeset" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{
        decision_input_id: Ecto.UUID.generate(),
        ordinal: 1,
        claim: "Proceed with plan A"
      })

      assert cs.valid?
    end

    test "invalid without claim" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{
        decision_input_id: Ecto.UUID.generate(),
        ordinal: 1
      })

      refute cs.valid?
    end

    test "invalid with ordinal <= 0" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{
        decision_input_id: Ecto.UUID.generate(),
        ordinal: 0,
        claim: "Test"
      })

      refute cs.valid?
    end

    test "accepts optional fields" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{
        decision_input_id: Ecto.UUID.generate(),
        ordinal: 1,
        claim: "Test",
        reasoning_summary: "Because reasons",
        assumptions: ["A", "B"],
        supporting_signals: ["S1"],
        contradictory_signals: ["C1"]
      })

      assert cs.valid?
    end
  end

  describe "Evaluation changeset" do
    test "valid changeset" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.8,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        evaluator_version: "1.0.0"
      })

      assert cs.valid?
    end

    test "rejects confidence_score > 1.0" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 1.1,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        evaluator_version: "1.0.0"
      })

      refute cs.valid?
    end

    test "rejects confidence_score < 0.0" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: -0.1,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        evaluator_version: "1.0.0"
      })

      refute cs.valid?
    end

    test "rejects uncertainty_score out of range" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.5,
        uncertainty_score: 1.5,
        risk_score: 0.3,
        evaluator_version: "1.0.0"
      })

      refute cs.valid?
    end

    test "rejects risk_score out of range" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.5,
        uncertainty_score: 0.2,
        risk_score: -0.5,
        evaluator_version: "1.0.0"
      })

      refute cs.valid?
    end

    test "validates optional novelty_score bounds" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.5,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        evaluator_version: "1.0.0",
        novelty_score: 1.5
      })

      refute cs.valid?
    end

    test "accepts valid novelty_score" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.5,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        evaluator_version: "1.0.0",
        novelty_score: 0.7
      })

      assert cs.valid?
    end

    test "boundary values 0.0 and 1.0 are accepted" do
      cs = Evaluation.changeset(%Evaluation{}, %{
        hypothesis_id: Ecto.UUID.generate(),
        confidence_score: 0.0,
        uncertainty_score: 1.0,
        risk_score: 0.0,
        evaluator_version: "1.0.0"
      })

      assert cs.valid?
    end
  end

  describe "Decision changeset" do
    test "valid changeset" do
      cs = Decision.changeset(%Decision{}, %{
        decision_input_id: Ecto.UUID.generate(),
        selected_hypothesis_id: Ecto.UUID.generate(),
        decision_score: 0.65,
        confidence_score: 0.8,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        selection_rationale: "Highest score",
        engine_version: "1.0.0",
        deterministic_fingerprint: "abc123"
      })

      assert cs.valid?
    end

    test "requires all core fields" do
      cs = Decision.changeset(%Decision{}, %{})

      refute cs.valid?
      errors = errors_on(cs)

      assert Map.has_key?(errors, :decision_input_id)
      assert Map.has_key?(errors, :selection_rationale)
      assert Map.has_key?(errors, :engine_version)
      assert Map.has_key?(errors, :deterministic_fingerprint)
    end
  end

  describe "Outcome changeset" do
    test "valid changeset" do
      cs = Outcome.changeset(%Outcome{}, %{
        decision_id: Ecto.UUID.generate(),
        outcome_label: "success",
        success_score: 0.85,
        measured_at: DateTime.utc_now()
      })

      assert cs.valid?
    end

    test "rejects invalid outcome_label" do
      cs = Outcome.changeset(%Outcome{}, %{
        decision_id: Ecto.UUID.generate(),
        outcome_label: "amazing",
        success_score: 0.85,
        measured_at: DateTime.utc_now()
      })

      refute cs.valid?
    end

    test "accepts all valid labels" do
      for label <- ~w(success failure partial inconclusive) do
        cs = Outcome.changeset(%Outcome{}, %{
          decision_id: Ecto.UUID.generate(),
          outcome_label: label,
          success_score: 0.5,
          measured_at: DateTime.utc_now()
        })

        assert cs.valid?, "Expected #{label} to be valid"
      end
    end

    test "rejects success_score out of bounds" do
      cs = Outcome.changeset(%Outcome{}, %{
        decision_id: Ecto.UUID.generate(),
        outcome_label: "success",
        success_score: 1.5,
        measured_at: DateTime.utc_now()
      })

      refute cs.valid?
    end
  end

  describe "CalibrationEvent changeset" do
    test "valid changeset" do
      cs = CalibrationEvent.changeset(%CalibrationEvent{}, %{
        decision_id: Ecto.UUID.generate(),
        predicted_confidence: 0.8,
        observed_success: 0.6,
        calibration_delta: -0.2,
        absolute_error: 0.2,
        bucket: "0.8-0.9",
        model_version: "1.0.0"
      })

      assert cs.valid?
    end

    test "rejects predicted_confidence out of range" do
      cs = CalibrationEvent.changeset(%CalibrationEvent{}, %{
        decision_id: Ecto.UUID.generate(),
        predicted_confidence: 1.5,
        observed_success: 0.6,
        calibration_delta: -0.2,
        absolute_error: 0.2,
        bucket: "0.8-0.9",
        model_version: "1.0.0"
      })

      refute cs.valid?
    end

    test "rejects negative absolute_error" do
      cs = CalibrationEvent.changeset(%CalibrationEvent{}, %{
        decision_id: Ecto.UUID.generate(),
        predicted_confidence: 0.8,
        observed_success: 0.6,
        calibration_delta: -0.2,
        absolute_error: -0.1,
        bucket: "0.8-0.9",
        model_version: "1.0.0"
      })

      refute cs.valid?
    end
  end

  defp errors_on(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end
end
