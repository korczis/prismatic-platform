defmodule Mix.Tasks.Prismatic.Docs.BuildTest do
  @moduledoc """
  `Mix.Tasks.Prismatic.Docs.Build.run/1` calls `System.halt/1` on every
  path (0/1/2), so the task cannot be exercised directly inside ExUnit
  without killing the test VM — the underlying build/validation logic it
  delegates to (`Prismatic.Docs.PortalBuild`, `Prismatic.Docs.PortalOutput`)
  is covered directly in `prismatic.docs.verify_test.exs` and
  `portal_output_test.exs`. This pins the task's Mix contract instead: that
  it is a real, loadable `Mix.Task` with the expected CLI surface.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Prismatic.Docs.Build

  test "is loaded and implements the Mix.Task behaviour" do
    assert Code.ensure_loaded?(Build)
    assert function_exported?(Build, :run, 1)
  end

  test "declares a non-empty @shortdoc" do
    shortdoc = Mix.Task.shortdoc(Build)

    assert is_binary(shortdoc)
    assert shortdoc != ""
  end

  test "is discoverable via its canonical CLI name" do
    assert Mix.Task.task_name(Build) == "prismatic.docs.build"
  end
end
