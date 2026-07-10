defmodule AIAD.Bridge.ToolDetectorTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(AIAD.Bridge.ToolDetector)
  end
end
