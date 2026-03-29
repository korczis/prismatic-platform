defmodule Prismatic.LabsTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Labs)
  end
end
