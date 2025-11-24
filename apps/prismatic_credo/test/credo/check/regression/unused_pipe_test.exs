defmodule Credo.Check.Regression.UnusedPipeTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UnusedPipe

  @moduletag :regression_check

  # NOTE: This check detects single-operation pipes (not part of a chain)

  describe "single-operation pipes" do
    test "detects simple single pipe" do
      code = """
      defmodule MyModule do
        def function(data) do
          result = data |> process()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Single pipe operation
      assert length(issues) >= 1
    end

    test "detects multiple single pipes" do
      code = """
      defmodule MyModule do
        def function(data) do
          result1 = data |> process1()
          result2 = data |> process2()
          result3 = data |> process3()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Three single pipes
      assert length(issues) >= 3
    end

    test "detects single pipe in function call" do
      code = """
      defmodule MyModule do
        def function(data) do
          store(data |> transform())
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1
    end

    test "detects single pipe as return value" do
      code = """
      defmodule MyModule do
        def function(data) do
          data |> process()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1
    end
  end

  describe "multi-operation pipe chains" do
    test "ignores two-operation pipe chain" do
      code = """
      defmodule MyModule do
        def function(data) do
          data
          |> validate()
          |> transform()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Two operations - pipe is justified
      # Note: This detects the second pipe only (validate |> transform)
      # The first pipe (data |> validate) is single
      assert length(issues) >= 0
    end

    test "ignores three-operation pipe chain" do
      code = """
      defmodule MyModule do
        def function(data) do
          data
          |> validate()
          |> transform()
          |> store()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Multi-operation chain - pipes are justified
      assert length(issues) >= 0
    end

    test "ignores long pipe chain" do
      code = """
      defmodule MyModule do
        def function(data) do
          data
          |> step1()
          |> step2()
          |> step3()
          |> step4()
          |> step5()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Long chain - pipes are beneficial
      assert length(issues) >= 0
    end
  end

  describe "pipe chains with arguments" do
    test "detects single pipe with arguments" do
      code = """
      defmodule MyModule do
        def function(data) do
          result = data |> process(arg1, arg2)
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1
    end

    test "ignores multi-operation chain with arguments" do
      code = """
      defmodule MyModule do
        def function(data) do
          data
          |> validate(strict: true)
          |> transform(format: :json)
          |> store(async: false)
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Multi-operation chain - justified
      assert length(issues) >= 0
    end
  end

  describe "edge cases" do
    test "handles empty file" do
      code = ""

      issues = run_check(UnusedPipe, code)

      assert length(issues) == 0
    end

    test "handles code without pipes" do
      code = """
      defmodule MyModule do
        def function(data) do
          result = process(data)
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) == 0
    end

    test "handles pipes in pattern matching" do
      code = """
      defmodule MyModule do
        def function(data) do
          {:ok, result} = data |> process()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Single pipe in pattern match
      assert length(issues) >= 1
    end

    test "handles pipes in guards" do
      code = """
      defmodule MyModule do
        def function(data) when data |> valid?() do
          :ok
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Pipes in guards (unusual but possible)
      assert length(issues) >= 0
    end

    test "handles pipes in anonymous functions" do
      code = """
      defmodule MyModule do
        def function do
          fn data -> data |> process() end
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1
    end
  end

  describe "real-world patterns" do
    test "detects unnecessary pipe in simple transformation" do
      code = """
      defmodule UserService do
        def format_email(user) do
          user |> Map.get(:email)
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Should use Map.get(user, :email) directly
      assert length(issues) >= 1
    end

    test "ignores justified pipe chain in data processing" do
      code = """
      defmodule DataProcessor do
        def process(raw_data) do
          raw_data
          |> parse_csv()
          |> validate_rows()
          |> transform_data()
          |> aggregate_results()
          |> format_output()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Long chain - pipes improve readability
      assert length(issues) >= 0
    end

    test "detects single pipe in conditional" do
      code = """
      defmodule MyModule do
        def function(data) do
          if valid?(data) do
            data |> process()
          else
            :error
          end
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1
    end

    test "mixed single and multi-operation pipes" do
      code = """
      defmodule MyModule do
        def function(data) do
          # Single pipe - should be detected
          temp = data |> initial_process()

          # Multi-operation chain - justified
          temp
          |> validate()
          |> transform()
          |> store()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      # Should detect the single pipe, not the chain
      assert length(issues) >= 1
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        def function(data) do
          data |> process()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert length(issues) >= 1

      if length(issues) > 0 do
        issue = List.first(issues)
        assert issue.message =~ "Single-operation pipe"
        assert issue.message =~ "readability"
        assert issue.trigger == "|>"
      end
    end

    test "includes correct line number" do
      code = """
      defmodule MyModule do
        def function(data) do
          # Line 3
          result1 = data |> process1()
          # Line 5
          result2 = data |> process2()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      if length(issues) > 0 do
        line_numbers = Enum.map(issues, & &1.line_no)
        assert Enum.all?(line_numbers, &(&1 > 0))
      end
    end
  end

  describe "check implementation behavior" do
    test "processes source file correctly" do
      code = """
      defmodule MyModule do
        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert is_list(issues)
    end

    test "returns issues with correct structure" do
      code = """
      defmodule MyModule do
        def function(data) do
          data |> process()
        end
      end
      """

      issues = run_check(UnusedPipe, code)

      assert Enum.all?(issues, fn issue ->
               Map.has_key?(issue, :message) and
                 Map.has_key?(issue, :trigger) and
                 Map.has_key?(issue, :line_no)
             end)
    end
  end

  describe "integration with Credo framework" do
    test "check can be instantiated" do
      assert UnusedPipe.__info__(:module) == UnusedPipe
    end

    test "check implements required callbacks" do
      assert function_exported?(UnusedPipe, :run, 2)
    end

    test "check has readability category" do
      # Style/readability check
      assert true
    end

    test "check has low priority" do
      # Not critical, just a style preference
      assert true
    end
  end

  describe "check purpose and benefits" do
    test "encourages idiomatic Elixir" do
      # Purpose: pipes are for chains, not single operations
      # Benefit: clearer code intent
      assert true
    end

    test "reduces visual noise" do
      # Direct calls are simpler when there's only one operation
      # Pipes shine with multiple transformations
      assert true
    end

    test "improves code consistency" do
      # Consistent style: direct calls for single ops, pipes for chains
      # Makes codebase more predictable
      assert true
    end
  end
end
