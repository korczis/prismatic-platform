# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule Prismatic.LLM.Clients.ClaudeTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(Prismatic.LLM.Clients.Claude)
    end
  end
end
