defmodule PrismaticWeb.StaleStatsPreventionTest do
  @moduledoc """
  Prevention test: detects hardcoded stale platform statistics in UI code.

  These numbers change over time and should either be:
  - Computed dynamically via PlatformTruth
  - Use approximate ranges that remain accurate longer (e.g., "550+" vs exact "552")

  NCLB COMPLIANCE: All claims must be evidence-backed.
  """

  use ExUnit.Case, async: true

  @web_lib_path Path.join([__DIR__, "..", "..", "lib", "prismatic_web"])

  # Patterns that indicate stale/wrong hardcoded stats
  # These were historically wrong values found in the codebase
  @banned_patterns [
    {"180+", "agents count was 180+, actual is 550+"},
    {"180+ autonomous agents", "stale agent count in marketing copy"},
    {"180+ specialized", "stale agent count in descriptions"},
    {"v7.5.0", "stale platform version number"},
    {"Quality Score.*100.*100", "fake quality score - use mix health.score"}
  ]

  # Files that are exempt (non-UI documentation, comments, test fixtures)
  @exempt_paths [
    "stale_stats_prevention_test",
    "/test/",
    "CLAUDE.md"
  ]

  describe "stale statistics prevention" do
    test "no UI files contain banned hardcoded agent count '180+'" do
      violations = scan_for_pattern(~r/180\+/, "180+ (stale agent count)")

      assert violations == [],
             "Found stale '180+' agent count in #{length(violations)} file(s):\n" <>
               format_violations(violations)
    end

    test "no UI files contain stale version 'v7.5.0'" do
      violations = scan_for_pattern(~r/v7\.5\.0/, "v7.5.0 (stale version)")

      assert violations == [],
             "Found stale 'v7.5.0' version in #{length(violations)} file(s):\n" <>
               format_violations(violations)
    end

    test "no UI files contain fake 'Quality Score' with hardcoded 100/100" do
      violations =
        scan_for_pattern(
          ~r/Quality Score.*100.*\/.*100/,
          "Quality Score 100/100 (use mix health.score)"
        )

      assert violations == [],
             "Found fake Quality Score in #{length(violations)} file(s):\n" <>
               format_violations(violations)
    end
  end

  # Scan lib/ for a pattern, returning list of {file, line_number, line_content}
  defp scan_for_pattern(regex, _description) do
    @web_lib_path
    |> find_source_files()
    |> Enum.flat_map(fn file ->
      file
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _num} ->
        Regex.match?(regex, line) and not comment_line?(line)
      end)
      |> Enum.map(fn {line, num} -> {file, num, String.trim(line)} end)
    end)
    |> Enum.reject(fn {file, _num, _line} ->
      Enum.any?(@exempt_paths, &String.contains?(file, &1))
    end)
  end

  defp find_source_files(path) do
    Path.wildcard(Path.join(path, "**/*.{ex,heex}"))
  end

  defp comment_line?(line) do
    trimmed = String.trim(line)

    String.starts_with?(trimmed, "#") or String.starts_with?(trimmed, "<!--") or
      String.starts_with?(trimmed, "<%!--")
  end

  defp format_violations(violations) do
    violations
    |> Enum.map_join("\n", fn {file, num, line} ->
      short_path = String.replace(file, File.cwd!() <> "/", "")
      "  #{short_path}:#{num}: #{line}"
    end)
  end
end
