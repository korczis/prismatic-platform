defmodule PrismaticWeb.Components.DecisionCoreComponentsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.DecisionCoreComponents

  describe "score_display/1" do
    test "renders high score in green" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 0.85, label: "Confidence"})

      assert html =~ "Confidence"
      assert html =~ "85.0%"
      assert html =~ "text-green-"
    end

    test "renders medium score in yellow" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 0.55, label: "Risk"})

      assert html =~ "55.0%"
      assert html =~ "text-yellow-"
    end

    test "renders low score in red" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 0.2, label: "Confidence"})

      assert html =~ "20.0%"
      assert html =~ "text-red-"
    end

    test "handles zero score" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 0.0, label: "Zero"})

      assert html =~ "0.0%"
    end

    test "handles perfect score" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 1.0, label: "Perfect"})

      assert html =~ "100.0%"
    end

    test "renders with size sm" do
      html = render_component(&DecisionCoreComponents.score_display/1, %{value: 0.5, label: "Test", size: "sm"})

      assert html =~ "Test"
    end
  end

  describe "score_grid/1" do
    test "renders multiple scores" do
      scores = [
        %{label: "Confidence", value: 0.8},
        %{label: "Risk", value: 0.3},
        %{label: "Uncertainty", value: 0.4}
      ]

      html = render_component(&DecisionCoreComponents.score_grid/1, %{scores: scores})

      assert html =~ "Confidence"
      assert html =~ "Risk"
      assert html =~ "Uncertainty"
      assert html =~ "80.0%"
      assert html =~ "30.0%"
      assert html =~ "40.0%"
    end

    test "renders empty list gracefully" do
      html = render_component(&DecisionCoreComponents.score_grid/1, %{scores: []})

      # Should render without crashing
      assert is_binary(html)
    end
  end

  describe "hypothesis_card/1" do
    test "renders hypothesis claim and ordinal" do
      hypothesis = %{
        ordinal: 1,
        claim: "Proceed with investment",
        reasoning_summary: "Data supports favorable outcome",
        assumptions: ["Market stability", "Revenue growth"],
        supporting_signals: ["Strong financials"],
        contradictory_signals: ["Regulatory risk"]
      }

      html = render_component(&DecisionCoreComponents.hypothesis_card/1, %{hypothesis: hypothesis})

      assert html =~ "#1"
      assert html =~ "Proceed with investment"
      assert html =~ "Data supports favorable outcome"
      assert html =~ "Market stability"
    end

    test "renders selected state with badge" do
      hypothesis = %{
        ordinal: 2,
        claim: "Selected hypothesis",
        reasoning_summary: "Best option",
        assumptions: [],
        supporting_signals: [],
        contradictory_signals: []
      }

      html =
        render_component(&DecisionCoreComponents.hypothesis_card/1, %{
          hypothesis: hypothesis,
          selected: true
        })

      assert html =~ "SELECTED"
      assert html =~ "green"
    end

    test "renders with evaluation scores" do
      hypothesis = %{
        ordinal: 1,
        claim: "Test",
        reasoning_summary: "Test",
        assumptions: [],
        supporting_signals: [],
        contradictory_signals: []
      }

      evaluation = %{
        confidence_score: 0.85,
        uncertainty_score: 0.2,
        risk_score: 0.15,
        missing_data: ["Revenue data"],
        risk_factors: ["Market volatility"]
      }

      html =
        render_component(&DecisionCoreComponents.hypothesis_card/1, %{
          hypothesis: hypothesis,
          evaluation: evaluation
        })

      assert html =~ "85.0%"
      assert html =~ "Revenue data"
    end

    test "renders without evaluation" do
      hypothesis = %{
        ordinal: 1,
        claim: "Test",
        reasoning_summary: nil,
        assumptions: [],
        supporting_signals: [],
        contradictory_signals: []
      }

      html =
        render_component(&DecisionCoreComponents.hypothesis_card/1, %{
          hypothesis: hypothesis,
          evaluation: nil
        })

      assert html =~ "Test"
      refute html =~ "Confidence"
    end
  end

  describe "decision_summary/1" do
    test "renders decision with all scores" do
      decision = %{
        decision_score: 0.65,
        confidence_score: 0.8,
        uncertainty_score: 0.2,
        risk_score: 0.3,
        selection_rationale: "Highest net score among 3 hypotheses",
        engine_version: "1.0.0",
        deterministic_fingerprint: "abc123def456789012345678901234567890123456789012345678901234"
      }

      html = render_component(&DecisionCoreComponents.decision_summary/1, %{decision: decision})

      assert html =~ "65.0%"
      assert html =~ "80.0%"
      assert html =~ "Highest net score"
      assert html =~ "1.0.0"
      assert html =~ "abc123def4567890"
    end
  end

  describe "calibration_delta/1" do
    test "renders positive delta (under-confident)" do
      html =
        render_component(&DecisionCoreComponents.calibration_delta/1, %{
          predicted: 0.6,
          observed: 0.8,
          delta: 0.2,
          bucket: "0.6-0.7"
        })

      assert html =~ "60.0%"
      assert html =~ "80.0%"
      assert html =~ "+20.0%"
      assert html =~ "0.6-0.7"
      assert html =~ "text-green-"
    end

    test "renders negative delta (over-confident)" do
      html =
        render_component(&DecisionCoreComponents.calibration_delta/1, %{
          predicted: 0.9,
          observed: 0.5,
          delta: -0.4,
          bucket: "0.9-1.0"
        })

      assert html =~ "90.0%"
      assert html =~ "50.0%"
      assert html =~ "-40.0%"
      assert html =~ "text-red-"
    end
  end

  describe "status_pill/1" do
    test "renders pending status" do
      html = render_component(&DecisionCoreComponents.status_pill/1, %{status: "pending"})

      assert html =~ "Pending"
      assert html =~ "gray"
    end

    test "renders decided status" do
      html = render_component(&DecisionCoreComponents.status_pill/1, %{status: "decided"})

      assert html =~ "Decided"
      assert html =~ "green"
    end

    test "renders outcome_recorded status" do
      html = render_component(&DecisionCoreComponents.status_pill/1, %{status: "outcome_recorded"})

      assert html =~ "Outcome Recorded"
      assert html =~ "purple"
    end

    test "renders unknown status with default styling" do
      html = render_component(&DecisionCoreComponents.status_pill/1, %{status: "unknown"})

      assert html =~ "Unknown"
    end
  end

  describe "outcome_label/1" do
    test "renders success" do
      html = render_component(&DecisionCoreComponents.outcome_label/1, %{label: "success"})

      assert html =~ "Success"
      assert html =~ "green"
    end

    test "renders failure" do
      html = render_component(&DecisionCoreComponents.outcome_label/1, %{label: "failure"})

      assert html =~ "Failure"
      assert html =~ "red"
    end

    test "renders partial" do
      html = render_component(&DecisionCoreComponents.outcome_label/1, %{label: "partial"})

      assert html =~ "Partial"
      assert html =~ "yellow"
    end

    test "renders inconclusive" do
      html = render_component(&DecisionCoreComponents.outcome_label/1, %{label: "inconclusive"})

      assert html =~ "Inconclusive"
    end
  end
end
