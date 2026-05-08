# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticPerimeterWeb.Reporting.AuditSignerTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Reporting.AuditSigner)
    end
  end
end
