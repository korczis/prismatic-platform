defmodule PrismaticWeb.Components.DD.NbsReport.EvidenceTest do
  @moduledoc """
  TACH-required per-module test file for `NbsReport.Evidence`.

  Full component coverage lives in `nbs_report_test.exs` +
  `nbs_report_integration_test.exs`. This file covers the TACH mirrored-path
  requirement with a module-load smoke check.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.NbsReport.Evidence

  test "module is loaded" do
    assert Code.ensure_loaded?(Evidence)
  end

  test "exports the public component functions" do
    assert function_exported?(Evidence, :nbs_evidence_grid, 1)
    assert function_exported?(Evidence, :nbs_hypothesis_competition, 1)
  end
end
