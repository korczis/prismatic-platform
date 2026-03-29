defmodule AIAD.Bridge.ChangeDetectorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(AIAD.Bridge.ChangeDetector)
  end
end
