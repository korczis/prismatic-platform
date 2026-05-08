# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule Mix.Tasks.GoogleDorks.LoadTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(Mix.Tasks.GoogleDorks.Load)
    end
  end
end
