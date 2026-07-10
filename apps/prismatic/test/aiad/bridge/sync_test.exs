defmodule AIAD.Bridge.SyncTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(AIAD.Bridge.Sync)
  end
end
