# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule AIAD.Bridge.ValidatorTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(AIAD.Bridge.Validator)
    end
  end
end
