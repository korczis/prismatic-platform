defmodule PrismaticIssueIntel.CorrelationTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.{Correlation, Feedback}

  setup do
    Feedback.reset_all()
    :ok
  end

  describe "correlate_implementation_success/2" do
    test "success status with no high feedback yields strong confidence" do
      result = Correlation.correlate_implementation_success("iss-1", %{status: :success})

      assert result.confidence >= 0.8
      assert Enum.any?(result.recommendations, &String.contains?(&1, "safe to close"))
    end

    test "success status WITH high-severity feedback downgrades confidence" do
      Feedback.record(Feedback.new("iss-1", :reviewer, severity: :critical))

      result = Correlation.correlate_implementation_success("iss-1", %{status: :success})

      assert result.confidence == 0.6
      assert Enum.any?(result.recommendations, &String.contains?(&1, "re-review"))
    end

    test "failure status records automatic feedback + weak confidence" do
      result =
        Correlation.correlate_implementation_success("iss-1", %{
          status: :failure,
          failed_tests: 3,
          passed_tests: 0
        })

      assert result.confidence == 0.3
      assert Enum.any?(result.recommendations, &String.contains?(&1, "test_plan"))

      # Auto-feedback recorded
      assert Feedback.aggregate("iss-1").feedback_count == 1
      assert hd(Feedback.list("iss-1")).feedback_type == :implementation_outcome
    end

    test "flaky status yields moderate confidence + stabilization recommendation" do
      result = Correlation.correlate_implementation_success("iss-1", %{status: :flaky})

      assert result.confidence == 0.6
      assert Enum.any?(result.recommendations, &String.contains?(&1, "stabilize"))
    end
  end

  describe "correlate_regression/2" do
    test "records :regression feedback automatically" do
      Correlation.correlate_regression("iss-1", %{test_name: "MyTest.regression_x"})

      records = Feedback.list("iss-1")
      assert length(records) == 1
      assert hd(records).feedback_type == :regression
      assert hd(records).severity == :high
    end

    test "first regression yields moderate confidence" do
      result = Correlation.correlate_regression("iss-1", %{test_name: "T1"})

      assert result.confidence == 0.6
    end

    test "multiple regressions escalate confidence + recommend refactor" do
      Correlation.correlate_regression("iss-1", %{test_name: "T1"})
      _r1 = Correlation.correlate_regression("iss-1", %{test_name: "T2"})
      result = Correlation.correlate_regression("iss-1", %{test_name: "T3"})

      assert result.confidence == 0.95
      assert Enum.any?(result.recommendations, &String.contains?(&1, "architectural refactor"))
    end
  end

  describe "correlate_rollback/2" do
    test "records :rollback feedback automatically with critical severity" do
      Correlation.correlate_rollback("iss-1", %{
        rollback_sha: "abc123",
        reason: "metrics spike",
        triggered_by: :alert
      })

      records = Feedback.list("iss-1")
      assert length(records) == 1
      assert hd(records).feedback_type == :rollback
      assert hd(records).severity == :critical
    end

    test ":alert trigger yields high confidence" do
      result =
        Correlation.correlate_rollback("iss-1", %{rollback_sha: "x", triggered_by: :alert})

      assert result.confidence == 0.95
    end

    test ":human trigger yields strong (not high) confidence" do
      result =
        Correlation.correlate_rollback("iss-1", %{rollback_sha: "x", triggered_by: :human})

      assert result.confidence == 0.85
    end
  end

  describe "suggest_improvements/1" do
    test "returns no-signal result when no feedback exists" do
      result = Correlation.suggest_improvements("never-seen")

      assert result.confidence == 0.0
      assert result.recommendations == []
    end

    test "synthesizes recommendations from feedback aggregate" do
      Feedback.record(Feedback.new("iss-1", :ai_confusion, severity: :high))
      Feedback.record(Feedback.new("iss-1", :missing_context, severity: :medium))

      result = Correlation.suggest_improvements("iss-1")

      assert result.confidence > 0.0
      assert length(result.recommendations) >= 2

      assert Enum.any?(result.recommendations, fn r ->
               String.contains?(r, "AI agents misinterpreted")
             end)

      assert Enum.any?(result.recommendations, fn r ->
               String.contains?(r, "lacked context")
             end)
    end

    test "confidence grows with feedback count (capped)" do
      Enum.each(1..10, fn _ ->
        Feedback.record(Feedback.new("iss-1", :reviewer))
      end)

      result = Correlation.suggest_improvements("iss-1")
      assert result.confidence <= 0.95
      assert result.confidence > 0.5
    end
  end
end
