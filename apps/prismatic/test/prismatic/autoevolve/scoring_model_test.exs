defmodule Prismatic.Autoevolve.ScoringModelTest do
  use ExUnit.Case, async: true

  alias Prismatic.Autoevolve.ScoringModel

  describe "score_issues/2" do
    test "scores multiple issues" do
      issues = [
        %{
          id: 1,
          title: "Fix typo",
          labels: ["documentation"],
          complexity: :simple,
          priority: :low,
          estimated_effort: :small
        },
        %{
          id: 2,
          title: "Add feature",
          labels: ["enhancement"],
          complexity: :moderate,
          priority: :high,
          estimated_effort: :medium
        }
      ]

      context = %{current_quality_score: 95.0, previous_cycles: %{}}

      scored = ScoringModel.score_issues(issues, context)

      assert length(scored) == 2
      assert Enum.all?(scored, &Map.has_key?(&1, :score))
      assert Enum.all?(scored, &(&1.score >= 0.0 and &1.score <= 1.0))
    end

    test "sorts issues by score descending" do
      issues = [
        %{
          id: 1,
          title: "Complex task",
          labels: ["feature"],
          complexity: :complex,
          priority: :low,
          estimated_effort: :large
        },
        %{
          id: 2,
          title: "Simple fix",
          labels: ["documentation"],
          complexity: :simple,
          priority: :high,
          estimated_effort: :small
        }
      ]

      scored = ScoringModel.score_issues(issues, %{})

      # Simple issues should score higher
      assert hd(scored).complexity == :simple
    end

    test "handles empty issue list" do
      scored = ScoringModel.score_issues([], %{})

      assert scored == []
    end
  end

  describe "score_single_issue/2" do
    test "calculates all factor scores" do
      issue = %{
        id: 1,
        title: "Test issue",
        description: "Test description",
        labels: ["enhancement"],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(issue, %{})

      assert Map.has_key?(scored, :score)
      assert Map.has_key?(scored, :impact_score)
      assert Map.has_key?(scored, :leverage_score)
      assert Map.has_key?(scored, :risk_score)
      assert Map.has_key?(scored, :effort_score)
      assert Map.has_key?(scored, :context_score)
      assert Map.has_key?(scored, :scoring_rationale)
      assert Map.has_key?(scored, :autonomous_recommended)
      assert Map.has_key?(scored, :confidence)
    end

    test "scores are within valid range" do
      issue = %{
        id: 1,
        title: "Test",
        labels: [],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(issue, %{})

      assert scored.score >= 0.0 and scored.score <= 1.0
      assert scored.impact_score >= 0.0 and scored.impact_score <= 1.0
      assert scored.leverage_score >= 0.0 and scored.leverage_score <= 1.0
      assert scored.risk_score >= 0.0 and scored.risk_score <= 1.0
      assert scored.effort_score >= 0.0 and scored.effort_score <= 1.0
      assert scored.context_score >= 0.0 and scored.context_score <= 1.0
    end

    test "recommends autonomous processing for high scores" do
      high_score_issue = %{
        id: 1,
        title: "Fix typo in README",
        description: "Simple documentation fix",
        labels: ["documentation", "good-first-issue"],
        complexity: :simple,
        priority: :high,
        estimated_effort: :xsmall
      }

      scored = ScoringModel.score_single_issue(high_score_issue, %{})

      # Simple, high-priority documentation fixes should score high
      assert scored.autonomous_recommended == scored.score >= 0.7
    end

    test "does not recommend autonomous processing for low scores" do
      low_score_issue = %{
        id: 2,
        title: "Complete architecture rewrite",
        description: "Major breaking change",
        labels: ["breaking-change", "architecture"],
        complexity: :critical,
        priority: :low,
        estimated_effort: :xlarge
      }

      scored = ScoringModel.score_single_issue(low_score_issue, %{})

      # Complex breaking changes should score low
      assert scored.score < 0.7
      assert scored.autonomous_recommended == false
    end
  end

  describe "scoring factors" do
    test "simple issues have higher effort scores" do
      simple = %{complexity: :simple, estimated_effort: :small, priority: :normal, labels: []}
      complex = %{complexity: :complex, estimated_effort: :large, priority: :normal, labels: []}

      simple_scored = ScoringModel.score_single_issue(simple, %{})
      complex_scored = ScoringModel.score_single_issue(complex, %{})

      assert simple_scored.effort_score > complex_scored.effort_score
    end

    test "documentation issues have good leverage scores" do
      doc_issue = %{
        title: "Update documentation",
        labels: ["documentation"],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(doc_issue, %{})

      assert scored.leverage_score > 0.5
    end

    # Priority is the model's "strategic priority" input to the CONTEXT factor; IMPACT reads
    # only the issue's text and labels (see the moduledoc). This test used to expect a higher
    # impact score, which no version of the model computes (#2125).
    test "high priority issues have higher context and overall scores" do
      high_priority = %{
        priority: :urgent,
        labels: [],
        complexity: :simple,
        estimated_effort: :small
      }

      low_priority = %{priority: :low, labels: [], complexity: :simple, estimated_effort: :small}

      high_scored = ScoringModel.score_single_issue(high_priority, %{})
      low_scored = ScoringModel.score_single_issue(low_priority, %{})

      assert high_scored.context_score > low_scored.context_score
      assert high_scored.score > low_scored.score
      assert high_scored.impact_score == low_scored.impact_score
    end
  end

  # Regression (#2125): every factor read `issue.field`, so an issue without :title,
  # :description or :context raised KeyError, and an unknown :complexity, :estimated_effort
  # or :priority raised CaseClauseError.
  describe "issues without the scanner's full shape" do
    @least_favourable %{
      id: 1,
      title: "Change the module",
      description: "",
      labels: [],
      complexity: :critical,
      priority: :low,
      estimated_effort: :xlarge,
      context: %{}
    }

    test "a missing complexity, effort and priority score as the least favourable values" do
      missing = Map.drop(@least_favourable, [:complexity, :priority, :estimated_effort])

      worst = ScoringModel.score_single_issue(@least_favourable, %{})
      unknown = ScoringModel.score_single_issue(missing, %{})

      assert unknown.score == worst.score
      assert unknown.risk_score == worst.risk_score
      assert unknown.effort_score == worst.effort_score
      assert unknown.context_score == worst.context_score
    end

    test "an unrecognised complexity, effort or priority never scores better than a known one" do
      unrecognised = %{
        @least_favourable
        | complexity: :trivial,
          priority: :someday,
          estimated_effort: :tiny
      }

      worst = ScoringModel.score_single_issue(@least_favourable, %{})
      scored = ScoringModel.score_single_issue(unrecognised, %{})

      assert scored.score == worst.score
    end

    test "missing text, labels and context score like empty ones" do
      bare = Map.drop(@least_favourable, [:title, :description, :labels, :context])
      empty = %{@least_favourable | title: "", description: "", labels: [], context: %{}}

      assert ScoringModel.score_single_issue(bare, %{}).score ==
               ScoringModel.score_single_issue(empty, %{}).score
    end

    test "reports absent fields as absent, not as the substituted values" do
      scored = ScoringModel.score_single_issue(%{id: 7}, %{})

      assert %{
               id: 7,
               title: nil,
               description: nil,
               labels: nil,
               complexity: nil,
               priority: nil,
               estimated_effort: nil
             } = scored
    end

    test "score_issues/2 ranks a partial issue instead of raising" do
      partial = %{id: 2, title: "Fix typo", labels: ["documentation"]}

      assert [%{id: _}, %{id: _}] = ScoringModel.score_issues([@least_favourable, partial], %{})
    end
  end

  describe "context integration" do
    test "uses current quality score in context scoring" do
      issue = %{
        title: "Test",
        labels: [],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      high_quality_context = %{current_quality_score: 98.0}
      low_quality_context = %{current_quality_score: 80.0}

      high_scored = ScoringModel.score_single_issue(issue, high_quality_context)
      low_scored = ScoringModel.score_single_issue(issue, low_quality_context)

      # Both should be valid scores
      assert high_scored.context_score >= 0.0
      assert low_scored.context_score >= 0.0
    end

    # Regression (#2088): AutonomousEngine now reports last_quality_score: nil until a gate run
    # produces a verdict. `nil > 95.0` is true in term order, so an unmeasured score used to
    # score like a high-quality tree.
    test "treats an unmeasured (nil) quality score as not high quality" do
      issue = %{
        id: 2088,
        title: "Add feature",
        description: "",
        labels: ["enhancement"],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small,
        context: %{}
      }

      unmeasured = ScoringModel.score_single_issue(issue, %{current_quality_score: nil})
      low = ScoringModel.score_single_issue(issue, %{current_quality_score: 80.0})
      high = ScoringModel.score_single_issue(issue, %{current_quality_score: 98.0})

      # Positive control: the alignment branch does move the context score.
      assert high.context_score > low.context_score
      assert unmeasured.context_score == low.context_score
    end

    test "uses previous cycles in scoring" do
      issue = %{
        title: "Test",
        labels: [],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      context = %{
        previous_cycles: %{
          successful_cycles: 10,
          failed_cycles: 1
        }
      }

      scored = ScoringModel.score_single_issue(issue, context)

      assert scored.context_score > 0.0
    end
  end

  describe "scoring rationale" do
    test "provides human-readable scoring rationale" do
      issue = %{
        title: "Test issue",
        labels: ["enhancement"],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(issue, %{})

      assert is_binary(scored.scoring_rationale)
      assert String.length(scored.scoring_rationale) > 0
    end
  end

  describe "confidence calculation" do
    test "calculates confidence score" do
      issue = %{
        title: "Test",
        labels: ["enhancement"],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(issue, %{})

      assert is_float(scored.confidence)
      assert scored.confidence >= 0.0 and scored.confidence <= 1.0
    end
  end

  describe "edge cases" do
    test "handles missing fields gracefully" do
      minimal_issue = %{id: 1}

      scored = ScoringModel.score_single_issue(minimal_issue, %{})

      assert Map.has_key?(scored, :score)
      assert scored.score >= 0.0 and scored.score <= 1.0
    end

    test "handles empty context" do
      issue = %{
        title: "Test",
        labels: [],
        complexity: :simple,
        priority: :normal,
        estimated_effort: :small
      }

      scored = ScoringModel.score_single_issue(issue, %{})

      assert scored.score >= 0.0
    end
  end
end
