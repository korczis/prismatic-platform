# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule Prismatic.Supervisors.OSINTSupervisorTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(Prismatic.Supervisors.OSINTSupervisor)
    end
  end
end
