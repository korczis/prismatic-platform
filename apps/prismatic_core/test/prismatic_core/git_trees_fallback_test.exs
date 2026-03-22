# TACH:PROPERTY_OK - Regression test, not a pure function module
defmodule PrismaticCore.GitTreesFallbackTest do
  @moduledoc """
  Regression test for GitTrees.list_files fallback wildcard pattern.

  Bug: fallback_list_files constructed "**/.md" instead of "**/*.md"
  when extension option was passed, matching 0 files in non-git environments.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.GitTrees

  describe "list_files with extension filter (regression)" do
    test "finds .md files in .aiad/agents/ directory" do
      agents_dir = Path.join(File.cwd!(), ".aiad/agents")

      if File.exists?(agents_dir) do
        {:ok, files} = GitTrees.list_files(agents_dir, extension: ".md")

        assert is_list(files)
        assert length(files) > 0, "Expected to find .md files in #{agents_dir}"
        assert Enum.all?(files, &String.ends_with?(&1, ".md"))
      end
    end

    test "finds .md files using fallback when git is unavailable" do
      # Create a temp directory outside any git repo to force fallback
      tmp_dir = Path.join(System.tmp_dir!(), "git_trees_test_#{System.unique_integer([:positive])}")
      File.mkdir_p!(tmp_dir)

      try do
        # Create test .md files
        File.write!(Path.join(tmp_dir, "agent1.md"), "# Agent 1")
        File.write!(Path.join(tmp_dir, "agent2.md"), "# Agent 2")
        File.write!(Path.join(tmp_dir, "not_md.txt"), "text file")

        {:ok, files} = GitTrees.list_files(tmp_dir, extension: ".md")

        assert length(files) == 2
        assert Enum.all?(files, &String.ends_with?(&1, ".md"))
        refute Enum.any?(files, &String.ends_with?(&1, ".txt"))
      after
        File.rm_rf!(tmp_dir)
      end
    end
  end
end
