defmodule Prismatic.Memory.EpisodicTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Memory.Episodic)
  end
end
