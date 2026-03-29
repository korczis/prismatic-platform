defmodule Prismatic.Catch.Society.InstanceTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Catch.Society.Instance)
  end
end
