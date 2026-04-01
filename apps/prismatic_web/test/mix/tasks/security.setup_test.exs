defmodule Mix.Tasks.Security.SetupTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Security.Setup)
  end
end
