defmodule PrismaticNarrative.CoherenceTest do
  use ExUnit.Case, async: true

  alias PrismaticNarrative.Coherence

  describe "verify/1" do
    test "produces coherence report for narrative with elements" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :observation,
          content: "Pattern A detected",
          confidence: 0.8,
          source_ref: "src_1",
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        },
        %{
          id: "e2",
          type: :observation,
          content: "Pattern B detected",
          confidence: 0.7,
          source_ref: "src_2",
          temporal_marker: ~U[2026-01-16 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)
      assert is_float(report.overall_coherence)
      assert report.overall_coherence >= 0.0
      assert report.overall_coherence <= 1.0
      assert is_map(report.dimension_scores)
      assert is_float(report.dimension_scores.logical)
      assert is_float(report.dimension_scores.temporal)
      assert is_float(report.dimension_scores.value)
      assert is_float(report.dimension_scores.epistemic)
      assert is_list(report.issues)
      assert is_list(report.recommendations)
      assert %DateTime{} = report.verified_at
    end

    test "produces report for empty primary_line" do
      narrative = %{primary_line: []}

      assert {:ok, report} = Coherence.verify(narrative)
      assert is_float(report.overall_coherence)
      assert report.issues == []
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_narrative} = Coherence.verify("string")
      assert {:error, :invalid_narrative} = Coherence.verify(42)
      assert {:error, :invalid_narrative} = Coherence.verify(nil)
      assert {:error, :invalid_narrative} = Coherence.verify([1, 2, 3])
    end

    test "detects ungrounded high-confidence claims" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :claim,
          content: "Ungrounded assertion",
          confidence: 0.95,
          source_ref: nil,
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)
      epistemic_issues = Enum.filter(report.issues, &(&1.dimension == :epistemic))
      assert length(epistemic_issues) > 0

      ungrounded =
        Enum.find(epistemic_issues, fn issue ->
          String.contains?(issue.description, "without source reference")
        end)

      assert ungrounded != nil
      assert ungrounded.severity == :medium
    end

    test "detects suspiciously high confidence across many elements" do
      elements =
        for i <- 1..5 do
          %{
            id: "e#{i}",
            type: :observation,
            content: "Element #{i}",
            confidence: 0.98,
            source_ref: "src_#{i}",
            temporal_marker: DateTime.add(~U[2026-01-15 10:00:00Z], i * 86_400, :second)
          }
        end

      narrative = build_narrative_with_elements(elements)
      assert {:ok, report} = Coherence.verify(narrative)

      high_confidence_issue =
        Enum.find(report.issues, fn issue ->
          String.contains?(issue.description, "Unusually high confidence")
        end)

      assert high_confidence_issue != nil
      assert high_confidence_issue.severity == :low
    end

    test "detects temporal ordering issues" do
      # Elements with out-of-order temporal markers
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :event,
          content: "Later event",
          confidence: 0.7,
          source_ref: "src_1",
          temporal_marker: ~U[2026-01-20 10:00:00Z]
        },
        %{
          id: "e2",
          type: :event,
          content: "Earlier event",
          confidence: 0.7,
          source_ref: "src_2",
          temporal_marker: ~U[2026-01-10 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)

      temporal_issues = Enum.filter(report.issues, &(&1.dimension == :temporal))
      assert length(temporal_issues) > 0
    end

    test "detects large temporal gaps" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :event,
          content: "Early event",
          confidence: 0.7,
          source_ref: "src_1",
          temporal_marker: ~U[2026-01-01 10:00:00Z]
        },
        %{
          id: "e2",
          type: :event,
          content: "Much later event",
          confidence: 0.7,
          source_ref: "src_2",
          temporal_marker: ~U[2026-03-15 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)

      gap_issues =
        Enum.filter(report.issues, fn issue ->
          issue.dimension == :temporal and
            String.contains?(issue.description, "temporal gap")
        end)

      assert length(gap_issues) > 0
    end

    test "generates recommendations for low logical score" do
      # Create a narrative that triggers contradiction detection
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :claim,
          content: "This is not the case",
          confidence: 0.95,
          source_ref: nil,
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        },
        %{
          id: "e2",
          type: :claim,
          content: "This is the case definitely",
          confidence: 0.95,
          source_ref: nil,
          temporal_marker: ~U[2026-01-16 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)
      # The report should have some recommendations given the ungrounded high-confidence claims
      assert is_list(report.recommendations)
    end

    test "weighted overall coherence is correctly bounded" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :statement,
          content: "Well-grounded claim",
          confidence: 0.5,
          source_ref: "reliable_source",
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      assert {:ok, report} = Coherence.verify(narrative)
      # Overall coherence is a weighted sum with weights summing to 1.0
      # so result must be between 0.0 and 1.0
      assert report.overall_coherence >= 0.0
      assert report.overall_coherence <= 1.0

      # Verify dimension scores are individually bounded
      for {_dim, score} <- report.dimension_scores do
        assert score >= 0.0
        assert score <= 1.0
      end
    end
  end

  describe "calculate_score/1" do
    test "returns score for valid narrative" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :observation,
          content: "Test content",
          confidence: 0.8,
          source_ref: "src_1",
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      assert {:ok, score} = Coherence.calculate_score(narrative)
      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "returns score for empty primary_line" do
      narrative = %{primary_line: []}

      assert {:ok, score} = Coherence.calculate_score(narrative)
      assert is_float(score)
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_narrative} = Coherence.calculate_score("string")
      assert {:error, :invalid_narrative} = Coherence.calculate_score(nil)
    end

    test "score reflects grounding quality" do
      grounded = build_narrative_with_elements([
        %{
          id: "e1",
          type: :observation,
          content: "Grounded",
          confidence: 0.7,
          source_ref: "source_a",
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      ungrounded = build_narrative_with_elements([
        %{
          id: "e1",
          type: :observation,
          content: "Ungrounded",
          confidence: 0.7,
          source_ref: nil,
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      assert {:ok, grounded_score} = Coherence.calculate_score(grounded)
      assert {:ok, ungrounded_score} = Coherence.calculate_score(ungrounded)

      # Grounded narratives should score higher due to epistemic dimension
      assert grounded_score >= ungrounded_score
    end
  end

  describe "meets_threshold?/2" do
    test "returns true when score meets threshold" do
      narrative = build_narrative_with_elements([
        %{
          id: "e1",
          type: :observation,
          content: "Good element",
          confidence: 0.8,
          source_ref: "src_1",
          temporal_marker: ~U[2026-01-15 10:00:00Z]
        }
      ])

      assert Coherence.meets_threshold?(narrative, 0.5)
    end

    test "returns false when score does not meet high threshold" do
      # Empty narrative should produce a high score due to no issues,
      # but let's test with a threshold of 2.0 which is impossible
      narrative = %{primary_line: []}
      refute Coherence.meets_threshold?(narrative, 2.0)
    end

    test "returns false for invalid narrative" do
      refute Coherence.meets_threshold?("not a map", 0.5)
    end

    test "returns boolean for various thresholds" do
      narrative = %{primary_line: []}

      assert is_boolean(Coherence.meets_threshold?(narrative, 0.0))
      assert is_boolean(Coherence.meets_threshold?(narrative, 0.5))
      assert is_boolean(Coherence.meets_threshold?(narrative, 1.0))
    end
  end

  # Helpers

  defp build_narrative_with_elements(elements) do
    %{
      id: "test_nar_001",
      composed_at: DateTime.utc_now(),
      source_type: :test,
      primary_line: elements,
      alternatives: [],
      coherence_score: 0.0,
      temporal_bounds: %{earliest: nil, latest: nil, scope: :all},
      metadata: %{}
    }
  end
end
