defmodule AIAD.AdaptersTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(AIAD.Adapters)
  end
end
