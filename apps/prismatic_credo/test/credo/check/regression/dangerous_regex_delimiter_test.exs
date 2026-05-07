defmodule Credo.Check.Regression.DangerousRegexDelimiterTest do
  use Credo.Test.Case

  alias Credo.Check.Regression.DangerousRegexDelimiter

  describe "empty regex detection" do
    test "flags ~r//" do
      """
      defmodule MyModule do
        @pattern ~r//
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> assert_issue(fn issue ->
        assert issue.message =~ "Empty regex pattern"
      end)
    end

    test "flags ~r{}" do
      """
      defmodule MyModule do
        @pattern ~r{}
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> assert_issue(fn issue ->
        assert issue.message =~ "Empty regex pattern"
      end)
    end

    test "flags ~r||" do
      """
      defmodule MyModule do
        @pattern ~r||
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> assert_issue(fn issue ->
        assert issue.message =~ "Empty regex pattern"
      end)
    end

    test "flags ~r()" do
      """
      defmodule MyModule do
        @pattern ~r()
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> assert_issue(fn issue ->
        assert issue.message =~ "Empty regex pattern"
      end)
    end

    # REGRESSION: prior implementation matched ANY opener char followed by ANY
    # closer char, producing false positives on `~r{/(api)}` because `/` was in
    # both opener and closer character classes. This test pins the fix.
    test "does NOT flag ~r{/path}i (false positive regression)" do
      """
      defmodule MyModule do
        def check(url), do: Regex.match?(~r{/(api|docs)}i, url)
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> refute_issues_for(:empty_regex)
    end

    test "does NOT flag ~r{[a-z]+}u" do
      """
      defmodule MyModule do
        @pattern ~r{[a-z]+}u
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> refute_issues_for(:empty_regex)
    end

    test "does NOT flag ~r/word/" do
      """
      defmodule MyModule do
        @pattern ~r/word/
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> refute_issues_for(:empty_regex)
    end
  end

  describe "slash-delimiter conflict detection" do
    test "flags ~r/foo\\/bar/" do
      ~S"""
      defmodule MyModule do
        @pattern ~r/foo\/bar/
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> assert_issue(fn issue ->
        assert issue.message =~ "delimiter with slashes"
      end)
    end

    test "does NOT flag ~r/word/ without slash in body" do
      """
      defmodule MyModule do
        @pattern ~r/word/
      end
      """
      |> to_source_file()
      |> run_check(DangerousRegexDelimiter)
      |> refute_issues_for(:slash_conflict)
    end
  end

  # Helper: filter out non-empty-regex issues so we only check the specific class.
  defp refute_issues_for(check_result, class) do
    case check_result do
      [] ->
        :ok

      issues when is_list(issues) ->
        relevant =
          Enum.filter(issues, fn issue ->
            case class do
              :empty_regex -> issue.message =~ "Empty regex pattern"
              :slash_conflict -> issue.message =~ "delimiter with slashes"
            end
          end)

        if relevant == [] do
          :ok
        else
          flunk("Expected no #{class} issues, got: #{inspect(relevant)}")
        end
    end
  end
end
