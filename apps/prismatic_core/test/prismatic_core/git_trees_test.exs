defmodule PrismaticCore.GitTreesTest do
  @moduledoc """
  Comprehensive tests for PrismaticCore.GitTrees module.

  Tests O(1) git ls-tree operations with fallback to filesystem operations.

  Note: `GitTrees` anchors every lookup to the git repository root via
  `repo_root/0`, regardless of the OS working directory the test runner
  happens to be invoked from (umbrella `mix test` from the repo root, or
  `mix test` run directly inside apps/prismatic_core/). Paths passed to
  `GitTrees` functions here are therefore repo-root-relative
  (e.g. "apps/prismatic_core/lib/"), not relative to this app's directory.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.GitTrees

  describe "list_files/2" do
    test "lists files in a valid path" do
      assert {:ok, files} = GitTrees.list_files("apps/prismatic_core/lib/")
      assert is_list(files)
      assert files != []
      assert Enum.all?(files, &is_binary/1)
    end

    test "lists files with extension filter" do
      assert {:ok, files} = GitTrees.list_files("apps/prismatic_core/lib/", extension: ".ex")
      assert is_list(files)
      assert Enum.all?(files, &String.ends_with?(&1, ".ex"))
    end

    test "lists files with extensions filter" do
      assert {:ok, files} = GitTrees.list_files(".", extensions: [".ex", ".exs"])

      assert is_list(files)

      assert Enum.all?(files, fn f ->
               String.ends_with?(f, ".ex") || String.ends_with?(f, ".exs")
             end)
    end

    test "lists files with pattern filter" do
      assert {:ok, files} = GitTrees.list_files("apps/prismatic_core/lib/", pattern: ~r/git_trees/)

      assert is_list(files)
      assert Enum.any?(files, &String.contains?(&1, "git_trees"))
    end

    test "returns empty list for non-existent path in git" do
      assert {:ok, files} = GitTrees.list_files("non_existent_path_xyz_123/")
      assert files == []
    end

    test "handles root path" do
      assert {:ok, files} = GitTrees.list_files(".")
      assert is_list(files)
      assert files != []
    end
  end

  describe "list_dir/2" do
    test "lists directory entries" do
      assert {:ok, entries} = GitTrees.list_dir("apps/prismatic_core/lib/")
      assert is_list(entries)
    end

    test "lists with extension filter" do
      assert {:ok, entries} = GitTrees.list_dir("apps/prismatic_core/lib/", extension: ".ex")
      assert is_list(entries)
    end
  end

  describe "count_files/2" do
    test "counts files in a path" do
      assert {:ok, count} = GitTrees.count_files("apps/prismatic_core/lib/")
      assert is_integer(count)
      assert count > 0
    end

    test "counts files with extension filter" do
      assert {:ok, count} = GitTrees.count_files(".", extension: ".ex")
      assert is_integer(count)
      assert count > 0
    end

    test "counts files with extensions filter" do
      {:ok, ex_count} = GitTrees.count_files(".", extension: ".ex")
      {:ok, exs_count} = GitTrees.count_files(".", extension: ".exs")

      {:ok, combined_count} = GitTrees.count_files(".", extensions: [".ex", ".exs"])

      assert combined_count == ex_count + exs_count
    end

    test "returns zero for non-existent path" do
      assert {:ok, 0} = GitTrees.count_files("non_existent_path_xyz_123/")
    end
  end

  describe "find_files/2" do
    test "finds files matching regex" do
      assert {:ok, files} = GitTrees.find_files("apps/prismatic_core/test/", ~r/_test\.exs$/)
      assert is_list(files)
      assert files != []
      assert Enum.all?(files, &String.ends_with?(&1, "_test.exs"))
    end

    test "finds files with complex pattern" do
      assert {:ok, files} = GitTrees.find_files(".", ~r/\.md$/)
      assert is_list(files)
      # Should find at least README or CLAUDE.md
      assert files != []
    end

    test "returns empty list for non-matching pattern" do
      assert {:ok, []} = GitTrees.find_files(".", ~r/xyz_nonexistent_123/)
    end
  end

  describe "list_subdirs/1" do
    test "lists subdirectories in lib/" do
      assert {:ok, dirs} = GitTrees.list_subdirs("apps/prismatic_core/lib/")
      assert is_list(dirs)
    end

    test "returns empty for file path" do
      # A file path should return empty subdirs
      assert {:ok, dirs} = GitTrees.list_subdirs("apps/prismatic_core/mix.exs")
      assert dirs == []
    end
  end

  describe "exists?/1" do
    test "returns true for existing file" do
      assert GitTrees.exists?("apps/prismatic_core/mix.exs")
    end

    test "returns true for existing directory" do
      assert GitTrees.exists?("apps/prismatic_core/lib/")
    end

    test "returns false for non-existent path" do
      refute GitTrees.exists?("non_existent_file_xyz_123.ex")
    end

    test "returns true for existing Elixir file" do
      assert GitTrees.exists?("apps/prismatic_core/lib/prismatic_core.ex")
    end
  end

  describe "performance characteristics" do
    @tag timeout: 10_000
    test "list_files is fast" do
      {time_us, {:ok, files}} = :timer.tc(fn -> GitTrees.list_files(".") end)

      # Should complete in under 500ms (generous for CI)
      assert time_us < 500_000, "list_files took #{time_us / 1000}ms, expected < 500ms"

      # Should return files
      assert files != []
    end

    @tag timeout: 10_000
    test "count_files is fast" do
      {time_us, {:ok, count}} = :timer.tc(fn -> GitTrees.count_files(".", extension: ".ex") end)

      # Should complete in under 500ms
      assert time_us < 500_000, "count_files took #{time_us / 1000}ms, expected < 500ms"

      # Should count files
      assert count > 0
    end

    @tag timeout: 10_000
    test "find_files is fast with regex" do
      {time_us, {:ok, files}} = :timer.tc(fn -> GitTrees.find_files(".", ~r/\.ex$/) end)

      # Should complete in under 500ms
      assert time_us < 500_000, "find_files took #{time_us / 1000}ms, expected < 500ms"

      # Should find files
      assert files != []
    end
  end

  describe "edge cases" do
    test "handles empty extension filter gracefully" do
      # nil extension should return all files
      {:ok, all_files} = GitTrees.list_files("apps/prismatic_core/lib/")
      {:ok, filtered_files} = GitTrees.list_files("apps/prismatic_core/lib/", extension: nil)

      assert all_files == filtered_files
    end

    test "handles path with trailing slash" do
      {:ok, files1} = GitTrees.list_files("apps/prismatic_core/lib/")
      {:ok, files2} = GitTrees.list_files("apps/prismatic_core/lib")

      # Both should work and return the same files
      assert length(files1) == length(files2)
    end

    test "handles unicode in paths" do
      # This tests that the module handles unicode correctly
      # Even if no such files exist, it should not crash
      assert {:ok, _} = GitTrees.list_files("čeština/")
    end

    test "binary pattern filter" do
      assert {:ok, files} = GitTrees.list_files("apps/prismatic_core/lib/", pattern: "git_trees")

      assert is_list(files)
    end
  end

  describe "grep_files/3" do
    test "searches for pattern in files with basic string" do
      assert {:ok, matches} = GitTrees.grep_files("apps/prismatic_core/lib/", "defmodule")

      assert is_list(matches)
      assert matches != []

      # Each match should have required fields
      Enum.each(matches, fn match ->
        assert Map.has_key?(match, :file)
        assert Map.has_key?(match, :line)
        assert Map.has_key?(match, :content)
        assert is_binary(match.file)
        assert is_integer(match.line)
        assert match.line > 0
        assert is_binary(match.content)
        assert String.contains?(match.content, "defmodule")
      end)
    end

    test "searches with regex pattern" do
      regex = ~r/def\s+\w+/
      assert {:ok, matches} = GitTrees.grep_files("apps/prismatic_core/lib/", regex)

      assert is_list(matches)

      # Verify matches contain function definitions
      Enum.each(matches, fn match ->
        assert Regex.match?(regex, match.content)
      end)
    end

    test "filters by extension" do
      # Scoped to this app (not "." / the full repo root) — grep_files/3
      # reads every matched file's content, and "." now correctly spans the
      # whole ~18k-file monorepo since repo_root/0 anchors it consistently,
      # which is both slow and not what this test is exercising.
      assert {:ok, matches} =
               GitTrees.grep_files("apps/prismatic_core/", "defmodule", extension: ".ex")

      # All matches should be from .ex files
      Enum.each(matches, fn match ->
        assert String.ends_with?(match.file, ".ex")
      end)
    end

    test "filters by multiple extensions" do
      assert {:ok, matches} =
               GitTrees.grep_files("apps/prismatic_core/", "test", extensions: [".ex", ".exs"])

      # All matches should be from .ex or .exs files
      Enum.each(matches, fn match ->
        assert String.ends_with?(match.file, ".ex") or String.ends_with?(match.file, ".exs")
      end)
    end

    test "case insensitive search" do
      assert {:ok, sensitive} =
               GitTrees.grep_files("apps/prismatic_core/lib/", "DefModule", case_insensitive: false)

      assert {:ok, insensitive} =
               GitTrees.grep_files("apps/prismatic_core/lib/", "DefModule", case_insensitive: true)

      # Case insensitive should find more matches
      assert length(insensitive) >= length(sensitive)
    end

    test "limits results with max_results option" do
      assert {:ok, unlimited} = GitTrees.grep_files("apps/prismatic_core/lib/", "def")
      assert {:ok, limited} = GitTrees.grep_files("apps/prismatic_core/lib/", "def", max_results: 5)

      if length(unlimited) > 5 do
        assert length(limited) == 5
      else
        assert length(limited) == length(unlimited)
      end
    end

    test "returns empty list for non-matching pattern" do
      assert {:ok, []} =
               GitTrees.grep_files("apps/prismatic_core/lib/", "xyz_nonexistent_pattern_123")
    end

    test "handles non-existent path" do
      assert {:ok, []} = GitTrees.grep_files("non_existent_path/", "defmodule")
    end

    test "always returns ok tuple format" do
      # Test various scenarios to ensure consistent return format
      {:ok, matches1} = GitTrees.grep_files("apps/prismatic_core/lib/", "defmodule")
      {:ok, matches2} = GitTrees.grep_files("non_existent/", "test")
      {:ok, matches3} = GitTrees.grep_files("apps/prismatic_core/lib/", "xyz_nonexistent")

      assert is_list(matches1)
      assert is_list(matches2)
      assert is_list(matches3)
    end
  end

  describe "find_files/3 with options" do
    test "find_files acts as alias for list_files with regex pattern" do
      {:ok, list_result} =
        GitTrees.list_files("apps/prismatic_core/test/", pattern: ~r/_test\.exs$/)

      {:ok, find_result} = GitTrees.find_files("apps/prismatic_core/test/", ~r/_test\.exs$/)

      # Results should be identical
      assert Enum.sort(list_result) == Enum.sort(find_result)
    end

    test "find_files always returns ok tuple format" do
      {:ok, matches1} = GitTrees.find_files("apps/prismatic_core/lib/", ~r/\.ex$/)
      {:ok, matches2} = GitTrees.find_files("non_existent/", ~r/\.ex$/)

      assert is_list(matches1)
      assert is_list(matches2)
    end
  end

  describe "integration with git" do
    test "respects git tracking (ignores untracked files)" do
      # This test verifies that only git-tracked files are returned
      {:ok, files} = GitTrees.list_files("apps/prismatic_core/lib/")

      # All returned files should exist in git (not just filesystem)
      # Verify by checking they don't include common untracked patterns
      refute Enum.any?(files, &String.contains?(&1, ".gitignore_test_file"))
    end

    test "works with current HEAD" do
      # Verify we're querying the current HEAD, not working tree
      {:ok, files} = GitTrees.list_files(".")

      # Should contain known tracked files
      assert Enum.any?(files, &String.contains?(&1, "mix.exs"))
    end
  end
end
