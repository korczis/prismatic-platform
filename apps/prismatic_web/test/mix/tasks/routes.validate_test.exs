defmodule Mix.Tasks.Routes.ValidateTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Routes.Validate)
  end
end
