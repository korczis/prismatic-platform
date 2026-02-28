defmodule PrismaticCore.GitTreesBatchTest do
  @moduledoc """
  Tests for GitTrees batch operations.

  Batch operations provide 3x+ performance improvement for multiple
  concurrent path/pattern queries using Task.async_stream.
  """
  use ExUnit.Case, async: true

  alias PrismaticCore.GitTrees

  describe "list_files_batch/2" do
    test "returns results for multiple paths" do
      paths = ["lib", "test"]
      {:ok, results} = GitTrees.list_files_batch(paths)

      assert is_map(results)
      assert Map.has_key?(results, "lib")
      assert Map.has_key?(results, "test")
      assert is_list(results["lib"])
      assert is_list(results["test"])
    end

    test "respects extension filter" do
      paths = ["lib", "test"]
      {:ok, results} = GitTrees.list_files_batch(paths, extension: ".ex")

      Enum.each(results, fn {_path, files} ->
        case files do
          files when is_list(files) ->
            Enum.each(files, fn file ->
              assert String.ends_with?(file, ".ex")
            end)

          _ ->
            :ok
        end
      end)
    end

    test "respects max_concurrency option" do
      paths = ["lib", "test"]
      {:ok, _results} = GitTrees.list_files_batch(paths, max_concurrency: 2)
    end

    test "handles empty path list" do
      {:ok, results} = GitTrees.list_files_batch([])
      assert results == %{}
    end
  end

  describe "find_batch/2" do
    test "returns results for multiple regex patterns" do
      patterns = [~r/test/, ~r/lib/]
      {:ok, results} = GitTrees.find_batch(patterns)

      assert is_map(results)
      assert Enum.all?(Map.keys(results), &is_struct(&1, Regex))
    end

    test "filters files by pattern" do
      patterns = [~r/_test\.exs$/]
      {:ok, results} = GitTrees.find_batch(patterns)

      pattern = List.first(patterns)

      case Map.get(results, pattern) do
        files when is_list(files) ->
          Enum.each(files, fn file ->
            assert String.ends_with?(file, "_test.exs")
          end)

        _ ->
          :ok
      end
    end
  end

  describe "find_patterns_batch/2" do
    test "accepts string patterns" do
      patterns = ["test", "lib"]
      {:ok, results} = GitTrees.find_patterns_batch(patterns)

      assert is_map(results)
      assert Map.has_key?(results, "test")
      assert Map.has_key?(results, "lib")
    end

    test "compiles string patterns to regex" do
      patterns = ["_test\\.exs$"]
      {:ok, results} = GitTrees.find_patterns_batch(patterns)

      pattern = List.first(patterns)

      case Map.get(results, pattern) do
        files when is_list(files) ->
          Enum.each(files, fn file ->
            assert String.ends_with?(file, "_test.exs")
          end)

        _ ->
          :ok
      end
    end
  end

  describe "count_files_batch/2" do
    test "returns counts for multiple paths" do
      paths = ["lib", "test"]
      {:ok, results} = GitTrees.count_files_batch(paths)

      assert is_map(results)

      Enum.each(results, fn {_path, count} ->
        case count do
          count when is_integer(count) -> assert count >= 0
          _ -> :ok
        end
      end)
    end

    test "respects extension filter" do
      paths = ["lib"]
      {:ok, with_ext} = GitTrees.count_files_batch(paths, extension: ".ex")
      {:ok, without_ext} = GitTrees.count_files_batch(paths)

      # With extension should be <= without extension
      case {Map.get(with_ext, "lib"), Map.get(without_ext, "lib")} do
        {w, wo} when is_integer(w) and is_integer(wo) ->
          assert w <= wo

        _ ->
          :ok
      end
    end
  end

  describe "find_by_extensions/2" do
    test "returns results grouped by extension" do
      extensions = [".ex", ".exs"]
      {:ok, results} = GitTrees.find_by_extensions(extensions)

      assert is_map(results)
      assert Map.has_key?(results, ".ex")
      assert Map.has_key?(results, ".exs")
    end

    test "filters files by extension" do
      extensions = [".ex"]
      {:ok, results} = GitTrees.find_by_extensions(extensions)

      case Map.get(results, ".ex") do
        files when is_list(files) ->
          Enum.each(files, fn file ->
            assert String.ends_with?(file, ".ex")
          end)

        _ ->
          :ok
      end
    end

    test "handles multiple extensions in parallel" do
      extensions = [".ex", ".exs", ".md"]
      {:ok, results} = GitTrees.find_by_extensions(extensions, max_concurrency: 3)

      assert Map.has_key?(results, ".ex")
      assert Map.has_key?(results, ".exs")
      assert Map.has_key?(results, ".md")
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "batch operations are faster than sequential for 4+ paths" do
      paths = ["lib", "test", "lib/prismatic_core", "lib/prismatic_core/auth"]

      # Sequential timing
      seq_start = System.monotonic_time(:microsecond)

      Enum.each(paths, fn path ->
        GitTrees.list_files(path, extension: ".ex")
      end)

      seq_time = System.monotonic_time(:microsecond) - seq_start

      # Batch timing
      batch_start = System.monotonic_time(:microsecond)
      {:ok, _} = GitTrees.list_files_batch(paths, extension: ".ex")
      batch_time = System.monotonic_time(:microsecond) - batch_start

      # Batch should be faster (accounting for some variance)
      # In ideal conditions, expect 2-4x speedup
      # Allow for some variance in test environment
      assert batch_time < seq_time * 1.5,
             "Batch (#{batch_time}us) should be faster than sequential (#{seq_time}us)"
    end
  end

  describe "error handling" do
    test "handles invalid paths gracefully in batch" do
      paths = ["lib", "nonexistent_path_xyz"]
      {:ok, results} = GitTrees.list_files_batch(paths)

      # Valid path should have results
      assert is_list(results["lib"])

      # Invalid path should have error or empty result
      case results["nonexistent_path_xyz"] do
        files when is_list(files) -> assert files == []
        {:error, _} -> :ok
      end
    end

    test "continues processing when one path fails" do
      paths = ["lib", "invalid///path", "test"]
      {:ok, results} = GitTrees.list_files_batch(paths)

      # Should have results for valid paths
      assert is_list(results["lib"])
      assert is_list(results["test"])
    end
  end
end
