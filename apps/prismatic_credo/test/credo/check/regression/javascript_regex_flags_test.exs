defmodule Credo.Check.Regression.JavascriptRegexFlagsTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.JavascriptRegexFlags

  @moduletag :regression_check

  describe "JavaScript /g flag detection" do
    test "detects /g flag in regex patterns" do
      code = """
      defmodule MyModule do
        def process_markdown(text) do
          String.replace(text, ~r/\\*\\*(.+?)\\*\\*/g, "<strong>\\1</strong>")
        end
      end
      """

      issues = run_check(JavascriptRegexFlags, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "~r/pattern/g"
      assert issue.message =~ "JavaScript '/g' flag detected"
      assert issue.message =~ "String.replace/3 replaces all matches by default"
    end

    test "detects multiple JavaScript flags" do
      code = """
      defmodule MyModule do
        def process_text(input) do
          cleaned = String.replace(input, ~r/[aeiou]/gi, "")
          normalized = String.replace(cleaned, ~r/\\s+/gm, " ")
          cleaned
        end
      end
      """

      issues = run_check(JavascriptRegexFlags, code)
      assert length(issues) == 2

      triggers = Enum.map(issues, & &1.trigger)
      assert "~r/pattern/gi" in triggers
      assert "~r/pattern/gm" in triggers
    end

    test "detects /y flag (sticky)" do
      code = """
      defmodule MyModule do
        def parse(text) do
          Regex.run(~r/\\w+/y, text)
        end
      end
      """

      issues = run_check(JavascriptRegexFlags, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "JavaScript regex flags [y]"
      assert issue.message =~ "don't exist in Elixir"
    end
  end

  describe "valid Elixir flags (no issues)" do
    test "allows valid Elixir flags" do
      code = """
      defmodule MyModule do
        def process(text) do
          case_insensitive = ~r/hello/i
          multiline = ~r/^start/m
          single_line = ~r/a.b/s
          unicode = ~r/café/u
          extended = ~r/a b c/x
          combined = ~r/test/ims
        end
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end

    test "allows regex without flags" do
      code = """
      defmodule MyModule do
        def process(text) do
          String.replace(text, ~r/\\*\\*(.+?)\\*\\*/, "<strong>\\1</strong>")
        end
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end
  end

  describe "excluded files" do
    test "ignores test files" do
      code = """
      defmodule MyModuleTest do
        def test_regex do
          ~r/pattern/g  # This would normally be flagged
        end
      end
      """

      source = create_source_with_path(code, "test/my_module_test.exs")
      issues = JavascriptRegexFlags.run(source)

      assert issues == []
    end

    test "ignores config files" do
      code = """
      config :my_app, :regex, ~r/pattern/g
      """

      source = create_source_with_path(code, "config/config.exs")
      issues = JavascriptRegexFlags.run(source)

      assert issues == []
    end

    test "ignores garden files" do
      code = """
      defmodule GardenModule do
        def legacy_regex, do: ~r/old/g
      end
      """

      source = create_source_with_path(code, "garden/legacy/old.ex")
      issues = JavascriptRegexFlags.run(source)

      assert issues == []
    end

    test "ignores credo itself" do
      code = """
      defmodule Credo.Check.Test do
        def example, do: ~r/bad/g  # Example of what NOT to do
      end
      """

      source = create_source_with_path(code, "apps/prismatic_credo/lib/test.ex")
      issues = JavascriptRegexFlags.run(source)

      assert issues == []
    end
  end

  describe "production code detection" do
    test "detects issues in lib files" do
      code = """
      defmodule PrismaticWeb.ReleaseLive do
        def format_changelog(text) do
          String.replace(text, ~r/\\*\\*(.+?)\\*\\*/g, "<b>\\1</b>")
        end
      end
      """

      source = create_source_with_path(code, "lib/prismatic_web/live/release_live.ex")
      issues = JavascriptRegexFlags.run(source)

      assert length(issues) == 1
    end

    test "detects issues in apps lib files" do
      code = """
      defmodule PrismaticWeb.Components do
        def highlight(text) do
          String.replace(text, ~r/`([^`]+)`/g, "<code>\\1</code>")
        end
      end
      """

      source = create_source_with_path(code, "apps/prismatic_web/lib/components.ex")
      issues = JavascriptRegexFlags.run(source)

      assert length(issues) == 1
    end
  end

  describe "edge cases" do
    test "ignores JavaScript flags in comments" do
      code = """
      defmodule MyModule do
        # Don't use ~r/pattern/g in Elixir - use ~r/pattern/ instead
        def clean_pattern, do: ~r/\\w+/
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end

    test "ignores JavaScript flags in strings" do
      code = ~S"""
      defmodule MyModule do
        def error_message do
          "Invalid regex: ~r/pattern/g is not valid in Elixir"
        end
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end

    test "handles empty flag string" do
      code = """
      defmodule MyModule do
        def simple_regex, do: ~r/pattern/
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end

    test "handles single character valid flags" do
      code = """
      defmodule MyModule do
        def case_insensitive, do: ~r/test/i
        def multiline, do: ~r/^start/m
      end
      """

      refute_issue(JavascriptRegexFlags, code)
    end
  end

  describe "message quality" do
    test "provides specific guidance for /g flag" do
      code = """
      defmodule MyModule do
        def replace_all(text) do
          String.replace(text, ~r/old/g, "new")
        end
      end
      """

      [issue] = run_check(JavascriptRegexFlags, code)

      assert issue.message =~ "Remove '/g'"
      assert issue.message =~ "String.replace/3 replaces all matches by default"
    end

    test "provides general guidance for other JavaScript flags" do
      code = """
      defmodule MyModule do
        def sticky_match(text) do
          Regex.run(~r/\\w+/y, text)
        end
      end
      """

      [issue] = run_check(JavascriptRegexFlags, code)

      assert issue.message =~ "JavaScript regex flags [y]"
      assert issue.message =~ "don't exist in Elixir"
      assert issue.message =~ "Regex.CompileError"
    end
  end

  describe "line number accuracy" do
    test "reports correct line number for violations" do
      code = """
      defmodule MyModule do
        def first_function do
          :ok
        end

        def problematic_function do
          String.replace("test", ~r/pattern/g, "replacement")
        end
      end
      """

      assert_issue_at_line(JavascriptRegexFlags, code, 7)
    end
  end
end
