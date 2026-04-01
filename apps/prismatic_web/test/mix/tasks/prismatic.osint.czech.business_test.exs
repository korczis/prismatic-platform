defmodule Mix.Tasks.Prismatic.Osint.Czech.BusinessTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Osint.Czech.Business)
  end
end
