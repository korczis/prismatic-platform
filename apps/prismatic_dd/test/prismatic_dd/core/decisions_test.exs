defmodule PrismaticDd.DecisionsTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias PrismaticDd.Decisions

  # Integration tests require database
  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    :ok
  end

  describe "create_decision_input/1" do
    test "creates a decision input with valid attrs" do
      attrs = %{
        title: "Should we invest?",
        problem_statement: "Evaluate investment opportunity in company X"
      }

      assert {:ok, input} = Decisions.create_decision_input(attrs)
      assert input.title == "Should we invest?"
      assert input.status == "pending"
      assert input.source_type == "manual"
    end

    test "rejects input without problem_statement" do
      assert {:error, changeset} = Decisions.create_decision_input(%{title: "Test"})
      assert %{problem_statement: _} = errors_on(changeset)
    end

    test "rejects input without title" do
      assert {:error, changeset} = Decisions.create_decision_input(%{problem_statement: "Test"})
      assert %{title: _} = errors_on(changeset)
    end

    test "accepts structured_data and constraints" do
      attrs = %{
        title: "Test",
        problem_statement: "Problem",
        structured_data: %{"revenue" => 1_000_000},
        constraints: %{"budget" => "limited"}
      }

      assert {:ok, input} = Decisions.create_decision_input(attrs)
      assert input.structured_data == %{"revenue" => 1_000_000}
      assert input.constraints == %{"budget" => "limited"}
    end
  end

  describe "run_pipeline/1" do
    test "runs full pipeline and returns trace" do
      attrs = %{
        title: "Should we invest in Acme Corp?",
        problem_statement: "Evaluate investment opportunity based on revenue and team size",
        structured_data: %{"revenue" => 1_000_000, "employees" => 50},
        constraints: %{"budget" => "limited"}
      }

      assert {:ok, trace} = Decisions.run_pipeline(attrs)

      # Input created
      assert trace.input.title == "Should we invest in Acme Corp?"
      assert trace.input.status == "decided"

      # Hypotheses generated (at least 3)
      assert length(trace.hypotheses) >= 3

      # Evaluations computed (one per hypothesis)
      assert length(trace.evaluations) == length(trace.hypotheses)

      for eval <- trace.evaluations do
        assert eval.confidence_score >= 0.0 and eval.confidence_score <= 1.0
        assert eval.uncertainty_score >= 0.0 and eval.uncertainty_score <= 1.0
        assert eval.risk_score >= 0.0 and eval.risk_score <= 1.0
        assert eval.evaluator_version == PrismaticDd.Core.Scorer.engine_version()
      end

      # Decision made
      assert trace.decision != nil
      assert trace.decision.decision_score >= 0.0
      assert trace.decision.confidence_score >= 0.0
      assert is_binary(trace.decision.selection_rationale)
      assert is_binary(trace.decision.deterministic_fingerprint)
      assert String.length(trace.decision.deterministic_fingerprint) == 64

      # Selected hypothesis is one of the generated ones
      hypothesis_ids = Enum.map(trace.hypotheses, & &1.id)
      assert trace.decision.selected_hypothesis_id in hypothesis_ids
    end

    test "rejects invalid input" do
      assert {:error, _} = Decisions.run_pipeline(%{title: ""})
    end

    test "includes duration_us in trace" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Duration test",
        problem_statement: "Pipeline timing"
      })

      assert is_integer(trace.duration_us)
      assert trace.duration_us > 0
    end

    test "accepts profile option" do
      {:ok, trace} = Decisions.run_pipeline(
        %{title: "Profile test", problem_statement: "Testing finance profile"},
        profile: "finance"
      )

      assert trace.decision.reasoning_trace["profile"] == "finance"
    end

    test "includes stability analysis in decision trace" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Stability test",
        problem_statement: "Check stability metrics"
      })

      stability = trace.decision.reasoning_trace["stability"]
      assert stability != nil
      assert stability["level"] in ["very_stable", "stable", "marginal", "unstable"]
      assert is_number(stability["margin"])
      assert is_number(stability["flip_probability"])
    end

    test "rejects excessively large input" do
      # Generate data guaranteed > 10MB when serialized
      giant_data = Map.new(1..50_000, fn i -> {"key_#{i}", String.duplicate("abcdefghij_#{i}_", 50)} end)

      result = Decisions.run_pipeline(%{
        title: "Huge input",
        problem_statement: "This is too big",
        structured_data: giant_data
      })

      assert {:error, :input_too_large} = result
    end

    test "deterministic: same input produces same fingerprint" do
      attrs = %{
        title: "Determinism test",
        problem_statement: "Same input should produce same fingerprint",
        structured_data: %{"key" => "value"},
        source_type: "api"
      }

      {:ok, trace1} = Decisions.run_pipeline(attrs)
      {:ok, trace2} = Decisions.run_pipeline(Map.put(attrs, :title, "Determinism test"))

      # Same fingerprint (title is included in fingerprint)
      assert trace1.decision.deterministic_fingerprint == trace2.decision.deterministic_fingerprint
    end
  end

  describe "attach_outcome/2" do
    test "attaches outcome and creates calibration event" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Outcome test",
        problem_statement: "Testing outcome attachment"
      })

      outcome_attrs = %{
        outcome_label: "success",
        success_score: 0.85,
        measured_at: DateTime.utc_now(),
        notes: "Deal closed successfully"
      }

      assert {:ok, result} = Decisions.attach_outcome(trace.decision.id, outcome_attrs)
      assert result.outcome.outcome_label == "success"
      assert result.outcome.success_score == 0.85

      # Calibration event created
      assert result.calibration.predicted_confidence == trace.decision.confidence_score
      assert result.calibration.observed_success == 0.85
      assert is_float(result.calibration.calibration_delta)
      assert is_float(result.calibration.absolute_error)
      assert is_binary(result.calibration.bucket)
      assert result.calibration.model_version == PrismaticDd.Core.Scorer.engine_version()
    end

    test "rejects invalid outcome_label" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Test",
        problem_statement: "Test"
      })

      assert {:error, _} = Decisions.attach_outcome(trace.decision.id, %{
        outcome_label: "invalid_label",
        success_score: 0.5,
        measured_at: DateTime.utc_now()
      })
    end

    test "rejects success_score out of range" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Test",
        problem_statement: "Test"
      })

      assert {:error, _} = Decisions.attach_outcome(trace.decision.id, %{
        outcome_label: "success",
        success_score: 1.5,
        measured_at: DateTime.utc_now()
      })
    end

    test "returns error for non-existent decision" do
      assert {:error, :decision_not_found} =
               Decisions.attach_outcome(Ecto.UUID.generate(), %{
                 outcome_label: "success",
                 success_score: 0.5,
                 measured_at: DateTime.utc_now()
               })
    end

    test "updates input status to outcome_recorded" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Status test",
        problem_statement: "Testing status update"
      })

      {:ok, _} = Decisions.attach_outcome(trace.decision.id, %{
        outcome_label: "failure",
        success_score: 0.2,
        measured_at: DateTime.utc_now()
      })

      input = Decisions.get_decision_input(trace.input.id)
      assert input.status == "outcome_recorded"
    end
  end

  describe "get_decision_trace/1" do
    test "returns full trace with all associations" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Trace test",
        problem_statement: "Testing trace retrieval"
      })

      result = Decisions.get_decision_trace(trace.input.id)

      assert result.input.id == trace.input.id
      assert length(result.hypotheses) >= 3

      for h <- result.hypotheses do
        assert h.evaluation != nil
      end

      assert result.decision != nil
      assert result.calibration_events == []
    end

    test "includes calibration events after outcome" do
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Cal trace test",
        problem_statement: "Testing calibration in trace"
      })

      {:ok, _} = Decisions.attach_outcome(trace.decision.id, %{
        outcome_label: "success",
        success_score: 0.7,
        measured_at: DateTime.utc_now()
      })

      result = Decisions.get_decision_trace(trace.input.id)

      assert length(result.calibration_events) == 1
      assert hd(result.calibration_events).observed_success == 0.7
    end

    test "returns nil for non-existent input" do
      assert Decisions.get_decision_trace(Ecto.UUID.generate()) == nil
    end
  end

  describe "calibration_summary/0" do
    test "returns empty summary with no data" do
      summary = Decisions.calibration_summary()

      assert summary.total_events == 0
      assert summary.mean_absolute_error == 0.0
    end

    test "returns summary after outcomes recorded" do
      # Create two decisions with outcomes
      {:ok, t1} = Decisions.run_pipeline(%{title: "Cal1", problem_statement: "P1"})

      {:ok, _} = Decisions.attach_outcome(t1.decision.id, %{
        outcome_label: "success",
        success_score: 0.8,
        measured_at: DateTime.utc_now()
      })

      {:ok, t2} = Decisions.run_pipeline(%{title: "Cal2", problem_statement: "P2"})

      {:ok, _} = Decisions.attach_outcome(t2.decision.id, %{
        outcome_label: "failure",
        success_score: 0.2,
        measured_at: DateTime.utc_now()
      })

      summary = Decisions.calibration_summary()

      assert summary.total_events == 2
      assert summary.mean_absolute_error > 0.0
      assert map_size(summary.buckets) > 0
    end
  end

  describe "list_decision_inputs/1" do
    test "lists inputs ordered by inserted_at desc" do
      {:ok, _} = Decisions.run_pipeline(%{title: "First", problem_statement: "P1"})
      {:ok, _} = Decisions.run_pipeline(%{title: "Second", problem_statement: "P2"})

      inputs = Decisions.list_decision_inputs()

      assert length(inputs) >= 2
      assert hd(inputs).title == "Second"
    end

    test "filters by status" do
      {:ok, _} = Decisions.run_pipeline(%{title: "Decided", problem_statement: "P"})
      {:ok, _} = Decisions.create_decision_input(%{title: "Pending", problem_statement: "P"})

      decided = Decisions.list_decision_inputs(status: "decided")
      pending = Decisions.list_decision_inputs(status: "pending")

      assert Enum.all?(decided, &(&1.status == "decided"))
      assert Enum.all?(pending, &(&1.status == "pending"))
    end
  end

  describe "regression: selection determinism" do
    test "high-risk hypothesis loses to lower-risk equally confident hypothesis" do
      # Both have same support signals, but different contradiction profiles
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Risk regression test",
        problem_statement: "The first hypothesis should not be selected if it has more risk",
        structured_data: %{"a" => 1, "b" => 2}
      })

      # The "Reject" (contrary) hypothesis should have higher risk and not be selected
      selected = Enum.find(trace.hypotheses, &(&1.id == trace.decision.selected_hypothesis_id))
      assert selected != nil

      # The selected hypothesis should not be the "Reject" one
      refute selected.claim =~ "Reject"
    end
  end

  # Helper to extract changeset errors
  defp errors_on(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end
end
