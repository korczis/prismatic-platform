defmodule Credo.Check.Regression.ProcessSleepInLibTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.ProcessSleepInLib

  @moduletag :regression_check

  describe "Process.sleep/1 detection" do
    test "detects Process.sleep in lib/ directory" do
      code = """
      defmodule MyLib do
        def retry do
          Process.sleep(1000)
          retry_operation()
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == "Process.sleep"
      assert List.first(issues).message =~ "blocks processes"
    end

    test "detects :timer.sleep in lib/ directory" do
      code = """
      defmodule MyLib do
        def wait do
          receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
      after
      500 -> :ok
      end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == ":timer.sleep"
    end

    test "detects multiple sleep calls" do
      code = """
      defmodule MyLib do
        def retry do
          Process.sleep(100)
          receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
      after
      200 -> :ok
      end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 2
    end
  end

  describe "allowed locations" do
    test "allows Process.sleep in test files when configured" do
      code = """
      defmodule MyTest do
        test "async operation" do
          start_operation()
          Process.sleep(100)
          assert completed?()
        end
      end
      """

      source = create_source_with_path(code, "test/my_test.exs")
      issues = ProcessSleepInLib.run(source, allow_in_tests: true)

      assert length(issues) == 0
    end

    test "detects Process.sleep in test files when not allowed" do
      code = """
      defmodule MyTest do
        test "operation" do
          Process.sleep(100)
        end
      end
      """

      source = create_source_with_path(code, "test/my_test.exs")
      issues = ProcessSleepInLib.run(source, allow_in_tests: false)

      assert length(issues) == 1
    end

    test "ignores non-lib files by default" do
      code = """
      defmodule MyConfig do
        def wait, do: Process.sleep(100)
      end
      """

      source = create_source_with_path(code, "config/config.exs")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "ignores sleep in comments" do
      code = """
      defmodule MyLib do
        # Don't use Process.sleep(1000) here
        def proper_way do
          Process.send_after(self(), :retry, 1000)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 0
    end

    test "ignores sleep in strings" do
      code = ~S"""
      defmodule MyLib do
        def example do
          Logger.info("Avoid Process.sleep(1000)")
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 0
    end

    test "detects sleep in nested modules" do
      code = """
      defmodule MyLib do
        defmodule Nested do
          def wait, do: Process.sleep(100)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = ProcessSleepInLib.run(source)

      assert length(issues) == 1
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyLib do
        def wait, do: Process.sleep(1000)
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      [issue] = ProcessSleepInLib.run(source)

      assert issue.message =~ "blocks processes"
      assert issue.message =~ "Process.send_after"
    end
  end
end
