defmodule Mix.Tasks.Prismatic.Osint.European.DeployTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Osint.European.Deploy)
  end
end
