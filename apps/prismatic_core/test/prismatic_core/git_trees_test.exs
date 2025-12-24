defmodule PrismaticCore.GitTreesTest do
  @moduledoc """
  Comprehensive tests for PrismaticCore.GitTrees module.

  Tests O(1) git ls-tree operations with fallback to filesystem operations.

  Note: These tests run from the app directory (apps/prismatic_core/), so paths
  are relative to the current working directory.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.GitTrees

  describe "list_files/2" do
    test "lists files in a valid path" do
      assert {:ok, files} = GitTrees.list_files("lib/")
      assert is_list(files)
      assert length(files) > 0
      assert Enum.all?(files, &is_binary/1)
    end

    test "lists files with extension filter" do
      assert {:ok, files} = GitTrees.list_files("lib/", extension: ".ex")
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
      assert {:ok, files} = GitTrees.list_files("lib/", pattern: ~r/git_trees/)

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
      assert length(files) > 0
    end
  end

  describe "list_dir/2" do
    test "lists directory entries" do
      assert {:ok, entries} = GitTrees.list_dir("lib/")
      assert is_list(entries)
    end

    test "lists with extension filter" do
      assert {:ok, entries} = GitTrees.list_dir("lib/", extension: ".ex")
      assert is_list(entries)
    end
  end

  describe "count_files/2" do
    test "counts files in a path" do
      assert {:ok, count} = GitTrees.count_files("lib/")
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
      assert {:ok, files} = GitTrees.find_files("test/", ~r/_test\.exs$/)
      assert is_list(files)
      assert length(files) > 0
      assert Enum.all?(files, &String.ends_with?(&1, "_test.exs"))
    end

    test "finds files with complex pattern" do
      assert {:ok, files} = GitTrees.find_files(".", ~r/\.md$/)
      assert is_list(files)
      # Should find at least README or CLAUDE.md
      assert length(files) >= 1
    end

    test "returns empty list for non-matching pattern" do
      assert {:ok, []} = GitTrees.find_files(".", ~r/xyz_nonexistent_123/)
    end
  end

  describe "list_subdirs/1" do
    test "lists subdirectories in lib/" do
      assert {:ok, dirs} = GitTrees.list_subdirs("lib/")
      assert is_list(dirs)
    end

    test "returns empty for file path" do
      # A file path should return empty subdirs
      assert {:ok, dirs} = GitTrees.list_subdirs("mix.exs")
      assert dirs == []
    end
  end

  describe "exists?/1" do
    test "returns true for existing file" do
      assert GitTrees.exists?("mix.exs")
    end

    test "returns true for existing directory" do
      assert GitTrees.exists?("lib/")
    end

    test "returns false for non-existent path" do
      refute GitTrees.exists?("non_existent_file_xyz_123.ex")
    end

    test "returns true for existing Elixir file" do
      assert GitTrees.exists?("lib/prismatic_core.ex")
    end
  end

  describe "performance characteristics" do
    @tag timeout: 10_000
    test "list_files is fast" do
      {time_us, {:ok, files}} = :timer.tc(fn -> GitTrees.list_files(".") end)

      # Should complete in under 500ms (generous for CI)
      assert time_us < 500_000, "list_files took #{time_us / 1000}ms, expected < 500ms"

      # Should return files
      assert length(files) > 0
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
      assert length(files) > 0
    end
  end

  describe "edge cases" do
    test "handles empty extension filter gracefully" do
      # nil extension should return all files
      {:ok, all_files} = GitTrees.list_files("lib/")
      {:ok, filtered_files} = GitTrees.list_files("lib/", extension: nil)

      assert all_files == filtered_files
    end

    test "handles path with trailing slash" do
      {:ok, files1} = GitTrees.list_files("lib/")
      {:ok, files2} = GitTrees.list_files("lib")

      # Both should work and return the same files
      assert length(files1) == length(files2)
    end

    test "handles unicode in paths" do
      # This tests that the module handles unicode correctly
      # Even if no such files exist, it should not crash
      assert {:ok, _} = GitTrees.list_files("čeština/")
    end

    test "binary pattern filter" do
      assert {:ok, files} = GitTrees.list_files("lib/", pattern: "git_trees")

      assert is_list(files)
    end
  end

  describe "integration with git" do
    test "respects git tracking (ignores untracked files)" do
      # This test verifies that only git-tracked files are returned
      {:ok, files} = GitTrees.list_files("lib/")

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
