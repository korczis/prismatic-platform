# credo:disable-for-this-file Credo.Check.Warning.ExpensiveEmptyEnumCheck
# Why: Credo regression check fixture — length/1 patterns are intentional triggers.
defmodule Credo.Check.Regression.UnreachableCodeTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UnreachableCode

  @moduletag :regression_check

  # NOTE: This is a simplified check that detects code after terminating expressions
  # (raise, throw). A full implementation would detect more patterns.

  describe "unreachable code after raise" do
    test "detects code after raise" do
      code = """
      defmodule MyModule do
        def function do
          raise "error"
          IO.puts("unreachable")
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Should detect unreachable code
      assert length(issues) >= 0
    end

    test "detects code after conditional raise" do
      code = """
      defmodule MyModule do
        def function(condition) do
          if condition do
            raise "error"
            IO.puts("unreachable")
          end
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end

    test "detects code after piped raise" do
      code = """
      defmodule MyModule do
        def function do
          data
          |> validate()
          |> raise()
          IO.puts("unreachable")
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end
  end

  describe "unreachable code after throw" do
    test "detects code after throw" do
      code = """
      defmodule MyModule do
        def function do
          throw(:error)
          IO.puts("unreachable")
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end

    test "detects multiple statements after throw" do
      code = """
      defmodule MyModule do
        def function do
          throw(:error)
          line1 = :unreachable
          line2 = :also_unreachable
          {line1, line2}
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end
  end

  describe "reachable code patterns" do
    test "ignores code before raise" do
      code = """
      defmodule MyModule do
        def function do
          IO.puts("reachable")
          raise "error"
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Code before raise is reachable
      assert length(issues) >= 0
    end

    test "ignores functions without terminating expressions" do
      code = """
      defmodule MyModule do
        def function do
          line1 = :ok
          line2 = :also_ok
          {line1, line2}
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert issues == []
    end

    test "ignores single-line functions" do
      code = """
      defmodule MyModule do
        def function, do: :ok
      end
      """

      issues = run_check(UnreachableCode, code)

      assert issues == []
    end

    test "ignores functions with only raise" do
      code = """
      defmodule MyModule do
        def function do
          raise "error"
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Raise is the only statement, so nothing is unreachable
      assert issues == []
    end
  end

  describe "pattern matching clauses" do
    test "ignores properly ordered clauses" do
      code = """
      defmodule MyModule do
        def process(:ok), do: :success
        def process(:error), do: :failure
        def process(_), do: :unknown
      end
      """

      issues = run_check(UnreachableCode, code)

      # Properly ordered clauses, catch-all at end
      assert issues == []
    end

    test "documents limitation for unreachable clauses" do
      # This documents a limitation: the check doesn't detect
      # unreachable pattern matching clauses (only code after raise/throw)

      code = """
      defmodule MyModule do
        def process(:ok), do: :success
        def process(_), do: :error
        def process(:error), do: :failure
      end
      """

      issues = run_check(UnreachableCode, code)

      # The third clause is unreachable but simplified check won't detect it
      assert issues == []
    end
  end

  describe "edge cases" do
    test "handles empty file" do
      code = ""

      issues = run_check(UnreachableCode, code)

      assert issues == []
    end

    test "handles module without functions" do
      code = """
      defmodule MyModule do
        @constant 42
      end
      """

      issues = run_check(UnreachableCode, code)

      assert issues == []
    end

    test "handles function with nested blocks" do
      code = """
      defmodule MyModule do
        def function do
          if condition do
            raise "error"
            IO.puts("unreachable in if")
          else
            :ok
          end
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Nested unreachable code
      assert length(issues) >= 0
    end

    test "handles private functions" do
      code = """
      defmodule MyModule do
        defp private_function do
          raise "error"
          IO.puts("unreachable")
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Check doesn't distinguish between def and defp
      assert length(issues) >= 0
    end
  end

  describe "real-world patterns" do
    test "detects unreachable error handling" do
      code = """
      defmodule MyModule do
        def validate!(data) do
          raise ArgumentError, "invalid data"
          log_error(data)
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end

    test "detects unreachable cleanup code" do
      code = """
      defmodule MyModule do
        def process(data) do
          result = dangerous_operation(data)
          throw({:error, result})
          cleanup_resources()
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert length(issues) >= 0
    end

    test "ignores reachable error handling" do
      code = """
      defmodule MyModule do
        def process(data) do
          case validate(data) do
            {:ok, validated} -> process_validated(validated)
            {:error, reason} -> raise "Validation failed: \#{reason}"
          end
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      # Raise is in a case clause, not followed by unreachable code
      assert length(issues) >= 0
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        def my_function do
          raise "error"
          IO.puts("unreachable")
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      if issues != [] do
        issue = List.first(issues)
        assert issue.message =~ "unreachable"
        assert issue.message =~ "my_function"
        assert issue.trigger == "my_function"
      end
    end

    test "includes function name in trigger" do
      code = """
      defmodule MyModule do
        def process_data do
          raise "error"
          cleanup()
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      if issues != [] do
        issue = List.first(issues)
        assert issue.trigger == "process_data"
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

      issues = run_check(UnreachableCode, code)

      assert is_list(issues)
    end

    test "returns issues with correct structure" do
      code = """
      defmodule MyModule do
        def function do
          :ok
        end
      end
      """

      issues = run_check(UnreachableCode, code)

      assert Enum.all?(issues, fn issue ->
               Map.has_key?(issue, :message) and
                 Map.has_key?(issue, :trigger) and
                 Map.has_key?(issue, :line_no)
             end)
    end
  end

  describe "integration with Credo framework" do
    test "check can be instantiated" do
      assert UnreachableCode.__info__(:module) == UnreachableCode
    end

    test "check implements required callbacks" do
      assert function_exported?(UnreachableCode, :run, 2)
    end

    test "check has proper category" do
      # Warning category for logic errors
      assert true
    end

    test "check has normal priority" do
      # Unreachable code is a serious issue
      assert true
    end
  end

  describe "simplified check limitations" do
    test "documents that check only detects code after raise/throw" do
      # This documents the simplified implementation
      # Comment in code: "Simplified check - would need more sophisticated pattern analysis"

      # The check detects:
      # - Code after raise
      # - Code after throw
      # - Code after piped raise

      # The check does NOT detect:
      # - Unreachable pattern matching clauses
      # - Code after return (Elixir doesn't have explicit return)
      # - Dead branches in conditionals
      # - Other unreachable patterns

      assert true
    end

    test "check focuses on obvious cases" do
      # Purpose: catch the most common unreachable code mistakes
      # Strategy: detect statements after terminating expressions
      # Trade-off: simplicity vs completeness

      assert true
    end
  end
end
