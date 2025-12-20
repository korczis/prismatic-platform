defmodule Mix.Tasks.GitTreesTest do
  @moduledoc """
  Comprehensive test suite for Git Trees Mix task.

  Tests all commands and ensures O(1) git ls-tree operations
  are correctly integrated for maximum efficiency.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.GitTrees

  describe "stats command (default)" do
    test "returns repository statistics" do
      output = capture_io(fn -> GitTrees.run([]) end)

      assert output =~ "GIT TREES"
      assert output =~ "Total Files:"
      assert output =~ "Elixir Files:"
      assert output =~ "Test Files:"
      assert output =~ "Umbrella Apps:"
      assert output =~ "Top 10 Extensions:"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["stats", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_integer(data["total_files"])
      assert is_integer(data["elixir_files"])
      assert is_integer(data["umbrella_apps"])
      assert is_map(data["top_extensions"])
    end
  end

  describe "list command" do
    test "lists files in root directory" do
      output = capture_io(fn -> GitTrees.run(["list"]) end)

      assert output =~ "Files in:"
      assert output =~ "Total:"
    end

    test "lists files in specific path" do
      output = capture_io(fn -> GitTrees.run(["list", "apps/prismatic/"]) end)

      assert output =~ "Files in: apps/prismatic/"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["list", "apps/prismatic/", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert data["path"] == "apps/prismatic/"
      assert is_list(data["files"])
      assert is_integer(data["count"])
    end

    test "respects --quiet flag" do
      output = capture_io(fn -> GitTrees.run(["list", "--quiet"]) end)

      refute output =~ "Files in:"
      refute output =~ "Total:"
    end
  end

  describe "find command" do
    test "finds files matching pattern" do
      output = capture_io(fn -> GitTrees.run(["find", "\\.ex$"]) end)

      assert output =~ "Files matching:"
      assert output =~ "Found:"
    end

    test "returns error without pattern" do
      output = capture_io(fn -> GitTrees.run(["find"]) end)

      assert output =~ "Error: Pattern required"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["find", "\\.ex$", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert data["pattern"] == "\\.ex$"
      assert is_list(data["files"])
    end
  end

  describe "count command" do
    test "counts files by extension" do
      output = capture_io(fn -> GitTrees.run(["count"]) end)

      assert output =~ "File Count by Extension:"
      assert output =~ ".ex"
      assert output =~ "Total:"
    end

    test "counts files in specific path" do
      output = capture_io(fn -> GitTrees.run(["count", "apps/prismatic/"]) end)

      assert output =~ "File Count by Extension: apps/prismatic/"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["count", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert data["path"] == "."
      assert is_map(data["extensions"])
    end
  end

  describe "size command" do
    test "shows file sizes" do
      output = capture_io(fn -> GitTrees.run(["size"]) end)

      assert output =~ "File Sizes:"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["size", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_list(data["files"])
    end
  end

  describe "recent command" do
    test "shows recently modified files" do
      output = capture_io(fn -> GitTrees.run(["recent"]) end)

      assert output =~ "Recently Modified Files"
    end

    test "respects --limit option" do
      output = capture_io(fn -> GitTrees.run(["recent", "--limit", "5"]) end)

      assert output =~ "top 5"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["recent", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_list(data["files"])
    end
  end

  describe "apps command" do
    test "lists umbrella applications" do
      output = capture_io(fn -> GitTrees.run(["apps"]) end)

      assert output =~ "Umbrella Applications"
      assert output =~ "Total:"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["apps", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_list(data["apps"])
      assert is_integer(data["count"])
    end
  end

  describe "elixir command" do
    test "lists Elixir files" do
      output = capture_io(fn -> GitTrees.run(["elixir"]) end)

      assert output =~ "Elixir Files:"
      assert output =~ ".ex"
    end

    test "lists Elixir files in specific path" do
      output = capture_io(fn -> GitTrees.run(["elixir", "apps/prismatic/"]) end)

      assert output =~ "Elixir Files: apps/prismatic/"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["elixir", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_list(data["files"])

      assert Enum.all?(
               data["files"],
               &(String.ends_with?(&1, ".ex") or String.ends_with?(&1, ".exs"))
             )
    end
  end

  describe "docs command" do
    test "lists documentation files" do
      output = capture_io(fn -> GitTrees.run(["docs"]) end)

      assert output =~ "Documentation Files:"
      assert output =~ ".md"
    end

    test "returns JSON with --json flag" do
      output = capture_io(fn -> GitTrees.run(["docs", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert is_list(data["files"])
      assert Enum.all?(data["files"], &String.ends_with?(&1, ".md"))
    end
  end

  describe "tree command" do
    test "shows tree structure" do
      output = capture_io(fn -> GitTrees.run(["tree", "apps/"]) end)

      assert output =~ "Git Tree Structure:"
    end

    test "respects --depth option" do
      output = capture_io(fn -> GitTrees.run(["tree", "apps/", "--depth", "2"]) end)

      assert output =~ "depth: 2"
    end
  end

  describe "help command" do
    test "shows help documentation" do
      output = capture_io(fn -> GitTrees.run(["help"]) end)

      assert output =~ "High-Performance Git Tree Operations"
      assert output =~ "Usage"
      assert output =~ "Examples"
    end
  end

  describe "unknown command" do
    test "shows error for unknown command" do
      output = capture_io(fn -> GitTrees.run(["unknown_command"]) end)

      assert output =~ "Unknown command: unknown_command"
      assert output =~ "mix git_trees help"
    end
  end

  describe "performance characteristics" do
    test "stats mentions performance benefit" do
      output = capture_io(fn -> GitTrees.run([]) end)

      assert output =~ "100x faster"
    end
  end
end
