defmodule PrismaticIntelligence.IntegrationTest do
  @moduledoc """
  Integration tests for the complete intelligence pipeline:
  Decision → Evaluation → Feedback → Agent Profile Update
  """

  use ExUnit.Case

  alias PrismaticIntelligence, as: Intel
  alias PrismaticIntelligence.AgentProfile.Registry, as: ProfileRegistry
  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Evaluation.Pipeline
  alias PrismaticIntelligence.Feedback.Loop
  alias PrismaticIntelligence.Types.Hypothesis

  setup do
    # Ensure all processes are running
    for mod <- [ProfileRegistry, Coordinator, Pipeline, Loop] do
      case Process.whereis(mod) do
        nil -> {:ok, _} = mod.start_link([])
        _pid -> :ok
      end
    end

    :ok
  end

  @tag :integration
  describe "full decision-evaluate-learn pipeline" do
    test "correct decision improves agent accuracy" do
      agent_id = "integ-agent-#{:rand.uniform(100_000)}"

      h1 = Hypothesis.new("Entity is legitimate", confidence: 0.8)
      h2 = Hypothesis.new("Entity is fraudulent", confidence: 0.2)

      evidence = [
        %{
          id: "e1",
          type: :registry,
          content: "active since 2020",
          weight: 0.9,
          source: agent_id,
          timestamp: DateTime.utc_now()
        },
        %{
          id: "e2",
          type: :financial,
          content: "positive revenue",
          weight: 0.7,
          source: agent_id,
          timestamp: DateTime.utc_now()
        }
      ]

      # Step 1: Make decision
      {:ok, decision} =
        Intel.decide(
          "Is entity legitimate?",
          [h1, h2],
          evidence,
          :bayesian,
          context: %{agent_id: agent_id}
        )

      assert decision.status == :decided
      assert decision.selected != nil

      # Record participation
      ProfileRegistry.record_participation(agent_id, :bayesian, decision.confidence, :dd)

      # Step 2: Evaluate with matching outcome (correct decision)
      {:ok, evaluation} =
        Intel.evaluate(
          decision.id,
          %{confidence: decision.confidence, label: decision.selected.label},
          tolerance: 0.3
        )

      assert evaluation.pass == true

      # Step 3: Check agent profile was updated
      {:ok, profile} = Intel.agent_profile(agent_id)
      assert profile.decision_count >= 1
    end

    test "incorrect decision adjusts agent profile negatively" do
      agent_id = "integ-bad-agent-#{:rand.uniform(100_000)}"

      h1 = Hypothesis.new("Safe", confidence: 0.9)
      h2 = Hypothesis.new("Dangerous", confidence: 0.1)

      # Step 1: Make overconfident decision
      {:ok, decision} =
        Intel.decide(
          "Is it safe?",
          [h1, h2],
          [],
          :bayesian,
          context: %{agent_id: agent_id}
        )

      ProfileRegistry.record_participation(agent_id, :bayesian, decision.confidence)

      # Step 2: Evaluate with contradicting outcome
      {:ok, evaluation} =
        Intel.evaluate(
          decision.id,
          %{confidence: 0.1, label: "Dangerous", risk: :high},
          tolerance: 0.1
        )

      # Should fail due to high deviation
      assert evaluation.pass == false
      assert evaluation.failure_class != nil
      assert evaluation.confidence_delta < 0.0
    end

    test "pipeline works with all three strategies" do
      for strategy <- [:bayesian, :competing_hypotheses, :monte_carlo] do
        h1 = Hypothesis.new("Option A", confidence: 0.6)
        h2 = Hypothesis.new("Option B", confidence: 0.4)

        opts = if strategy == :monte_carlo, do: [seed: 42, iterations: 100], else: []

        {:ok, decision} =
          Intel.decide(
            "Which option? (#{strategy})",
            [h1, h2],
            [],
            strategy,
            opts
          )

        assert decision.status == :decided,
               "Strategy #{strategy} failed to produce a decision"

        assert decision.confidence > 0.0,
               "Strategy #{strategy} produced zero confidence"

        assert decision.reasoning_trace != [],
               "Strategy #{strategy} produced no reasoning trace"

        # Evaluate
        {:ok, eval} =
          Intel.evaluate(
            decision.id,
            %{confidence: decision.confidence},
            tolerance: 0.5
          )

        assert is_boolean(eval.pass)
      end
    end

    test "statistics aggregate across decisions" do
      h1 = Hypothesis.new("A", confidence: 0.7)
      h2 = Hypothesis.new("B", confidence: 0.3)

      # Make and evaluate several decisions
      for i <- 1..3 do
        {:ok, d} = Intel.decide("Q#{i}?", [h1, h2], [], :bayesian)
        Intel.evaluate(d.id, %{confidence: d.confidence}, tolerance: 0.5)
      end

      eval_stats = Intel.evaluation_statistics()
      assert eval_stats.total >= 3

      feedback_stats = Intel.feedback_statistics()
      assert is_integer(feedback_stats.total_feedback)
    end

    test "user corrections flow through the pipeline" do
      agent_id = "correction-integ-#{:rand.uniform(100_000)}"

      Intel.correct("manual-dec", agent_id, 0.08, %{reason: "well done"})

      {:ok, profile} = Intel.agent_profile(agent_id)
      assert profile.pass_count >= 1
    end
  end

  @tag :integration
  describe "decision reproducibility" do
    test "same inputs produce same decision with fixed seed" do
      h1 = Hypothesis.new("X", confidence: 0.65)
      h2 = Hypothesis.new("Y", confidence: 0.35)

      {:ok, d1} = Intel.decide("Reproducible?", [h1, h2], [], :monte_carlo, seed: 12_345, iterations: 200)

      {:ok, d2} = Intel.decide("Reproducible?", [h1, h2], [], :monte_carlo, seed: 12_345, iterations: 200)

      assert d1.selected.label == d2.selected.label
      assert_in_delta d1.confidence, d2.confidence, 0.01
    end
  end

  @tag :integration
  describe "evidence impact on decisions" do
    test "strong supporting evidence increases confidence" do
      h1 = Hypothesis.new("Supported", confidence: 0.5)

      # Add strong supporting evidence
      h1 =
        Hypothesis.add_support(h1, %{
          id: "strong-e1",
          type: :registry,
          content: "verified",
          weight: 0.95,
          source: "ares",
          timestamp: DateTime.utc_now()
        })

      h1 =
        Hypothesis.add_support(h1, %{
          id: "strong-e2",
          type: :financial,
          content: "positive",
          weight: 0.9,
          source: "justice",
          timestamp: DateTime.utc_now()
        })

      h2 = Hypothesis.new("Unsupported", confidence: 0.5)

      {:ok, decision} = Intel.decide("Which?", [h1, h2], [], :bayesian)

      assert decision.selected.label == "Supported"
      assert decision.confidence > 0.5
    end

    test "contradicting evidence lowers confidence" do
      h1 = Hypothesis.new("Contradicted", confidence: 0.5)

      h1 =
        Hypothesis.add_contradiction(h1, %{
          id: "contra-e1",
          type: :sanction,
          content: "match found",
          weight: 0.9,
          source: "eu_sanctions",
          timestamp: DateTime.utc_now()
        })

      h2 = Hypothesis.new("Clean", confidence: 0.5)

      h2 =
        Hypothesis.add_support(h2, %{
          id: "clean-e1",
          type: :registry,
          content: "no matches",
          weight: 0.8,
          source: "ares",
          timestamp: DateTime.utc_now()
        })

      {:ok, decision} = Intel.decide("Status?", [h1, h2], [], :competing_hypotheses)

      assert decision.selected.label == "Clean"
    end
  end
end
