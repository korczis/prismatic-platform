defmodule Mix.Tasks.Blog.LintTest do
  @moduledoc """
  Structural test for the mix blog.lint task — verifies the module exists and
  exports run/1 (the Mix task entry point). Deeper behavior is validated
  end-to-end when the task is invoked against the live blog content.
  """
  use ExUnit.Case, async: true

  test "module is loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Blog.Lint)
  end

  test "exports run/1 per Mix.Task contract" do
    assert function_exported?(Mix.Tasks.Blog.Lint, :run, 1)
  end
end
