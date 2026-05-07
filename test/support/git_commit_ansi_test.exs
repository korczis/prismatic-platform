defmodule GitCommitAnsiTest do
  @moduledoc """
  Regression tests for ANSI contamination in Git commits.

  This test suite ensures that Git commit messages remain free of ANSI
  escape sequences that can contaminate version history and break tooling.
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureIO

  @ansi_pattern ~r/\x1B\[[0-9;]*[mGKH]|\x1B\[38;2;248;248;242m|\x1B\[0m/

  describe "Git commit ANSI contamination prevention" do
    test "recent commits do not contain ANSI escape sequences" do
      # Check last 50 commits for ANSI contamination
      {output, 0} = System.cmd("git", ["log", "--format=%s", "-50"])

      contaminated_messages =
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.match?(&1, @ansi_pattern))

      assert contaminated_messages == [],
             """
             Found ANSI contamination in commit messages:
             #{Enum.join(contaminated_messages, "\n")}

             Git commit messages must be plain text without terminal formatting.
             """
    end

    test "pre-commit hook blocks ANSI contamination" do
      # Test that our pre-commit hook would block ANSI codes
      ansi_contaminated_msg = "\x1B[38;2;248;248;242mtest: contaminated message\x1B[0m"

      # Simulate pre-commit hook check
      result =
        capture_io(fn ->
          exit_code =
            System.cmd("bash", ["-c", """
              export GIT_COMMIT_MSG='#{ansi_contaminated_msg}'
              ./.githooks/pre-commit-ansi-blocker 2>&1
              echo "EXIT_CODE: $?"
            """])
            |> elem(0)
            |> String.split("EXIT_CODE: ")
            |> List.last()
            |> String.trim()
            |> String.to_integer()

          # Hook should exit with code 1 (failure) when ANSI detected
          assert exit_code == 1
        end)

      assert result =~ "ANSI escape sequences detected"
    end

    test "pre-commit hook allows clean commit messages" do
      clean_msg = "test: clean commit message without formatting"

      # Simulate pre-commit hook check with clean message
      {output, exit_code} =
        System.cmd("bash", ["-c", """
          export GIT_COMMIT_MSG='#{clean_msg}'
          ./.githooks/pre-commit-ansi-blocker 2>/dev/null
          echo $?
        """])

      assert exit_code == 0, "Pre-commit hook should allow clean commit messages"
    end

    test "ANSI detection pattern matches known problematic sequences" do
      test_cases = [
        "\x1B[38;2;248;248;242mcolored text\x1B[0m",
        "\x1B[31mred text\x1B[0m",
        "\x1B[1mbold text\x1B[0m",
        "normal text",
        "feat(scope): normal commit message"
      ]

      expected_results = [true, true, true, false, false]

      actual_results =
        test_cases
        |> Enum.map(&String.match?(&1, @ansi_pattern))

      assert actual_results == expected_results,
             "ANSI detection pattern should correctly identify contaminated vs clean text"
    end

    test "fix-ansi-commits.exs script exists and is executable" do
      script_path = "scripts/fix-ansi-commits.exs"

      assert File.exists?(script_path), "ANSI fix script should exist"

      stat = File.stat!(script_path)
      # Check if executable (owner execute permission bit)
      assert Bitwise.band(stat.mode, 0o100) != 0, "Script should be executable"
    end

    test "ANSI fix script can analyze contamination without errors" do
      {output, exit_code} = System.cmd("elixir", ["scripts/fix-ansi-commits.exs", "--dry-run"])

      assert exit_code == 0, "ANSI fix script should run without errors"
      assert output =~ "ANALYZING Git commits", "Script should perform analysis"
    end
  end

  describe "Git configuration validation" do
    test "git user configuration is consistent" do
      {author_name, 0} = System.cmd("git", ["config", "user.name"])
      {author_email, 0} = System.cmd("git", ["config", "user.email"])

      author_name = String.trim(author_name)
      author_email = String.trim(author_email)

      refute author_name == "", "Git user name must be configured"
      refute author_email == "", "Git user email must be configured"

      # Ensure no ANSI codes in git config
      refute String.match?(author_name, @ansi_pattern),
             "Git user name should not contain ANSI codes"

      refute String.match?(author_email, @ansi_pattern),
             "Git user email should not contain ANSI codes"
    end

    test "git repository is in clean state for testing" do
      {status_output, 0} = System.cmd("git", ["status", "--porcelain"])

      # Allow only untracked files (starting with ??)
      problematic_lines =
        status_output
        |> String.split("\n", trim: true)
        |> Enum.reject(&String.starts_with?(&1, "??"))

      assert problematic_lines == [],
             """
             Git repository should be in clean state for testing.
             Found uncommitted changes:
             #{Enum.join(problematic_lines, "\n")}
             """
    end
  end
end
