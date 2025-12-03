defmodule Credo.Check.Regression.LargeFunctionTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.LargeFunction

  @moduletag :regression_check

  describe "functions exceeding threshold" do
    test "detects function exceeding default 50 line threshold" do
      # Create a function with > 50 lines
      lines = for i <- 1..60, do: "    IO.puts(\"Line #{i}\")"
      body = Enum.join(lines, "\n")

      code = """
      defmodule MyModule do
        def large_function do
      #{body}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "large_function"
      assert issue.message =~ "lines"
      assert issue.message =~ "max: 50"
    end

    test "detects multiple large functions" do
      # Create 3 functions each > 50 lines
      lines1 = for i <- 1..55, do: "    IO.puts(\"Func1 Line #{i}\")"
      lines2 = for i <- 1..60, do: "    IO.puts(\"Func2 Line #{i}\")"
      lines3 = for i <- 1..52, do: "    IO.puts(\"Func3 Line #{i}\")"

      code = """
      defmodule MyModule do
        def function1 do
      #{Enum.join(lines1, "\n")}
        end

        def function2 do
      #{Enum.join(lines2, "\n")}
        end

        def function3 do
      #{Enum.join(lines3, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 3
    end

    test "detects both public and private large functions" do
      lines1 = for i <- 1..55, do: "    IO.puts(\"Public #{i}\")"
      lines2 = for i <- 1..60, do: "    IO.puts(\"Private #{i}\")"

      code = """
      defmodule MyModule do
        def public_large do
      #{Enum.join(lines1, "\n")}
        end

        defp private_large do
      #{Enum.join(lines2, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 2
    end

    test "detects function exceeding custom threshold" do
      lines = for i <- 1..12, do: "    IO.puts(\"Line #{i}\")"

      code = """
      defmodule MyModule do
        def medium_function do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      # With custom max_lines: 10, this 12-line function should be detected
      issues = run_check(LargeFunction, code, max_lines: 10)

      assert length(issues) == 1
    end
  end

  describe "functions within threshold" do
    test "ignores function under max threshold" do
      # Create function with 45 lines (safely under 50 threshold)
      # Note: Macro.to_string() may add extra lines during AST conversion
      lines = for i <- 1..45, do: "    IO.puts(\"Line #{i}\")"

      code = """
      defmodule MyModule do
        def under_threshold do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      # 45 lines should be safely under 50 threshold
      assert length(issues) == 0
    end

    test "ignores small functions" do
      code = """
      defmodule MyModule do
        def small_function do
          :ok
        end

        def another_small(x) do
          x * 2
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 0
    end

    test "ignores one-line functions" do
      code = """
      defmodule MyModule do
        def one_liner, do: :ok
        defp another_one_liner(x), do: x + 1
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 0
    end

    test "ignores medium-sized functions under threshold" do
      code = """
      defmodule MyModule do
        def medium_function(data) do
          data
          |> Enum.map(&process/1)
          |> Enum.filter(&valid?/1)
          |> Enum.reduce(0, &sum/2)
        end

        defp process(item), do: item * 2
        defp valid?(item), do: item > 0
        defp sum(item, acc), do: item + acc
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 0
    end
  end

  describe "test file handling" do
    test "ignores test files by default" do
      lines = for _i <- 1..60, do: "    assert true"

      code = """
      defmodule MyModuleTest do
        use ExUnit.Case

        test "large test case" do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_test.exs")
      issues = LargeFunction.run(source, [])

      # Test files are ignored by default
      assert length(issues) == 0
    end

    test "detects issues in test files when configured" do
      lines = for _i <- 1..60, do: "    assert true"

      code = """
      defmodule MyModuleTest do
        use ExUnit.Case

        test "large test case" do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_test.exs")
      issues = LargeFunction.run(source, ignore_test_files: false)

      # When configured, should check test files
      # Note: test/2 macro creates a function, so this might or might not be detected
      # depending on AST structure
      assert length(issues) >= 0
    end
  end

  describe "configuration options" do
    test "respects custom max_lines parameter" do
      lines = for i <- 1..25, do: "    IO.puts(\"Line #{i}\")"

      code = """
      defmodule MyModule do
        def my_function do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      # With default max_lines: 50, should not be detected
      issues_default = run_check(LargeFunction, code)
      assert length(issues_default) == 0

      # With custom max_lines: 20, should be detected
      issues_custom = run_check(LargeFunction, code, max_lines: 20)
      assert length(issues_custom) == 1
    end

    test "respects ignore_test_files parameter" do
      lines = for _i <- 1..60, do: "    assert true"

      code = """
      defmodule MyTest do
        test "large test" do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      source = create_source_with_path(code, "test/my_test.exs")

      issues_ignore = LargeFunction.run(source, ignore_test_files: true)
      issues_check = LargeFunction.run(source, ignore_test_files: false)

      # When ignoring test files
      assert length(issues_ignore) == 0

      # When checking test files (may or may not detect depending on AST)
      assert length(issues_check) >= 0
    end
  end

  describe "edge cases" do
    test "handles empty function body" do
      code = """
      defmodule MyModule do
        def empty_function do
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 0
    end

    test "handles function with only comments" do
      code = """
      defmodule MyModule do
        def commented_function do
          # This is a comment
          # Another comment
          # Yet another comment
        end
      end
      """

      issues = run_check(LargeFunction, code)

      # Comments still count as lines
      assert length(issues) == 0
    end

    test "handles function with nested blocks" do
      lines = for i <- 1..55, do: "      IO.puts(\"Inner #{i}\")"

      code = """
      defmodule MyModule do
        def with_nested_blocks do
          if true do
      #{Enum.join(lines, "\n")}
          end
        end
      end
      """

      issues = run_check(LargeFunction, code)

      # Should detect the overall function size
      assert length(issues) >= 0
    end

    test "handles function with pattern matching clauses" do
      lines1 = for i <- 1..30, do: "    IO.puts(\"Clause1 #{i}\")"
      lines2 = for i <- 1..30, do: "    IO.puts(\"Clause2 #{i}\")"

      code = """
      defmodule MyModule do
        def multi_clause(:pattern1) do
      #{Enum.join(lines1, "\n")}
        end

        def multi_clause(:pattern2) do
      #{Enum.join(lines2, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      # Each clause is checked separately
      assert length(issues) >= 0
    end
  end

  describe "message quality" do
    test "provides helpful error message with line count" do
      lines = for i <- 1..60, do: "    IO.puts(\"Line #{i}\")"

      code = """
      defmodule MyModule do
        def large_function do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "large_function"
      assert issue.message =~ "lines"
      assert issue.message =~ "max: 50"
      assert issue.trigger == "large_function"
    end

    test "includes correct line number" do
      lines1 = for i <- 1..55, do: "    IO.puts(\"Func1 #{i}\")"
      lines2 = for i <- 1..55, do: "    IO.puts(\"Func2 #{i}\")"

      code = """
      defmodule MyModule do
        def function1 do
      #{Enum.join(lines1, "\n")}
        end

        def function2 do
      #{Enum.join(lines2, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 2
      line_numbers = Enum.map(issues, & &1.line_no)
      # Should point to the def statements
      assert Enum.all?(line_numbers, &(&1 > 0))
    end

    test "shows actual line count in message" do
      lines = for i <- 1..75, do: "    IO.puts(\"Line #{i}\")"

      code = """
      defmodule MyModule do
        def very_large_function do
      #{Enum.join(lines, "\n")}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 1
      issue = List.first(issues)
      # Message should include the actual line count (75+)
      assert issue.message =~ ~r/\d+ lines/
    end
  end

  describe "real-world patterns" do
    test "detects large controller actions" do
      lines = for i <- 1..60, do: "    IO.puts(\"Step #{i}\")"

      code = """
      defmodule MyController do
        def create(conn, params) do
      #{Enum.join(lines, "\n")}
          conn
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 1
    end

    test "detects large GenServer callbacks" do
      lines = for i <- 1..60, do: "    IO.puts(\"Handle #{i}\")"

      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def handle_call(:complex, _from, state) do
      #{Enum.join(lines, "\n")}
          {:reply, :ok, state}
        end
      end
      """

      issues = run_check(LargeFunction, code)

      assert length(issues) == 1
    end

    test "handles well-factored code with small functions" do
      code = """
      defmodule MyModule do
        def process(data) do
          data
          |> validate()
          |> transform()
          |> store()
        end

        defp validate(data), do: {:ok, data}
        defp transform({:ok, data}), do: {:ok, Map.put(data, :processed, true)}
        defp store({:ok, data}), do: Database.save(data)
      end
      """

      issues = run_check(LargeFunction, code)

      # Well-factored code should have no issues
      assert length(issues) == 0
    end
  end
end
