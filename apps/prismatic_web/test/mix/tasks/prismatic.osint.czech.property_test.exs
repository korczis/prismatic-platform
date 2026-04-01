defmodule Mix.Tasks.Prismatic.Osint.Czech.PropertyTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Osint.Czech.Property)
  end
end
