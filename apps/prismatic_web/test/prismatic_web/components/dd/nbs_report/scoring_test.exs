defmodule PrismaticWeb.Components.DD.NbsReport.ScoringTest do
  @moduledoc """
  TACH-required per-module test file for `NbsReport.Scoring`.

  Full component coverage lives in `nbs_report_test.exs` +
  `nbs_report_integration_test.exs`. This file covers the TACH mirrored-path
  requirement with a module-load smoke check.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.NbsReport.Scoring

  test "module is loaded" do
    assert Code.ensure_loaded?(Scoring)
  end

  test "exports the public component functions" do
    assert function_exported?(Scoring, :nbs_dimension_scores, 1)
    assert function_exported?(Scoring, :nbs_stats_bar, 1)
    assert function_exported?(Scoring, :nbs_verdict_footer, 1)
  end
end
