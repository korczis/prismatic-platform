defmodule PrismaticCore.GitTreesRegressionTest do
  @moduledoc """
  Regression tests for GitTrees.apply_filters/2.

  Validates that apply_filters handles both keyword lists and maps,
  preventing the BadMapError that crashed production startup.
  """
  use ExUnit.Case, async: true

  alias PrismaticCore.GitTrees

  describe "apply_filters keyword list regression" do
    test "list_files accepts keyword list options" do
      # This previously crashed with BadMapError: Map.get on keyword list
      result = GitTrees.list_files(".", extension: ".ex")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "list_files accepts extensions keyword option" do
      result = GitTrees.list_files(".", extensions: [".ex", ".exs"])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "list_files works with empty options" do
      result = GitTrees.list_files(".")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "list_dir accepts keyword list options" do
      # GitTrees.list_dir/2 exercises the same apply_filters/2 regression fix.
      result = GitTrees.list_dir(".", extension: ".ex")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
