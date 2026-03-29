defmodule Prismatic.MendelTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Mendel)
  end
end
