defmodule PrismaticIssueIntel.SourceGraphTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.SourceGraph

  @tmp_dir System.tmp_dir!() |> Path.join("issue_intel_source_graph_test")

  setup do
    File.mkdir_p!(@tmp_dir)
    on_exit(fn -> File.rm_rf!(@tmp_dir) end)
    :ok
  end

  describe "from_files/1" do
    test "parses a simple module with aliases" do
      path =
        write_source(:simple, """
        defmodule MyApp.Foo do
          alias MyApp.Bar
          alias MyApp.Baz

          def hello, do: :world
        end
        """)

      assert {:ok, graph} = SourceGraph.from_files([path])
      assert SourceGraph.module_count(graph) == 1
      assert {:ok, deps} = SourceGraph.deps_of(graph, "MyApp.Foo")
      assert deps == ["MyApp.Bar", "MyApp.Baz"]
    end

    test "captures use, import, require directives" do
      path =
        write_source(:directives, """
        defmodule MyApp.User do
          use Ecto.Schema
          import Ecto.Changeset
          require Logger

          def hello, do: :world
        end
        """)

      assert {:ok, graph} = SourceGraph.from_files([path])
      assert {:ok, deps} = SourceGraph.deps_of(graph, "MyApp.User")
      assert "Ecto.Schema" in deps
      assert "Ecto.Changeset" in deps
      assert "Logger" in deps
    end

    test "skipped list captures unreadable files (no fabrication per NMND)" do
      assert {:ok, graph} = SourceGraph.from_files(["/nonexistent/file.ex"])
      assert SourceGraph.module_count(graph) == 0
      assert SourceGraph.skipped_count(graph) == 1
    end

    test "skipped list captures parse errors" do
      path = write_source(:bad, "this is not valid elixir {")
      assert {:ok, graph} = SourceGraph.from_files([path])
      assert SourceGraph.skipped_count(graph) == 1
    end

    test "merges deps when same module appears in multiple files" do
      path1 =
        write_source(:m1, """
        defmodule MyApp.Multi do
          alias MyApp.A
        end
        """)

      path2 =
        write_source(:m2, """
        defmodule MyApp.Multi do
          alias MyApp.B
        end
        """)

      assert {:ok, graph} = SourceGraph.from_files([path1, path2])
      assert {:ok, deps} = SourceGraph.deps_of(graph, "MyApp.Multi")
      assert deps == ["MyApp.A", "MyApp.B"]
    end
  end

  describe "deps_of/2" do
    test "returns :not_found for unknown module" do
      {:ok, graph} = SourceGraph.from_files([])
      assert :not_found = SourceGraph.deps_of(graph, "Unknown")
    end
  end

  describe "transitive_deps/3" do
    test "follows transitive deps within max_depth" do
      a_path =
        write_source(:a, """
        defmodule G.A do
          alias G.B
        end
        """)

      b_path =
        write_source(:b, """
        defmodule G.B do
          alias G.C
        end
        """)

      c_path =
        write_source(:c, """
        defmodule G.C do
          alias G.D
        end
        """)

      assert {:ok, graph} = SourceGraph.from_files([a_path, b_path, c_path])
      assert {:ok, deps_d2} = SourceGraph.transitive_deps(graph, "G.A", 2)
      assert "G.B" in deps_d2
      assert "G.C" in deps_d2
      refute "G.D" in deps_d2
    end

    test "handles cycles without infinite loop" do
      path =
        write_source(:cycle, """
        defmodule G.X do
          alias G.Y
        end
        defmodule G.Y do
          alias G.X
        end
        """)

      assert {:ok, graph} = SourceGraph.from_files([path])
      assert {:ok, deps} = SourceGraph.transitive_deps(graph, "G.X", 5)
      assert "G.Y" in deps
    end

    test "returns :not_found for unknown seed module" do
      {:ok, graph} = SourceGraph.from_files([])
      assert :not_found = SourceGraph.transitive_deps(graph, "Nope", 3)
    end
  end

  defp write_source(label, source) do
    path = Path.join(@tmp_dir, "#{label}.ex")
    File.write!(path, source)
    path
  end
end
