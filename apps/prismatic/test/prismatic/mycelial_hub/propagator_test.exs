defmodule Prismatic.MycelialHub.PropagatorTest do
  @moduledoc """
  Smoke test for Prismatic.MycelialHub.Propagator.

  Phase 3 refactoring stub: verifies module compiles and is loadable.
  Created as part of .cmd suffix eradication to satisfy TACH doctrine.
  Future work: replace with comprehensive coverage.
  """
  use ExUnit.Case, async: true

  test "module compiles and is loaded" do
    assert Code.ensure_loaded?(Prismatic.MycelialHub.Propagator)
  end
end
