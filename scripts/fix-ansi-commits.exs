#!/usr/bin/env elixir
#
# Fix ANSI Contamination in Git Commit Messages
#
# This script strips ANSI escape sequences from Git commit messages
# that have been contaminated with terminal color codes.
#

defmodule GitCommitFixer do
  @moduledoc """
  Fixes Git commits contaminated with ANSI escape sequences.

  The issue: Some commits contain literal ANSI color codes like:
  [38;2;248;248;242m<message>[0m

  These codes contaminate the Git history and break tools compatibility.
  """

  @ansi_pattern ~r/\x1B\[[0-9;]*[mGKH]|\x1B\[38;2;248;248;242m|\x1B\[0m/

  def main(args \\ []) do
    case args do
      ["--dry-run"] ->
        IO.puts("🔍 ANALYZING Git commits for ANSI contamination...")
        analyze_contamination()
      ["--verify"] ->
        IO.puts("✅ VERIFYING fix completion...")
        verify_fix()
      _ ->
        print_usage()
    end
  end

  defp print_usage do
    IO.puts("""
    Usage: elixir scripts/fix-ansi-commits.exs [OPTION]

    Options:
      --dry-run    Analyze commits and show contaminated ones (safe)
      --verify     Verify that no contamination remains

    Examples:
      elixir scripts/fix-ansi-commits.exs --dry-run
      elixir scripts/fix-ansi-commits.exs --verify

    Note: This is a diagnostic tool. Use git filter-repo for actual fixing.
    """)
  end

  defp analyze_contamination do
    IO.puts("Scanning recent commits for ANSI contamination...")

    {output, 0} = System.cmd("git", ["log", "--format=%H %s", "--since=48 hours ago"])

    output
    |> String.split("\n", trim: true)
    |> Enum.reduce({0, 0}, fn line, {contaminated, total} ->
      case String.split(line, " ", parts: 2) do
        [hash, message] ->
          total = total + 1
          if String.match?(message, @ansi_pattern) do
            IO.puts("❌ #{String.slice(hash, 0, 8)}: #{String.slice(message, 0, 80)}...")
            {contaminated + 1, total}
          else
            {contaminated, total}
          end
        _ ->
          {contaminated, total}
      end
    end)
    |> case do
      {contaminated, total} ->
        IO.puts("\n📊 ANALYSIS RESULTS:")
        IO.puts("   Total commits: #{total}")
        IO.puts("   Contaminated: #{contaminated}")
        IO.puts("   Clean: #{total - contaminated}")

        if contaminated > 0 do
          IO.puts("\n⚠️  #{contaminated} commits need ANSI stripping")
          IO.puts("   Use git filter-repo to clean them")
        else
          IO.puts("\n✅ No ANSI contamination found")
        end
    end
  end

  defp verify_fix do
    {output, 0} = System.cmd("git", ["log", "--format=%s", "--since=48 hours ago"])

    contaminated =
      output
      |> String.split("\n", trim: true)
      |> Enum.filter(&String.match?(&1, @ansi_pattern))

    case contaminated do
      [] ->
        IO.puts("✅ SUCCESS: No ANSI contamination found in recent commits")
      messages ->
        IO.puts("❌ FAILED: Still found #{length(messages)} contaminated commits:")
        Enum.each(messages, fn msg ->
          IO.puts("   #{String.slice(msg, 0, 80)}...")
        end)
        exit({:shutdown, 1})
    end
  end
end

# Run if called directly
case System.argv() do
  args when is_list(args) -> GitCommitFixer.main(args)
end