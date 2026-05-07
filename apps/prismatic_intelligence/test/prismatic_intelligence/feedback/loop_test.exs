defmodule PrismaticIntelligence.Feedback.LoopTest do
  use ExUnit.Case

  alias PrismaticIntelligence.AgentProfile.Registry, as: ProfileRegistry
  alias PrismaticIntelligence.Feedback.Loop
  alias PrismaticIntelligence.Types.Feedback

  setup do
    for mod <- [ProfileRegistry, Loop] do
      case Process.whereis(mod) do
        nil -> {:ok, _} = mod.start_link([])
        _pid -> :ok
      end
    end

    :ok
  end

  describe "process_feedback/1" do
    test "processes evaluation feedback" do
      feedback = Feedback.from_evaluation("e1", "d1", "test-agent", :false_positive, -0.05)

      assert :ok = Loop.process_feedback(feedback)

      # Verify agent profile was updated
      {:ok, profile} = ProfileRegistry.get_profile("test-agent")
      assert profile.fail_count >= 1
    end

    test "bounds extreme adjustments" do
      # Large negative adjustment should be bounded
      feedback = Feedback.from_evaluation("e2", "d2", "test-agent-2", nil, -0.5)
      assert :ok = Loop.process_feedback(feedback)

      # The actual adjustment applied should be bounded to max 0.15
      recent = Loop.recent_feedback(limit: 1)
      last = hd(recent)
      assert abs(last.adjustment) <= 0.15
    end

    test "processes user correction feedback" do
      feedback = Feedback.from_user_correction("d3", "test-agent-3", 0.05, %{reason: "good"})
      assert :ok = Loop.process_feedback(feedback)

      {:ok, profile} = ProfileRegistry.get_profile("test-agent-3")
      assert profile.pass_count >= 1
    end
  end

  describe "submit_user_correction/4" do
    test "creates and processes user feedback" do
      assert :ok = Loop.submit_user_correction("d4", "correction-agent", 0.1, %{note: "accurate"})

      {:ok, profile} = ProfileRegistry.get_profile("correction-agent")
      assert profile.pass_count >= 1
    end
  end

  describe "statistics/0" do
    test "returns feedback statistics" do
      stats = Loop.statistics()

      assert is_integer(stats.total_feedback)
      assert is_float(stats.avg_adjustment)
      assert stats.trend in [:insufficient_data, :improving, :stable, :degrading]
    end
  end

  describe "recent_feedback/1" do
    test "returns recent feedback items" do
      feedback = Feedback.from_evaluation("e5", "d5", "recent-agent", nil, 0.02)
      Loop.process_feedback(feedback)

      recent = Loop.recent_feedback(limit: 5)
      assert is_list(recent)
    end
  end
end
