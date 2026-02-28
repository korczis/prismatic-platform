defmodule Credo.Check.Regression.MissingErrorHandlingTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.MissingErrorHandling

  @moduletag :regression_check

  describe "silent error swallowing detection" do
    test "detects silent rescue clause" do
      code = """
      defmodule MyModule do
        def risky_operation do
          try do
            dangerous_call()
          rescue
            _ -> nil
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 1
    end

    test "detects silent rescue with pattern matching" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            error -> :silent_handling
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 1
    end

    test "detects multiple silent rescue patterns" do
      code = """
      defmodule MyModule do
        def operation1 do
          try do
            risky_call()
          rescue
            ArgumentError -> :default
            RuntimeError -> :other_default
          end
        end

        def operation2 do
          try do
            other_risky_call()
          rescue
            _ -> nil
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 2
    end
  end

  describe "proper error handling detection" do
    test "ignores rescue with Logger calls" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            error ->
              Logger.error("Operation failed: \#{inspect(error)}")
              {:error, :operation_failed}
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert issues == []
    end

    test "ignores rescue with reraise" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            error ->
              cleanup_resources()
              reraise error, __STACKTRACE__
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert issues == []
    end

    test "ignores rescue with various Logger methods" do
      patterns = [
        "Logger.debug(\"Debug: \#{error}\")",
        "Logger.info(\"Info: \#{error}\")",
        "Logger.warn(\"Warning: \#{error}\")",
        "Logger.error(\"Error: \#{error}\")"
      ]

      for pattern <- patterns do
        code = """
        defmodule MyModule do
          def operation do
            try do
              risky_call()
            rescue
              error ->
                #{pattern}
                :handled
            end
          end
        end
        """

        issues = run_check(MissingErrorHandling, code)

        assert issues == [], "Expected no issues for pattern: #{pattern}"
      end
    end
  end

  describe "mixed scenarios" do
    test "detects some silent while ignoring proper handling" do
      code = """
      defmodule MyModule do
        def good_operation do
          try do
            risky_call()
          rescue
            error ->
              Logger.error("Handled: \#{inspect(error)}")
              :handled
          end
        end

        def bad_operation do
          try do
            other_risky_call()
          rescue
            _ -> :silent_bad
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 1
    end

    test "handles nested try/rescue blocks" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            try do
              inner_risky_call()
            rescue
              _ -> :silent_inner
            end
          rescue
            error ->
              Logger.error("Outer error: \#{inspect(error)}")
              :handled_outer
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 1
    end
  end

  describe "edge cases" do
    test "ignores try blocks without rescue" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          after
            cleanup()
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert issues == []
    end

    test "ignores modules without try/rescue" do
      code = """
      defmodule MyModule do
        def safe_operation do
          normal_call()
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert issues == []
    end

    test "handles try/rescue/after combinations" do
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            error ->
              Logger.error("Error: \#{inspect(error)}")
              :error
          after
            cleanup()
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert issues == []
    end
  end

  describe "disabled check behavior" do
    test "check is currently disabled" do
      code = """
      defmodule MyModule do
        def terrible_error_handling do
          try do
            very_risky_call()
          rescue
            _ -> :completely_silent
          end
        end

        def another_bad_one do
          try do
            another_risky_call()
          rescue
            error -> :also_silent
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 2
    end

    test "check correctly identifies silent vs proper handling" do
      # Should detect: Silent rescue
      code_with_issue = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            _ -> nil
          end
        end
      end
      """

      # Should not detect: Proper logging
      code_without_issue = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            error ->
              Logger.error("Error: \#{inspect(error)}")
              {:error, :failed}
          end
        end
      end
      """

      issues1 = run_check(MissingErrorHandling, code_with_issue)
      issues2 = run_check(MissingErrorHandling, code_without_issue)

      assert length(issues1) >= 1
      assert issues2 == []
    end
  end

  describe "message quality" do
    test "provides helpful error message when check is enabled" do
      # Test the expected message format when check is re-enabled
      code = """
      defmodule MyModule do
        def operation do
          try do
            risky_call()
          rescue
            _ -> :silent
          end
        end
      end
      """

      issues = run_check(MissingErrorHandling, code)

      assert length(issues) == 1
      assert hd(issues).message =~ "rescue clause should log errors"
    end
  end
end
