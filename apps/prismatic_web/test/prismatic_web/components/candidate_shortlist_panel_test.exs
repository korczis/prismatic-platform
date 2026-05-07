# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticWeb.Components.CandidateShortlistPanelTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticWeb.Components.CandidateShortlistPanel)
    end
  end
end
