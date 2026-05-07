defmodule Prismatic.Safety.TrinityGateEnhancedTest do
  @moduledoc """
  Smoke tests for the enhanced Trinity Gate validation engine.

  Created as TACH-compliance scaffolding alongside the dialyzer cleanup
  campaign (commit 8d5bae51cd). Expand with behavioural tests for the
  validation pipeline once the layer protocol stabilizes.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Safety.TrinityGateEnhanced

  test "module is loaded" do
    assert Code.ensure_loaded?(TrinityGateEnhanced)
  end

  test "exports public functions" do
    functions = TrinityGateEnhanced.__info__(:functions)
    assert is_list(functions)
    assert not Enum.empty?(functions)
  end
end
