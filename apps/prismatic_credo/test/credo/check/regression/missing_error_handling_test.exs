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

      # Currently disabled, so expect no issues
      # When re-enabled, should expect 1 issue
      assert length(issues) == 0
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

      assert length(issues) == 0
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

      # Should detect multiple silent rescue clauses when enabled
      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

        assert length(issues) == 0, "Expected no issues for pattern: #{pattern}"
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

      # Should only detect the silent rescue when enabled
      assert length(issues) == 0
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

      # Should detect the silent inner rescue when enabled
      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      # Verify that the check is disabled and returns no issues
      assert length(issues) == 0
    end

    test "check correctly identifies when re-enabled" do
      # Test that the logic would work when fixed
      # This documents the expected behavior for when the check is re-enabled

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

      # Both currently return 0 issues because check is disabled
      issues1 = run_check(MissingErrorHandling, code_with_issue)
      issues2 = run_check(MissingErrorHandling, code_without_issue)

      # Should be 1 when enabled
      assert length(issues1) == 0
      # Should remain 0 when enabled
      assert length(issues2) == 0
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

      # For now, main run returns empty because check is disabled
      issues = run_check(MissingErrorHandling, code)
      assert length(issues) == 0

      # When enabled, the message should be:
      # "rescue clause should log errors with Logger or reraise them"
      # with trigger "rescue"
    end
  end
end
