defmodule Mix.Tasks.Navigation.ValidateTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Navigation.Validate)
  end
end
