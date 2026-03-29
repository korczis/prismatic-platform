defmodule Prismatic.CatchTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Catch)
  end
end
