defmodule Mix.Tasks.Llm.HealthTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Llm.Health)
  end
end
