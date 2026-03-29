defmodule Prismatic.Societies.InteractionLayerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Societies.InteractionLayer)
  end
end
