defmodule Mix.Tasks.Hawkeye.Isolation.VerifyTest do
  use ExUnit.Case, async: true

  test "module exists and is loadable" do
    assert Code.ensure_loaded?(Mix.Tasks.Hawkeye.Isolation.Verify)
  end
end
