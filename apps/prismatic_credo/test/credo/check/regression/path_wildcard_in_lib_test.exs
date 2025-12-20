defmodule Credo.Check.Regression.PathWildcardInLibTest do
  use Credo.Test.Case

  alias Credo.Check.Regression.PathWildcardInLib

  describe "Path.wildcard detection" do
    test "reports Path.wildcard in lib/ code" do
      source = """
      defmodule MyModule do
        def get_files do
          Path.wildcard("apps/*/lib/**/*.ex")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/my_module.ex")

      assert length(issues) == 1
      assert hd(issues).message =~ "Path.wildcard"
      assert hd(issues).message =~ "O(1) performance"
    end

    test "ignores Path.wildcard in test files" do
      source = """
      defmodule MyModuleTest do
        def get_test_files do
          Path.wildcard("test/**/*_test.exs")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "test/my_module_test.exs")

      assert issues == []
    end

    test "ignores Path.wildcard in git_trees.ex" do
      source = """
      defmodule Mix.Tasks.GitTrees do
        def internal_use do
          Path.wildcard("apps/*/mix.exs")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/mix/tasks/git_trees.ex")

      assert issues == []
    end
  end

  describe "File.ls! detection" do
    test "reports File.ls! in lib/ code" do
      source = """
      defmodule MyModule do
        def list_dirs do
          File.ls!("/some/path")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/my_module.ex")

      assert length(issues) == 1
      assert hd(issues).message =~ "File.ls!"
    end

    test "ignores File.ls! in test files" do
      source = """
      defmodule MyModuleTest do
        def setup_dirs do
          File.ls!("/test/fixtures")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "test/my_module_test.exs")

      assert issues == []
    end
  end

  describe "System.cmd find detection" do
    test "reports System.cmd find in lib/ code" do
      source = """
      defmodule MyModule do
        def find_files do
          System.cmd("find", [".", "-name", "*.ex"])
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/my_module.ex")

      assert length(issues) == 1
      assert hd(issues).message =~ "find"
    end
  end

  describe "whitelisted paths" do
    test "ignores benchmark files" do
      source = """
      defmodule MyBenchmark do
        def run do
          Path.wildcard("**/*.ex")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/benchmark/my_benchmark.ex")

      assert issues == []
    end

    test "ignores demo files" do
      source = """
      defmodule MyDemo do
        def run do
          Path.wildcard("**/*.ex")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "demo/my_demo.exs")

      assert issues == []
    end
  end

  describe "protocol reference" do
    test "issue message references protocol" do
      source = """
      defmodule MyModule do
        def bad do
          Path.wildcard("**/*")
        end
      end
      """

      issues = run_path_wildcard_check(source, filename: "lib/my_module.ex")

      assert hd(issues).message =~ "GIT-TREES-EFFICIENCY-PROTOCOL.md"
    end
  end

  # Helper function
  defp run_path_wildcard_check(source, opts) do
    filename = Keyword.get(opts, :filename, "lib/test.ex")

    source
    |> Credo.SourceFile.parse(filename)
    |> PathWildcardInLib.run([])
  end
end
