defmodule PrismaticWeb.Components.DD.NbsReport.HelpersTest do
  @moduledoc """
  TACH-required per-module test file for `NbsReport.Helpers`.

  Full helper coverage lives in `nbs_report_helpers_test.exs` (flat layout).
  This file covers the TACH mirrored-path requirement with a module-load
  smoke check.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.NbsReport.Helpers

  test "module is loaded" do
    assert Code.ensure_loaded?(Helpers)
  end
end
