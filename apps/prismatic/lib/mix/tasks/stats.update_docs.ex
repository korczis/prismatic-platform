defmodule Mix.Tasks.Stats.UpdateDocs do
  @moduledoc """
  Update platform documentation with current dynamic statistics from PlatformTruth.

  Scans all documentation files for hardcoded metric patterns and replaces them
  with live values computed by `Prismatic.NCLB.PlatformTruth`.

  ## Usage

      # Update all documentation with current statistics
      mix stats.update_docs

      # Dry run to see what would be updated
      mix stats.update_docs --dry-run

      # Force update even if no drift detected
      mix stats.update_docs --force

      # Verbose output showing every replacement
      mix stats.update_docs --verbose

  ## How It Works

  1. Calls `PlatformTruth.compute_all/0` to get real filesystem counts
  2. Scans target documentation files for known metric patterns
  3. Replaces stale values with computed values using regex
  4. Reports all changes made

  ## Patterns Replaced

  - Agent counts: `1,091 AIAD agents` -> `{actual} AIAD agents`
  - Command counts: `228 AIAD commands` -> `{actual} AIAD commands`
  - App counts: `142 apps` -> `{actual} apps`
  - Source file counts: `17,546 source files` -> `{actual} source files`
  - Test file counts: `6,327 test files` -> `{actual} test files`
  """

  use Mix.Task

  @shortdoc "Update documentation with current platform statistics from PlatformTruth"

  # Files to scan for hardcoded metrics (relative to platform root)
  @target_files [
    "CLAUDE.md",
    "README.md",
    "AGENTS.md",
    ".claude/README.md",
    ".claude/modules/core/core-platform.md",
    ".claude/COMMAND_REGISTRY.md",
    "NCLB_IMPLEMENTATION_SUMMARY.md",
    "apps/README.md",
    "docs/reports/claim_inventory.md",
    "docs/reports/platform_reality_alignment_report.md",
    "docs/audits/discrepancy-audit-2026-03-26.md"
  ]

  @doc false
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          dry_run: :boolean,
          force: :boolean,
          verbose: :boolean
        ]
      )

    # Compute live metrics from PlatformTruth
    Mix.shell().info("Computing platform metrics from filesystem...")

    truth = Prismatic.NCLB.PlatformTruth.compute_all()

    agents = truth.agents.count
    commands = truth.commands.count
    apps = truth.apps.count
    source_files = truth.source_files.count
    test_files = truth.test_files.count

    Mix.shell().info("")
    Mix.shell().info("Live Platform Metrics (PlatformTruth):")
    Mix.shell().info("  Agents:       #{format_number(agents)}")
    Mix.shell().info("  Commands:     #{format_number(commands)}")
    Mix.shell().info("  Apps:         #{format_number(apps)}")
    Mix.shell().info("  Source files: #{format_number(source_files)}")
    Mix.shell().info("  Test files:   #{format_number(test_files)}")
    Mix.shell().info("")

    # Build replacement rules: {regex, replacement_string}
    replacements = build_replacements(agents, commands, apps, source_files, test_files)

    root = Prismatic.NCLB.PlatformTruth.platform_root()

    total_changes =
      @target_files
      |> Enum.map(fn rel_path -> {rel_path, Path.join(root, rel_path)} end)
      |> Enum.filter(fn {_rel, abs_path} -> File.exists?(abs_path) end)
      |> Enum.map(fn {rel_path, abs_path} ->
        update_file(rel_path, abs_path, replacements, opts)
      end)
      |> Enum.sum()

    Mix.shell().info("")

    if total_changes == 0 do
      Mix.shell().info("No changes needed - all documentation is up to date.")
    else
      if opts[:dry_run] do
        Mix.shell().info("Dry run complete: #{total_changes} replacement(s) would be made.")
      else
        Mix.shell().info("Updated #{total_changes} value(s) across documentation files.")
      end
    end

    :ok
  end

  @spec build_replacements(
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer()
        ) :: [{Regex.t(), String.t()}]
  defp build_replacements(agents, commands, apps, source_files, test_files) do
    formatted_agents = format_number(agents)
    formatted_commands = format_number(commands)
    formatted_apps = format_number(apps)
    formatted_source = format_number(source_files)
    formatted_test = format_number(test_files)

    [
      # Pattern: "N,NNN AIAD agents" (4+ digit comma-formatted)
      {~r/[\d]{1,2},[\d]{3} AIAD agents/, "#{formatted_agents} AIAD agents"},
      # Pattern: "NNN AIAD commands" (3-digit)
      {~r/[\d]{3} AIAD commands/, "#{formatted_commands} AIAD commands"},
      # Pattern: "NNN apps" preceded by "| " (table/stats context only)
      {~r/(?<=\| )[\d]{3} apps/, "#{formatted_apps} apps"},
      # Pattern: "NN,NNN source files" (5-digit comma-formatted)
      {~r/[\d]{2},[\d]{3} source files/, "#{formatted_source} source files"},
      # Pattern: "N,NNN test files" (4-5 digit comma-formatted)
      {~r/[\d]{1,2},[\d]{3} test files/, "#{formatted_test} test files"},
      # Pattern: "NN,NNN total .ex/.exs" or "NN,NNN .ex/.exs"
      {~r/[\d]{2},[\d]{3} (?:total )?\.ex\/\.exs/, "#{formatted_source} total .ex/.exs"},
      # Pattern: "N,NNN *_test.exs" variant
      {~r/[\d]{1,2},[\d]{3} \*_test\.exs/, "#{formatted_test} *_test.exs"},
      # Pattern: "NN,NNN `.ex`/`.exs`" (README table format)
      {~r/[\d]{2},[\d]{3}(?= `\.ex`\/`\.exs`)/, formatted_source}
    ]
  end

  @spec update_file(String.t(), String.t(), [{Regex.t(), String.t()}], keyword()) ::
          non_neg_integer()
  defp update_file(rel_path, abs_path, replacements, opts) do
    original = File.read!(abs_path)

    {updated, change_count} =
      Enum.reduce(replacements, {original, 0}, fn {regex, replacement}, {content, count} ->
        matches = Regex.scan(regex, content) |> length()

        if matches > 0 do
          new_content = Regex.replace(regex, content, replacement)

          if new_content != content do
            actual_changes =
              Regex.scan(regex, content)
              |> Enum.count(fn [match | _] -> match != replacement end)

            if opts[:verbose] && actual_changes > 0 do
              Regex.scan(regex, content)
              |> Enum.each(fn [match | _] ->
                if match != replacement do
                  Mix.shell().info("  #{rel_path}: \"#{match}\" -> \"#{replacement}\"")
                end
              end)
            end

            {new_content, count + actual_changes}
          else
            {content, count}
          end
        else
          {content, count}
        end
      end)

    if change_count > 0 do
      if opts[:dry_run] do
        Mix.shell().info("  [dry-run] #{rel_path}: #{change_count} replacement(s)")
      else
        File.write!(abs_path, updated)
        Mix.shell().info("  Updated #{rel_path}: #{change_count} replacement(s)")
      end
    else
      if opts[:verbose] do
        Mix.shell().info("  #{rel_path}: up to date")
      end
    end

    change_count
  end

  @spec format_number(non_neg_integer()) :: String.t()
  defp format_number(n) when n >= 1_000 do
    n
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map(&Enum.join/1)
    |> Enum.join(",")
  end

  defp format_number(n), do: Integer.to_string(n)
end
