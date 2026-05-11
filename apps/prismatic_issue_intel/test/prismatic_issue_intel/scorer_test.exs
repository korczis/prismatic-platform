defmodule PrismaticIssueIntel.ScorerTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Fixtures.GoldIssue
  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Scorer

  describe "weights/0" do
    test "returns 10 dimensions summing to 100" do
      weights = Scorer.weights()
      assert map_size(weights) == 10
      assert weights |> Map.values() |> Enum.sum() == 100
    end

    test "architecture_awareness is the heaviest dimension (15)" do
      assert Map.fetch!(Scorer.weights(), :architecture_awareness) == 15
    end

    test "rollback_clarity is the lightest dimension (5)" do
      assert Map.fetch!(Scorer.weights(), :rollback_clarity) == 5
    end
  end

  describe "score/2" do
    test "gold-standard issue scores ≥ 75 (acceptable or gold)" do
      issue = GoldIssue.build()
      result = Scorer.score(issue)

      assert result.total >= 75
      assert result.verdict in [:gold, :acceptable]
      assert map_size(result.dimensions) == 10
    end

    test "minimal-input issue (no enrichment) scores low" do
      issue = %Issue{
        title: "Test minimal issue",
        severity: :p2,
        issue_type: :bug,
        description: %{what: "x", why: "y", current_behavior: "z"}
      }

      result = Scorer.score(issue)

      assert result.total < 60
      assert result.verdict == :rejected
    end

    test "all dimensions return scores in 0..10" do
      issue = GoldIssue.build()
      result = Scorer.score(issue)

      Enum.each(result.dimensions, fn {dim, score} ->
        assert score in 0..10, "dimension #{dim} score #{score} out of range"
      end)
    end

    test "verdict thresholds: gold ≥ 90, acceptable 75-89, draft 60-74, rejected < 60" do
      assert Scorer.verdict_for(95) == :gold
      assert Scorer.verdict_for(90) == :gold
      assert Scorer.verdict_for(89) == :acceptable
      assert Scorer.verdict_for(75) == :acceptable
      assert Scorer.verdict_for(74) == :draft
      assert Scorer.verdict_for(60) == :draft
      assert Scorer.verdict_for(59) == :rejected
      assert Scorer.verdict_for(0) == :rejected
    end
  end

  describe "explain/1" do
    test "produces multi-line breakdown with score bar" do
      issue = GoldIssue.build()
      result = Scorer.score(issue)
      output = Scorer.explain(result)

      assert is_binary(output)
      assert String.contains?(output, "Total:")
      assert String.contains?(output, "Per-dimension:")
      assert String.contains?(output, "architecture awareness")
      # ASCII bar chars
      assert String.contains?(output, "█") or String.contains?(output, "░")
    end

    test "shows verdict label" do
      issue = GoldIssue.build()
      result = Scorer.score(issue)
      output = Scorer.explain(result)

      assert String.contains?(output, "GOLD") or String.contains?(output, "ACCEPTABLE")
    end
  end

  describe "create/2 + Scorer integration" do
    setup do
      path =
        Path.join(
          System.tmp_dir!(),
          "scorer_integration_#{:erlang.unique_integer([:positive])}.json"
        )

      on_exit(fn -> File.rm_rf!(path) end)
      {:ok, graph_path: path}
    end

    test "create/2 populates issue.quality_score field", %{graph_path: path} do
      issue = GoldIssue.build()

      {:ok, persisted, _md} =
        PrismaticIssueIntel.create(issue,
          graph_path: path,
          enrich?: false
        )

      assert is_map(persisted.quality_score)
      assert is_integer(persisted.quality_score.total)
      assert persisted.quality_score.total in 0..100
      assert is_map(persisted.quality_score.dimensions)
    end

    test "create/2 with score?: false skips scoring", %{graph_path: path} do
      issue = GoldIssue.build()

      {:ok, persisted, _md} =
        PrismaticIssueIntel.create(issue,
          graph_path: path,
          enrich?: false,
          score?: false
        )

      # Original quality_score from fixture should still be there
      assert persisted.quality_score == issue.quality_score
    end
  end
end
