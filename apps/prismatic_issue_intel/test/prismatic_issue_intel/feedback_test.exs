defmodule PrismaticIssueIntel.FeedbackTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.Feedback

  setup do
    Feedback.reset_all()
    :ok
  end

  describe "new/3" do
    test "builds a struct with defaults" do
      fb = Feedback.new("iss-1", :reviewer)

      assert fb.issue_id == "iss-1"
      assert fb.feedback_type == :reviewer
      assert fb.severity == :medium
      assert fb.evidence == %{}
      assert is_nil(fb.suggestion)
      assert fb.reporter == :human
      assert %DateTime{} = fb.recorded_at
    end

    test "accepts custom severity + evidence + suggestion + reporter" do
      fb =
        Feedback.new("iss-2", :regression,
          severity: :high,
          evidence: %{sha: "abc123"},
          suggestion: "Add invariant test",
          reporter: :ci
        )

      assert fb.severity == :high
      assert fb.evidence == %{sha: "abc123"}
      assert fb.suggestion == "Add invariant test"
      assert fb.reporter == :ci
    end

    test "raises on invalid severity" do
      assert_raise ArgumentError, ~r/invalid severity/, fn ->
        Feedback.new("iss-3", :reviewer, severity: :catastrophic)
      end
    end

    test "raises on invalid reporter" do
      assert_raise ArgumentError, ~r/invalid reporter/, fn ->
        Feedback.new("iss-3", :reviewer, reporter: :alien)
      end
    end

    test "rejects unknown feedback_type at compile guard" do
      # FunctionClauseError because `feedback_type in @valid_feedback_types`
      # guard excludes unknown atoms.
      assert_raise FunctionClauseError, fn ->
        Feedback.new("iss-3", :totally_made_up_type)
      end
    end
  end

  describe "record/1" do
    test "persists record + returns {:ok, fb}" do
      fb = Feedback.new("iss-1", :reviewer)
      assert {:ok, ^fb} = Feedback.record(fb)
    end

    test "rejects non-struct input" do
      assert {:error, {:invalid_feedback_struct, _}} = Feedback.record(%{not: "a struct"})
    end
  end

  describe "list/1" do
    test "returns [] when no records exist" do
      assert Feedback.list("never-recorded") == []
    end

    test "returns all records for an issue (bag semantics)" do
      fb1 = Feedback.new("iss-1", :reviewer, severity: :low)
      fb2 = Feedback.new("iss-1", :regression, severity: :high)
      fb3 = Feedback.new("iss-other", :rollback, severity: :critical)

      Feedback.record(fb1)
      Feedback.record(fb2)
      Feedback.record(fb3)

      records = Feedback.list("iss-1")
      assert length(records) == 2
      assert Enum.all?(records, fn r -> r.issue_id == "iss-1" end)
    end
  end

  describe "aggregate/1" do
    test "returns zero-state for issue with no feedback" do
      agg = Feedback.aggregate("none")

      assert agg.feedback_count == 0
      assert agg.types == []
      assert agg.reporters == []
      assert agg.highest_severity == :none
    end

    test "counts records + computes severity distribution" do
      Feedback.record(Feedback.new("iss-1", :reviewer, severity: :low))
      Feedback.record(Feedback.new("iss-1", :reviewer, severity: :medium))
      Feedback.record(Feedback.new("iss-1", :regression, severity: :high))

      agg = Feedback.aggregate("iss-1")

      assert agg.feedback_count == 3
      assert agg.severity_distribution[:low] == 1
      assert agg.severity_distribution[:medium] == 1
      assert agg.severity_distribution[:high] == 1
      assert agg.severity_distribution[:critical] == 0
    end

    test "identifies unique types + reporters" do
      Feedback.record(Feedback.new("iss-1", :reviewer, reporter: :human))
      Feedback.record(Feedback.new("iss-1", :regression, reporter: :ci))
      Feedback.record(Feedback.new("iss-1", :reviewer, reporter: :human))

      agg = Feedback.aggregate("iss-1")

      assert :reviewer in agg.types
      assert :regression in agg.types
      assert length(agg.types) == 2

      assert :human in agg.reporters
      assert :ci in agg.reporters
      assert length(agg.reporters) == 2
    end

    test "identifies highest severity" do
      Feedback.record(Feedback.new("iss-1", :reviewer, severity: :low))
      Feedback.record(Feedback.new("iss-1", :regression, severity: :critical))
      Feedback.record(Feedback.new("iss-1", :reviewer, severity: :medium))

      assert Feedback.aggregate("iss-1").highest_severity == :critical
    end
  end

  describe "clear/1" do
    test "removes all records for issue + returns count deleted" do
      Feedback.record(Feedback.new("iss-1", :reviewer))
      Feedback.record(Feedback.new("iss-1", :reviewer))
      Feedback.record(Feedback.new("iss-2", :reviewer))

      assert Feedback.clear("iss-1") == 2
      assert Feedback.list("iss-1") == []
      assert length(Feedback.list("iss-2")) == 1
    end
  end

  describe "constants" do
    test "valid_feedback_types/0 returns 8 canonical types" do
      assert length(Feedback.valid_feedback_types()) == 8
      assert :reviewer in Feedback.valid_feedback_types()
      assert :rollback in Feedback.valid_feedback_types()
    end

    test "valid_severities/0 returns 4 ascending severities" do
      assert Feedback.valid_severities() == [:low, :medium, :high, :critical]
    end

    test "valid_reporters/0 returns 4 reporters" do
      assert Feedback.valid_reporters() == [:human, :ci, :hook, :runtime]
    end
  end
end
