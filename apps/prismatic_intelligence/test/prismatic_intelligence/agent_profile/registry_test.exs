defmodule PrismaticIntelligence.AgentProfile.RegistryTest do
  use ExUnit.Case

  alias PrismaticIntelligence.AgentProfile.Registry
  alias PrismaticIntelligence.Types.Feedback

  setup do
    case Process.whereis(Registry) do
      nil -> {:ok, _} = Registry.start_link([])
      _pid -> :ok
    end

    :ok
  end

  describe "get_profile/1" do
    test "returns default profile for new agent" do
      {:ok, profile} = Registry.get_profile("new-agent-#{:rand.uniform(10000)}")

      assert profile.decision_count == 0
      assert profile.pass_count == 0
      assert profile.fail_count == 0
      assert profile.accuracy == 0.0
      assert profile.avg_confidence == 0.0
      assert profile.specialization_scores == %{}
    end
  end

  describe "apply_feedback/1" do
    test "updates profile on positive feedback" do
      agent_id = "positive-agent-#{:rand.uniform(10000)}"
      feedback = Feedback.from_evaluation("e1", "d1", agent_id, nil, 0.05)

      :ok = Registry.apply_feedback(feedback)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert profile.pass_count == 1
      assert profile.fail_count == 0
      assert profile.accuracy == 1.0
    end

    test "updates profile on negative feedback" do
      agent_id = "negative-agent-#{:rand.uniform(10000)}"
      feedback = Feedback.from_evaluation("e2", "d2", agent_id, :false_positive, -0.1)

      :ok = Registry.apply_feedback(feedback)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert profile.pass_count == 0
      assert profile.fail_count == 1
      assert profile.accuracy == 0.0
    end

    test "computes rolling accuracy" do
      agent_id = "rolling-agent-#{:rand.uniform(10000)}"

      # 3 passes
      for i <- 1..3 do
        f = Feedback.from_evaluation("e#{i}", "d#{i}", agent_id, nil, 0.01)
        :ok = Registry.apply_feedback(f)
      end

      # 1 fail
      f = Feedback.from_evaluation("e4", "d4", agent_id, :false_positive, -0.05)
      :ok = Registry.apply_feedback(f)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert profile.pass_count == 3
      assert profile.fail_count == 1
      assert_in_delta profile.accuracy, 0.75, 0.01
    end

    test "stores feedback history" do
      agent_id = "history-agent-#{:rand.uniform(10000)}"
      f = Feedback.from_evaluation("e1", "d1", agent_id, nil, 0.02)
      :ok = Registry.apply_feedback(f)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert length(profile.feedback_history) == 1
    end
  end

  describe "record_participation/4" do
    test "increments decision count" do
      agent_id = "participating-agent-#{:rand.uniform(10000)}"

      :ok = Registry.record_participation(agent_id, :bayesian, 0.8, :osint)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert profile.decision_count == 1
      assert profile.avg_confidence == 0.8
    end

    test "updates specialization scores" do
      agent_id = "specialist-agent-#{:rand.uniform(10000)}"

      :ok = Registry.record_participation(agent_id, :bayesian, 0.7, :osint)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert Map.get(profile.specialization_scores, :osint, 0.0) > 0.0
    end

    test "tracks strategy performance" do
      agent_id = "strategy-agent-#{:rand.uniform(10000)}"

      :ok = Registry.record_participation(agent_id, :bayesian, 0.8)
      :ok = Registry.record_participation(agent_id, :monte_carlo, 0.6)

      {:ok, profile} = Registry.get_profile(agent_id)
      assert Map.has_key?(profile.strategy_performance, :bayesian)
      assert Map.has_key?(profile.strategy_performance, :monte_carlo)
    end
  end

  describe "top_agents_for/2" do
    test "returns top agents for a domain" do
      # Create agents with osint specialization
      for i <- 1..3 do
        agent_id = "top-osint-#{i}-#{:rand.uniform(10000)}"
        :ok = Registry.record_participation(agent_id, :bayesian, 0.8, :osint)

        f = Feedback.from_evaluation("e#{i}", "d#{i}", agent_id, nil, 0.02)
        :ok = Registry.apply_feedback(f)
      end

      top = Registry.top_agents_for(:osint, limit: 5)
      assert is_list(top)
    end
  end

  describe "calibration_error/1" do
    test "returns 0.0 for new agent" do
      error = Registry.calibration_error("calibration-new-#{:rand.uniform(10000)}")
      assert error == 0.0
    end
  end
end
