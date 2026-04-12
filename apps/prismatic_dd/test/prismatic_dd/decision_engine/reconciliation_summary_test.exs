defmodule PrismaticDd.DecisionEngine.ReconciliationSummaryTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.DecisionEngine

  describe "summarize_reconciliation_rows/1 (convergence 2026-04-09)" do
    test "returns zero summary on empty input" do
      result = DecisionEngine.summarize_reconciliation_rows([])

      assert result.total == 0
      assert result.alignment_rate == nil
      assert result.disagreement_rate == nil
      assert result.disagreement_count == 0
      assert result.structural_alignment_distribution == %{}
    end

    test "computes alignment rate from persisted verdict_alignment values" do
      rows = [
        row("aligned", "aligned", false, "well_calibrated", 0.05, 2.0),
        row("aligned", "aligned", false, "well_calibrated", 0.10, 5.0),
        row("partial", "partial", false, "overconfident", 0.20, 8.0),
        row("misaligned", "misaligned", false, "overconfident", 0.30, -10.0),
        row("unknown", nil, false, "insufficient_data", nil, nil)
      ]

      result = DecisionEngine.summarize_reconciliation_rows(rows)

      assert result.total == 5
      # aligned + partial both count as aligned in the rate
      assert result.aligned == 3
      assert result.misaligned == 1
      assert result.indeterminate == 1
      assert result.alignment_rate == 0.6
    end

    test "computes disagreement rate from alignment_disagreement column" do
      rows = [
        row("aligned", "aligned", false, "well_calibrated", 0.0, 0.0),
        row("aligned", "misaligned", true, "well_calibrated", 0.0, 0.0),
        row("misaligned", "misaligned", false, "overconfident", 0.0, 0.0),
        row("aligned", "misaligned", true, "overconfident", 0.0, 0.0)
      ]

      result = DecisionEngine.summarize_reconciliation_rows(rows)

      assert result.disagreement_count == 2
      assert result.disagreement_rate == 0.5
    end

    test "averages confidence_error and score_delta, ignoring nils" do
      rows = [
        row("aligned", "aligned", false, "well_calibrated", 0.10, 5.0),
        row("aligned", "aligned", false, "well_calibrated", 0.20, 15.0),
        row("aligned", "aligned", false, "well_calibrated", nil, nil)
      ]

      result = DecisionEngine.summarize_reconciliation_rows(rows)

      assert result.avg_confidence_error == 0.15
      assert result.avg_score_delta == 10.0
    end

    test "builds structural alignment distribution, ignoring nils" do
      rows = [
        row("aligned", "aligned", false, "well_calibrated", 0.0, 0.0),
        row("aligned", "aligned", false, "well_calibrated", 0.0, 0.0),
        row("misaligned", "misaligned", false, "overconfident", 0.0, 0.0),
        row("unknown", nil, false, "insufficient_data", nil, nil)
      ]

      result = DecisionEngine.summarize_reconciliation_rows(rows)

      assert result.structural_alignment_distribution == %{
               "aligned" => 2,
               "misaligned" => 1
             }
    end
  end

  defp row(verdict, structural, disagreement, calibration, conf_err, score_delta) do
    %{
      verdict_alignment: verdict,
      structural_alignment: structural,
      alignment_disagreement: disagreement,
      confidence_calibration: calibration,
      confidence_error: conf_err,
      score_delta: score_delta
    }
  end
end
