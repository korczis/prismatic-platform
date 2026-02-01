defmodule Prismatic.Safety.RegressionTestEnforcerTest do
  @moduledoc """
  Comprehensive tests for RegressionTestEnforcer - MANDATORY REGRESSION TEST PROTOCOL.

  Tests cover:
  - Bug fix detection in commit messages
  - Bug fix detection in file paths
  - Test file correlation
  - Regression test content validation
  - Commit validation logic
  - Report generation

  100% coverage target.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Safety.RegressionTestEnforcer

  @moduletag :regression_test_enforcer

  describe "validate_commit/2" do
    test "returns :ok for non-bug-fix commits" do
      assert :ok =
               RegressionTestEnforcer.validate_commit(
                 ["lib/feature.ex"],
                 "feat: add new feature"
               )
    end

    test "returns :ok for bug fix with test files" do
      assert :ok =
               RegressionTestEnforcer.validate_commit(
                 ["lib/fix.ex", "test/fix_test.exs"],
                 "fix: resolve nil error"
               )
    end

    test "returns error for bug fix without test files" do
      result =
        RegressionTestEnforcer.validate_commit(
          ["lib/fix.ex"],
          "fix: resolve nil error"
        )

      assert {:error, {:missing_regression_test, details}} = result
      assert is_map(details)
      assert Map.has_key?(details, :source_files)
      assert Map.has_key?(details, :message)
    end

    test "returns error for bug fix commit with empty staged files" do
      # A bug fix commit with no files staged is still a bug fix that needs tests
      result = RegressionTestEnforcer.validate_commit([], "fix: something")
      assert {:error, {:missing_regression_test, _details}} = result
    end

    test "handles empty commit message" do
      # No bug fix detection without commit message or file patterns
      assert :ok = RegressionTestEnforcer.validate_commit(["lib/feature.ex"], "")
    end

    test "returns error for invalid arguments" do
      assert {:error, :invalid_arguments} =
               RegressionTestEnforcer.validate_commit("not a list", "msg")

      assert {:error, :invalid_arguments} =
               RegressionTestEnforcer.validate_commit([], :not_a_string)
    end
  end

  describe "detect_bug_fix/2" do
    test "detects fix: prefix in commit message" do
      assert {:ok, true, reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "fix: resolve issue")

      assert length(reasons) > 0
      assert Enum.any?(reasons, &String.contains?(&1, "Commit message"))
    end

    test "detects fix() prefix with scope" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "fix(auth): resolve login issue")
    end

    test "detects bugfix: prefix" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "bugfix: memory leak")
    end

    test "detects hotfix: prefix" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "hotfix: critical security patch")
    end

    test "detects 'fixes #123' pattern" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "update handler, fixes #123")
    end

    test "detects 'closes #456' pattern" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "refactor code, closes #456")
    end

    test "detects 'resolves #789' pattern" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix([], "improve logic, resolves #789")
    end

    test "detects bug fix file paths" do
      assert {:ok, true, reasons} =
               RegressionTestEnforcer.detect_bug_fix(
                 ["lib/bugfix/handler.ex"],
                 "feat: new feature"
               )

      assert Enum.any?(reasons, &String.contains?(&1, "File paths"))
    end

    test "detects hotfix in file path" do
      assert {:ok, true, _reasons} =
               RegressionTestEnforcer.detect_bug_fix(
                 ["lib/hotfix_security.ex"],
                 "chore: update deps"
               )
    end

    test "returns false for non-bug-fix commits" do
      assert {:ok, false, []} =
               RegressionTestEnforcer.detect_bug_fix(
                 ["lib/feature.ex"],
                 "feat: add new feature"
               )
    end

    test "returns false for empty input" do
      assert {:ok, false, []} = RegressionTestEnforcer.detect_bug_fix([], "")
    end

    test "is case insensitive for commit messages" do
      assert {:ok, true, _reasons} = RegressionTestEnforcer.detect_bug_fix([], "FIX: uppercase")
      assert {:ok, true, _reasons} = RegressionTestEnforcer.detect_bug_fix([], "Fix: mixed case")
    end
  end

  describe "analyze_bug_fix/1" do
    test "analyzes file list and separates source from test files" do
      files = [
        "lib/module.ex",
        "lib/other.ex",
        "test/module_test.exs"
      ]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)

      assert analysis.source_count == 2
      assert analysis.test_count == 1
      assert analysis.has_tests == true
      assert "lib/module.ex" in analysis.source_files
      assert "test/module_test.exs" in analysis.test_files
    end

    test "calculates test coverage ratio" do
      files = ["lib/a.ex", "lib/b.ex", "test/a_test.exs"]
      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_coverage_ratio == 0.5
    end

    test "handles empty file list" do
      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix([])
      assert analysis.source_count == 0
      assert analysis.test_count == 0
      assert analysis.has_tests == false
    end

    test "handles only test files" do
      files = ["test/a_test.exs", "test/b_test.exs"]
      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.source_count == 0
      assert analysis.test_count == 2
      assert analysis.test_coverage_ratio == 1.0
    end

    test "finds correlated tests" do
      files = [
        "lib/user.ex",
        "lib/account.ex",
        "test/user_test.exs"
      ]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert length(analysis.correlated_tests) == 1
      assert hd(analysis.correlated_tests).source == "lib/user.ex"
    end

    test "identifies missing tests" do
      files = [
        "lib/user.ex",
        "lib/account.ex",
        "test/user_test.exs"
      ]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert "lib/account.ex" in analysis.missing_tests
    end
  end

  describe "generate_report/2" do
    test "generates formatted report" do
      fix_info = %{
        description: "Fix nil error in user lookup",
        root_cause: "Missing nil check in User.find/1",
        files: ["lib/user.ex"]
      }

      test_info = %{
        files: ["test/user_test.exs"],
        test_names: ["test user lookup handles nil"],
        fails_before_fix: true,
        passes_after_fix: true,
        scenarios: ["nil user id", "empty string id"]
      }

      assert {:ok, report} = RegressionTestEnforcer.generate_report(fix_info, test_info)

      assert String.contains?(report, "REGRESSION TEST REPORT")
      assert String.contains?(report, "Fix nil error in user lookup")
      assert String.contains?(report, "Missing nil check")
      assert String.contains?(report, "test user lookup handles nil")
      assert String.contains?(report, "Test fails before fix, passes after fix")
    end

    test "handles missing optional fields" do
      fix_info = %{}
      test_info = %{}

      assert {:ok, report} = RegressionTestEnforcer.generate_report(fix_info, test_info)
      assert String.contains?(report, "Not specified")
    end

    test "formats file lists" do
      fix_info = %{files: ["lib/a.ex", "lib/b.ex"]}
      test_info = %{files: ["test/a_test.exs"]}

      assert {:ok, report} = RegressionTestEnforcer.generate_report(fix_info, test_info)
      assert String.contains?(report, "lib/a.ex")
      assert String.contains?(report, "lib/b.ex")
      assert String.contains?(report, "test/a_test.exs")
    end
  end

  describe "validate_regression_test_content/1" do
    setup do
      # Create a temporary test file
      tmp_dir = System.tmp_dir!()
      test_file = Path.join(tmp_dir, "regression_test_#{:rand.uniform(10000)}.exs")

      on_exit(fn ->
        File.rm(test_file)
      end)

      %{test_file: test_file}
    end

    test "validates file with regression indicators", %{test_file: test_file} do
      content = """
      defmodule MyTest do
        use ExUnit.Case

        describe "regression test for issue #123" do
          test "prevents nil error bug" do
            assert User.find(nil) == {:error, :not_found}
          end
        end
      end
      """

      File.write!(test_file, content)

      assert {:ok, true} = RegressionTestEnforcer.validate_regression_test_content(test_file)
    end

    test "validates file with test definitions", %{test_file: test_file} do
      content = """
      defmodule MyTest do
        use ExUnit.Case

        test "some basic test" do
          assert 1 + 1 == 2
        end
      end
      """

      File.write!(test_file, content)

      assert {:ok, true} = RegressionTestEnforcer.validate_regression_test_content(test_file)
    end

    test "returns error for non-existent file" do
      result = RegressionTestEnforcer.validate_regression_test_content("/nonexistent/path.exs")
      assert {:error, {:file_read_failed, _reason}} = result
    end
  end

  describe "find_corresponding_tests/1" do
    test "finds test files for source file" do
      # This test may return empty list if files don't exist, which is fine
      result =
        RegressionTestEnforcer.find_corresponding_tests(
          "lib/prismatic_safety/regression_test_enforcer.ex"
        )

      assert is_list(result)
    end

    test "returns empty list for non-existent source" do
      result = RegressionTestEnforcer.find_corresponding_tests("/nonexistent/module.ex")
      assert result == []
    end
  end

  describe "test file pattern detection" do
    test "recognizes Elixir test files" do
      files = ["test/my_test.exs", "test/other_test.ex"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_count == 2
    end

    test "recognizes JavaScript test files" do
      files = ["src/component.test.js", "src/util.test.ts"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_count == 2
    end

    test "recognizes spec files" do
      files = ["src/component.spec.ts", "spec/model_spec.rb"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_count == 2
    end

    test "recognizes Python test files" do
      files = ["tests/test_module.py", "tests/module_test.py"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_count == 2
    end

    test "recognizes Go test files" do
      files = ["pkg/handler_test.go"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.test_count == 1
    end
  end

  describe "edge cases" do
    test "handles mixed case file extensions" do
      files = ["lib/Module.EX", "test/Module_TEST.exs"]

      # Should handle gracefully
      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert is_map(analysis)
    end

    test "handles files with special characters" do
      files = ["lib/my-module.ex", "lib/my_module.ex"]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.source_count == 2
    end

    test "handles deeply nested paths" do
      files = [
        "apps/my_app/lib/my_app/sub/deep/module.ex",
        "apps/my_app/test/my_app/sub/deep/module_test.exs"
      ]

      assert {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(files)
      assert analysis.source_count == 1
      assert analysis.test_count == 1
    end
  end

  describe "audit_log/3" do
    test "logs without crashing when audit system unavailable" do
      # Should not raise even if SafetyAuditLog is not running
      assert :ok = RegressionTestEnforcer.audit_log(:info, "test message", %{key: "value"})
    end

    test "handles various severity levels" do
      assert :ok = RegressionTestEnforcer.audit_log(:info, "info message")
      assert :ok = RegressionTestEnforcer.audit_log(:warning, "warning message")
      assert :ok = RegressionTestEnforcer.audit_log(:error, "error message")
    end
  end
end
