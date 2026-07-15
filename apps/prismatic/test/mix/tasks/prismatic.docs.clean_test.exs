defmodule Mix.Tasks.Prismatic.Docs.CleanTest do
  @moduledoc """
  `Mix.Tasks.Prismatic.Docs.Clean.run/1` calls `System.halt/1` on every
  path, so the task cannot be exercised directly inside ExUnit without
  killing the test VM. This pins the task's Mix contract instead: that it
  is a real, loadable `Mix.Task` with the expected CLI surface.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Prismatic.Docs.Clean

  test "is loaded and implements the Mix.Task behaviour" do
    assert Code.ensure_loaded?(Clean)
    assert function_exported?(Clean, :run, 1)
  end

  test "declares a non-empty @shortdoc" do
    shortdoc = Mix.Task.shortdoc(Clean)

    assert is_binary(shortdoc)
    assert shortdoc != ""
  end

  test "is discoverable via its canonical CLI name" do
    assert Mix.Task.task_name(Clean) == "prismatic.docs.clean"
  end
end
