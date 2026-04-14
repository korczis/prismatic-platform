defmodule PrismaticWeb.Components.DD.NbsReport.CoreTest do
  @moduledoc """
  TACH-required per-module test file for `NbsReport.Core`.

  Full component coverage lives in `nbs_report_test.exs` +
  `nbs_report_integration_test.exs` (flat layout kept for related-component
  locality). This file covers the TACH mirrored-path requirement with a
  module-load smoke check.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.NbsReport.Core

  test "module is loaded" do
    assert Code.ensure_loaded?(Core)
  end

  test "exports the public component functions" do
    assert function_exported?(Core, :nbs_report_shell, 1)
    assert function_exported?(Core, :nbs_header, 1)
    assert function_exported?(Core, :nbs_subject, 1)
  end
end
