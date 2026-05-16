defmodule Mix.Tasks.Knowledge.ImportTest do
  @moduledoc """
  Smoke test for Mix.Tasks.Knowledge.Import.

  Phase 3 refactoring stub: verifies module compiles and is loadable.
  Created as part of .cmd suffix eradication to satisfy TACH doctrine.
  Future work: replace with comprehensive coverage.
  """
  use ExUnit.Case, async: true

  test "module compiles and is loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Knowledge.Import)
  end
end
