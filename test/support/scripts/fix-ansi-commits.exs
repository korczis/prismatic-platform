#!/usr/bin/env elixir

defmodule GitCommitFixer do
  @moduledoc false
  @ansi_pattern ~r/\x1B\[[0-9;]*[mGKH]|\x1B\[38;2;248;248;242m|\x1B\[0m/

  def main(args \\ []) do
    case args do
      ["--dry-run"] -> analyze_contamination()
      ["--verify"] -> verify_fix()
      _ -> IO.puts("Usage: elixir scripts/fix-ansi-commits.exs [--dry-run|--verify]")
    end
  end

  defp analyze_contamination do
    {output, 0} = System.cmd("git", ["log", "--format=%H %s", "--since=48 hours ago"])

    output
    |> String.split("\n", trim: true)
    |> Enum.reduce({0, 0}, fn line, {contaminated, total} ->
      case String.split(line, " ", parts: 2) do
        [hash, message] ->
          total = total + 1

          if String.match?(message, @ansi_pattern) do
            IO.puts("CONTAMINATED #{String.slice(hash, 0, 8)}")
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
        IO.puts("RESULTS: #{contaminated}/#{total} contaminated")
    end
  end

  defp verify_fix do
    {output, 0} = System.cmd("git", ["log", "--format=%s", "--since=48 hours ago"])
    contaminated = output |> String.split("\n", trim: true) |> Enum.filter(&String.match?(&1, @ansi_pattern))

    if contaminated == [] do
      IO.puts("SUCCESS: No contamination found")
    else
      IO.puts("FAILED: Found #{length(contaminated)} contaminated commits")
      exit({:shutdown, 1})
    end
  end
end

GitCommitFixer.main(System.argv())
