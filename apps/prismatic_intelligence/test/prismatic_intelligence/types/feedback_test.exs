defmodule PrismaticIntelligence.Types.FeedbackTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligence.Types.Feedback

  describe "from_evaluation/5" do
    test "creates evaluation feedback" do
      f = Feedback.from_evaluation("e1", "d1", "agent-1", :false_positive, -0.1)
      assert f.source == :evaluation
      assert f.evaluation_id == "e1"
      assert f.decision_id == "d1"
      assert f.agent_id == "agent-1"
      assert f.failure_class == :false_positive
      assert f.adjustment == -0.1
      assert f.applied == false
    end
  end

  describe "from_user_correction/4" do
    test "creates user correction feedback" do
      f = Feedback.from_user_correction("d1", "agent-1", 0.05, %{reason: "correct"})
      assert f.source == :user_correction
      assert f.evaluation_id == nil
      assert f.adjustment == 0.05
      assert f.context == %{reason: "correct"}
    end

    test "creates with default context" do
      f = Feedback.from_user_correction("d1", "agent-1", 0.05)
      assert f.context == %{}
    end
  end

  describe "mark_applied/1" do
    test "marks feedback as applied" do
      f = Feedback.from_evaluation("e1", "d1", "agent-1", nil, 0.05)
      applied = Feedback.mark_applied(f)
      assert applied.applied == true
      assert applied.applied_at != nil
    end

    test "only marks unapplied feedback" do
      f = Feedback.from_evaluation("e1", "d1", "agent-1", nil, 0.05)
      applied = Feedback.mark_applied(f)

      assert_raise FunctionClauseError, fn ->
        Feedback.mark_applied(applied)
      end
    end
  end
end
