# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticMonteCarlo.Core.Lambda.PipelinesTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticMonteCarlo.Core.Lambda.Pipelines)
    end
  end
end
