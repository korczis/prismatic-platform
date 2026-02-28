defmodule Credo.Check.Regression.IoInspectInProductionTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.IoInspectInProduction

  @moduletag :regression_check

  describe "IO.inspect detection in lib/" do
    test "detects IO.inspect/1 in lib/ code" do
      code = """
      defmodule MyLib do
        def process(data) do
          data
          |> IO.inspect()
          |> transform()
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = IoInspectInProduction.run(source)

      assert length(issues) >= 1
      assert List.first(issues).trigger == "IO.inspect"
    end

    test "detects IO.inspect/2 with label in lib/ code" do
      code = """
      defmodule MyLib do
        def process(data) do
          data
          |> IO.inspect(label: "debug")
          |> transform()
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = IoInspectInProduction.run(source)

      assert issues != []
    end

    test "detects multiple IO.inspect calls" do
      code = """
      defmodule MyLib do
        def process(data) do
          data
          |> IO.inspect(label: "before")
          |> transform()
          |> IO.inspect(label: "after")
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = IoInspectInProduction.run(source)

      assert length(issues) >= 2
    end
  end

  describe "allowed locations" do
    test "ignores IO.inspect in test files" do
      code = """
      defmodule MyLibTest do
        use ExUnit.Case

        test "something" do
          data = get_data()
          IO.inspect(data, label: "test debug")
          assert data != nil
        end
      end
      """

      source = create_source_with_path(code, "test/my_lib_test.exs")
      issues = IoInspectInProduction.run(source, exclude_test_files: true)

      assert issues == []
    end

    test "ignores IO.inspect outside lib/ directories" do
      code = """
      defmodule MyScript do
        def run do
          IO.inspect(:hello)
        end
      end
      """

      source = create_source_with_path(code, "scripts/my_script.ex")
      issues = IoInspectInProduction.run(source)

      assert issues == []
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyLib do
        def debug, do: IO.inspect(:test)
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = IoInspectInProduction.run(source)

      assert length(issues) >= 1
      issue = List.first(issues)
      assert issue.message =~ "IO.inspect"
      assert issue.message =~ "Logger"
    end
  end
end
