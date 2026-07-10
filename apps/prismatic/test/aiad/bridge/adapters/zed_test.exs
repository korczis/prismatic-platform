defmodule AIAD.Bridge.Adapters.ZedTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(AIAD.Bridge.Adapters.Zed)
  end
end
