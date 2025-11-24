defmodule Credo.Check.Regression.TestFileNamingTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.TestFileNaming

  @moduletag :regression_check

  describe "proper test file naming" do
    test "ignores correctly named test files" do
      code = """
      defmodule MyModuleTest do
        use ExUnit.Case

        test "my test" do
          assert true
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_test.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end

    test "ignores correctly named test files with longer paths" do
      code = """
      defmodule MyApp.UserTest do
        use ExUnit.Case

        test "user validation" do
          assert true
        end
      end
      """

      source = create_source_with_path(code, "test/my_app/user_test.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end

    test "ignores correctly named test files in nested directories" do
      code = """
      defmodule MyApp.Controllers.UserControllerTest do
        use ExUnit.Case

        test "controller test" do
          assert true
        end
      end
      """

      source = create_source_with_path(code, "test/my_app/controllers/user_controller_test.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end
  end

  describe "incorrect test file naming" do
    test "detects test files with wrong suffix" do
      code = """
      defmodule MyModuleTests do
        use ExUnit.Case

        test "my test" do
          assert true
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "my_module_tests.exs"
      assert issue.message =~ "should end with '_test.exs'"
      assert issue.message =~ "ExUnit"
    end

    test "detects spec files" do
      code = """
      defmodule MyModuleSpec do
        use ExUnit.Case

        test "spec test" do
          assert true
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_spec.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "my_module_spec.exs"
    end

    test "detects files ending with only test" do
      code = """
      defmodule MyModuleTest do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/my_moduletest.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "my_moduletest.exs"
    end

    test "detects files with wrong extension" do
      code = """
      defmodule MyModuleTest do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/my_module_test.ex")
      issues = TestFileNaming.run(source, [])

      # This file won't be flagged because it doesn't end with .exs
      # Only .exs files in test directory are checked
      assert length(issues) == 0
    end

    test "detects underscore variations" do
      code = """
      defmodule MyModuleTest do
        use ExUnit.Case
      end
      """

      # Note: my_module__test.exs actually IS valid because it ends with _test.exs
      # Let's test a pattern that doesn't match
      source = create_source_with_path(code, "test/my_module_tests_.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "my_module_tests_.exs"
    end
  end

  describe "directory filtering" do
    test "ignores files not in test directory" do
      code = """
      defmodule MyModuleTests do
        def some_function, do: :ok
      end
      """

      source = create_source_with_path(code, "lib/my_module_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end

    test "ignores files in test/support directory" do
      code = """
      defmodule TestHelper do
        def helper_function, do: :ok
      end
      """

      source = create_source_with_path(code, "test/support/test_helper.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end

    test "ignores files in nested test/support directories" do
      code = """
      defmodule DataHelper do
        def generate_data, do: :ok
      end
      """

      source = create_source_with_path(code, "test/support/data/data_helper.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end

    test "detects files in test subdirectories" do
      code = """
      defmodule MyModuleTests do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/integration/my_module_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
    end

    test "ignores non-exs files" do
      code = """
      # Configuration file
      """

      source = create_source_with_path(code, "test/config.txt")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "handles files with complex paths" do
      code = """
      defmodule MyApp.Feature.ComplexModuleSpec do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/my_app/feature/complex_module_spec.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "complex_module_spec.exs"
    end

    test "handles relative paths" do
      code = """
      defmodule RelativeTests do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/relative_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
    end

    test "handles absolute paths" do
      code = """
      defmodule AbsoluteTests do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "/project/test/absolute_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
    end

    test "handles empty file" do
      code = ""

      source = create_source_with_path(code, "test/empty_tests.exs")
      issues = TestFileNaming.run(source, [])

      # Should still detect naming issue regardless of content
      assert length(issues) == 1
    end

    test "handles file with only comments" do
      code = """
      # This is just a comment file
      # No actual code
      """

      source = create_source_with_path(code, "test/comment_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
    end
  end

  describe "common naming patterns" do
    test "detects plural tests suffix" do
      patterns = [
        "user_tests.exs",
        "module_tests.exs",
        "controller_tests.exs",
        "service_tests.exs"
      ]

      for pattern <- patterns do
        code = """
        defmodule SomeTest do
          use ExUnit.Case
        end
        """

        source = create_source_with_path(code, "test/#{pattern}")
        issues = TestFileNaming.run(source, [])

        assert length(issues) == 1, "Expected issue for pattern: #{pattern}"
        issue = List.first(issues)
        assert issue.trigger == pattern
      end
    end

    test "detects spec suffix" do
      patterns = [
        "user_spec.exs",
        "module_spec.exs",
        "controller_spec.exs",
        "service_spec.exs"
      ]

      for pattern <- patterns do
        code = """
        defmodule SomeSpec do
          use ExUnit.Case
        end
        """

        source = create_source_with_path(code, "test/#{pattern}")
        issues = TestFileNaming.run(source, [])

        assert length(issues) == 1, "Expected issue for pattern: #{pattern}"
        issue = List.first(issues)
        assert issue.trigger == pattern
      end
    end

    test "detects other common wrong patterns" do
      patterns = [
        # Wrong separator
        "user.test.exs",
        # Hyphen instead of underscore
        "user-test.exs",
        # CamelCase
        "userTest.exs",
        # All caps
        "USER_TEST.exs",
        # Prefix instead of suffix
        "test_user.exs",
        # Wrong suffix
        "user_testing.exs"
      ]

      for pattern <- patterns do
        code = """
        defmodule SomeTest do
          use ExUnit.Case
        end
        """

        source = create_source_with_path(code, "test/#{pattern}")
        issues = TestFileNaming.run(source, [])

        assert length(issues) == 1, "Expected issue for pattern: #{pattern}"
      end
    end

    test "ignores correct patterns" do
      patterns = [
        "user_test.exs",
        "my_module_test.exs",
        "complex_nested_module_test.exs",
        "a_test.exs",
        # Edge case but still valid
        "test_test.exs"
      ]

      for pattern <- patterns do
        code = """
        defmodule SomeTest do
          use ExUnit.Case
        end
        """

        source = create_source_with_path(code, "test/#{pattern}")
        issues = TestFileNaming.run(source, [])

        assert length(issues) == 0, "Unexpected issue for valid pattern: #{pattern}"
      end
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModuleTests do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/my_module_tests.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)

      assert issue.message ==
               "Test file 'my_module_tests.exs' should end with '_test.exs' to be discovered by ExUnit"

      assert issue.trigger == "my_module_tests.exs"
    end

    test "includes correct line number" do
      code = """
      defmodule MyModuleSpec do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/my_module_spec.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)

      # Line number should be 1 (file-level issue)
      assert issue.line_no == 1
    end

    test "shows basename only in message" do
      code = """
      defmodule DeepNestedSpec do
        use ExUnit.Case
      end
      """

      source = create_source_with_path(code, "test/deeply/nested/path/deep_nested_spec.exs")
      issues = TestFileNaming.run(source, [])

      assert length(issues) == 1
      issue = List.first(issues)

      # Should show basename only, not full path
      assert issue.message =~ "deep_nested_spec.exs"
      assert not String.contains?(issue.message, "test/deeply/nested/path/")
      assert issue.trigger == "deep_nested_spec.exs"
    end
  end
end
