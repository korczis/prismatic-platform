defmodule Mix.Tasks.Dev.ValidateTest do
  use ExUnit.Case, async: false

  # Profile/plan/executor behaviour is covered under test/prismatic_dev/validation/.
  # This file pins the CLI contract of the task itself.
  test "task exists, is documented and lists the four profiles" do
    assert Code.ensure_loaded?(Mix.Tasks.Dev.Validate)
    assert function_exported?(Mix.Tasks.Dev.Validate, :run, 1)
    doc = Mix.Task.moduledoc(Mix.Tasks.Dev.Validate)
    for p <- ~w(fast standard merge full), do: assert(doc =~ p)
    assert doc =~ "--plan"
  end
end
