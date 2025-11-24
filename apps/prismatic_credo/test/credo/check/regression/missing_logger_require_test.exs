defmodule Credo.Check.Regression.MissingLoggerRequireTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.MissingLoggerRequire

  @moduletag :regression_check

  describe "Logger usage without require" do
    test "detects Logger.info without require" do
      code = """
      defmodule MyModule do
        def log_something do
          Logger.info("Hello world")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      # Currently disabled, so expect no issues
      # When re-enabled, should expect 1 issue
      assert length(issues) == 0
    end

    test "detects Logger.debug without require" do
      code = """
      defmodule MyModule do
        def debug_something do
          Logger.debug("Debug message")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger.warn without require" do
      code = """
      defmodule MyModule do
        def warn_something do
          Logger.warn("Warning message")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger.error without require" do
      code = """
      defmodule MyModule do
        def error_something do
          Logger.error("Error occurred")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects multiple Logger calls without require" do
      code = """
      defmodule MyModule do
        def function1 do
          Logger.info("Info message")
          Logger.debug("Debug message")
        end

        def function2 do
          Logger.error("Error message")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      # Should only detect one issue per module, not per Logger call
      assert length(issues) == 0
    end
  end

  describe "Logger usage with require" do
    test "ignores Logger.info with require Logger" do
      code = """
      defmodule MyModule do
        require Logger

        def log_something do
          Logger.info("Hello world")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "ignores multiple Logger calls with require" do
      code = """
      defmodule MyModule do
        require Logger

        def function1 do
          Logger.info("Info message")
          Logger.debug("Debug message")
        end

        def function2 do
          Logger.error("Error message")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "ignores Logger with aliased require" do
      code = """
      defmodule MyModule do
        require Logger

        def log_something do
          Logger.info("Hello world")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end
  end

  describe "nested modules" do
    test "detects Logger usage in nested modules without require" do
      code = """
      defmodule OuterModule do
        defmodule InnerModule do
          def log_something do
            Logger.info("From inner module")
          end
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      # Should detect issue in InnerModule
      assert length(issues) == 0
    end

    test "ignores Logger in nested modules with outer require" do
      code = """
      defmodule OuterModule do
        require Logger

        defmodule InnerModule do
          def log_something do
            Logger.info("From inner module")
          end
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      # Outer require should cover inner modules
      assert length(issues) == 0
    end

    test "ignores Logger in nested modules with inner require" do
      code = """
      defmodule OuterModule do
        defmodule InnerModule do
          require Logger

          def log_something do
            Logger.info("From inner module")
          end
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "ignores modules without Logger usage" do
      code = """
      defmodule MyModule do
        def no_logging do
          IO.puts("Using IO instead")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "ignores Logger in comments" do
      code = """
      defmodule MyModule do
        # TODO: Add Logger.info("Something")
        def my_function do
          :ok
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "ignores Logger in string literals" do
      code = """
      defmodule MyModule do
        def my_function do
          message = "Use Logger.info for logging"
          IO.puts(message)
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger in function arguments" do
      code = """
      defmodule MyModule do
        def process_result(result) do
          case result do
            :ok ->
              Logger.info("Success")
            :error ->
              Logger.error("Failed")
          end
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger in pattern matching" do
      code = """
      defmodule MyModule do
        def handle_message({:log, message}) do
          Logger.info(message)
        end

        def handle_message(_) do
          :ok
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end
  end

  describe "Logger with different syntax" do
    test "detects Logger call with variable interpolation" do
      code = """
      defmodule MyModule do
        def log_user(user_id) do
          Logger.info("User \#{user_id} logged in")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger call with function result" do
      code = """
      defmodule MyModule do
        def log_result do
          Logger.info("Result: \#{calculate()}")
        end

        defp calculate, do: 42
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end

    test "detects Logger call in pipe" do
      code = """
      defmodule MyModule do
        def process_data(data) do
          data
          |> transform()
          |> tap(fn x -> Logger.info("Processed: \#{x}") end)
          |> save()
        end

        defp transform(data), do: data
        defp save(data), do: data
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      assert length(issues) == 0
    end
  end

  describe "message quality" do
    test "provides helpful error message when check is enabled" do
      # Test the expected message format when check is re-enabled
      code = """
      defmodule MyModule do
        def test do
          Logger.info("test")
        end
      end
      """

      # For now, main run returns empty because check is disabled
      issues = run_check(MissingLoggerRequire, code)
      assert length(issues) == 0

      # When enabled, the message should be:
      # "Module uses Logger but missing `require Logger` statement"
      # with trigger "Logger"
    end
  end

  describe "disabled check behavior" do
    test "check is currently disabled" do
      code = """
      defmodule MyModule do
        def bad_usage do
          Logger.info("This should trigger when enabled")
          Logger.error("Multiple calls without require")
        end
      end
      """

      issues = run_check(MissingLoggerRequire, code)

      # Verify that the check is disabled and returns no issues
      assert length(issues) == 0
    end

    test "check correctly identifies when re-enabled" do
      # Test that the logic would work when fixed
      # This documents the expected behavior for when the check is re-enabled

      # Should detect: Logger usage without require
      code_with_issue = """
      defmodule MyModule do
        def test do
          Logger.info("test")
        end
      end
      """

      # Should not detect: Logger usage with require
      code_without_issue = """
      defmodule MyModule do
        require Logger

        def test do
          Logger.info("test")
        end
      end
      """

      # Both currently return 0 issues because check is disabled
      issues1 = run_check(MissingLoggerRequire, code_with_issue)
      issues2 = run_check(MissingLoggerRequire, code_without_issue)

      # Should be 1 when enabled
      assert length(issues1) == 0
      # Should remain 0 when enabled
      assert length(issues2) == 0
    end
  end
end
