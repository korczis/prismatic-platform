defmodule Prismatic.Quantum.WisdomCrystallizerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Quantum.WisdomCrystallizer)
  end
end
