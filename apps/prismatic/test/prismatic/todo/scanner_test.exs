defmodule Prismatic.Todo.ScannerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Todo.Scanner

  describe "todo_line?/1" do
    test "matches TODO comments" do
      assert Scanner.todo_line?("# TODO: fix this")
      assert Scanner.todo_line?("  # TODO implement feature")
      assert Scanner.todo_line?("# todo: lowercase")
    end

    test "rejects non-TODO lines" do
      refute Scanner.todo_line?("def todo_function, do: :ok")
      refute Scanner.todo_line?("# This is a regular comment")
      refute Scanner.todo_line?("")
    end
  end

  describe "scan_file/1" do
    setup do
      tmp_dir = System.tmp_dir!()
      path = Path.join(tmp_dir, "test_todo_#{System.unique_integer([:positive])}.ex")
      {:ok, test_path: path}
    end

    test "extracts TODO items with line numbers", %{test_path: path} do
      File.write!(path, """
      defmodule Test do
        # TODO: first item
        def foo, do: :ok
        # TODO: second item PLAT-123
      end
      """)

      todos = Scanner.scan_file(path)
      assert length(todos) == 2

      [first, second] = todos
      assert first.file == path
      assert first.line == 2
      assert first.content =~ "first item"
      refute first.has_ticket

      assert second.line == 4
      assert second.has_ticket

      File.rm(path)
    end

    test "returns empty list for files without TODOs", %{test_path: path} do
      File.write!(path, """
      defmodule Clean do
        def foo, do: :ok
      end
      """)

      assert Scanner.scan_file(path) == []
      File.rm(path)
    end

    test "returns empty list for nonexistent file" do
      assert Scanner.scan_file("/nonexistent/file.ex") == []
    end
  end

  describe "scan/1" do
    test "returns {:ok, todos} tuple" do
      assert {:ok, todos} = Scanner.scan(paths: ["apps/prismatic/lib/prismatic/todo/"])
      assert is_list(todos)
    end
  end

  describe "collect_files/1" do
    test "collects .ex files from a valid path" do
      files = Scanner.collect_files("apps/prismatic/lib/prismatic/todo")
      # Falls back to wildcard when not in a git context for this path
      assert is_list(files)
    end
  end
end
