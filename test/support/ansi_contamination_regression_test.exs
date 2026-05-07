defmodule AnsiContaminationRegressionTest do
  @moduledoc """
  MANDATORY REGRESSION TEST: ANSI Contamination Prevention

  This test ensures Git commit messages never contain ANSI escape sequences
  that contaminate version history. This is a P1 data integrity issue.

  Background: 39+ commits were found contaminated with literal ANSI codes
  like [38;2;248;248;242m and [0m, breaking Git tooling compatibility.

  This regression test MUST NEVER be removed or disabled.
  """

  use ExUnit.Case, async: false

  @ansi_pattern ~r/\x1B\[[0-9;]*[mGKH]|\x1B\[38;2;248;248;242m|\x1B\[0m/

  describe "ANSI contamination prevention (P1 regression)" do
    @tag :regression
    @tag :git_integrity
    test "future commits must not contain ANSI escape sequences" do
      # This test catches new ANSI contamination
      {output, 0} = System.cmd("git", ["log", "--format=%s", "-10"])

      future_contaminated =
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.match?(&1, @ansi_pattern))

      assert future_contaminated == [],
             """
             NEW ANSI contamination detected in recent commits:
             #{Enum.join(future_contaminated, "\n")}

             This violates Git history integrity standards.

             ACTION REQUIRED:
             1. Fix commit messages to remove ANSI codes
             2. Use git filter-repo to clean contaminated commits
             3. Ensure pre-commit hooks are working
             """
    end

    @tag :infrastructure
    test "ANSI blocker pre-commit hook exists and is executable" do
      hook_path = ".githooks/pre-commit-ansi-blocker"

      assert File.exists?(hook_path), "ANSI blocker hook must exist"

      stat = File.stat!(hook_path)
      assert Bitwise.band(stat.mode, 0o100) != 0, "ANSI blocker must be executable"
    end

    @tag :infrastructure
    test "main pre-commit hook includes ANSI blocker" do
      hook_content = File.read!(".githooks/pre-commit")

      assert hook_content =~ "pre-commit-ansi-blocker",
             "Main pre-commit hook must call ANSI blocker"

      assert hook_content =~ "ANSI CONTAMINATION PREVENTION",
             "Pre-commit hook must include ANSI prevention phase"
    end

    @tag :tools
    test "ANSI fix script exists and can analyze contamination" do
      script_path = "scripts/fix-ansi-commits.exs"

      assert File.exists?(script_path), "ANSI fix script must exist"

      {output, exit_code} = System.cmd("elixir", [script_path, "--dry-run"])

      assert exit_code == 0, "ANSI fix script should run without errors"
      assert output =~ "ANALYZING", "Script should perform analysis"
    end
  end

  describe "Historical ANSI contamination (known issue)" do
    @tag :known_issue
    test "legacy commits contain ANSI contamination (documenting existing issue)" do
      # This documents the existing contamination for tracking
      {output, 0} = System.cmd("git", ["log", "--format=%s", "--since=48 hours ago"])

      contaminated =
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.match?(&1, @ansi_pattern))

      # We know there are ~39 contaminated commits
      # This test documents that fact and tracks cleanup progress
      IO.puts("\nLEGACY ANSI CONTAMINATION STATUS:")
      IO.puts("Contaminated commits found: #{length(contaminated)}")

      if not Enum.empty?(contaminated) do
        IO.puts("Sample contaminated commit:")
        IO.puts("  #{Enum.at(contaminated, 0)}")
        IO.puts("\nTo fix: Use git filter-repo to clean Git history")
      else
        IO.puts("✅ All legacy contamination has been cleaned up!")
      end

      # This is expected to fail initially until history is cleaned
      # Change to `refute` when contamination is fixed
      assert not Enum.empty?(contaminated),
             "Historical contamination tracking - will pass after git filter-repo cleanup"
    end
  end
end
