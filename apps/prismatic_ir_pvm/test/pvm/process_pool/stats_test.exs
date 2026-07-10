defmodule PVM.ProcessPool.StatsTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(PVM.ProcessPool.Stats)
  end
end
