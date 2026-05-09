# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Truth.Report do
  @moduledoc """
  Report platform truth from canonical single source.

  Computes all metrics from real filesystem scans with zero hardcoded values.

  ## Usage

      mix truth.report              # Human-readable report
      mix truth.report --json       # JSON output for CI/dashboards
      mix truth.report --validate   # Validate documented claims against truth

  ## Claim Validation

  When run with --validate, compares documented claims (from CLAUDE.md header)
  against computed truth and exits non-zero on drift.
  """

  use Mix.Task

  @shortdoc "Report platform truth (single source of truth for all metrics)"

  @doc "Compute platform metrics from filesystem (zero hardcoded values); --validate exits non-zero on doc drift."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [json: :boolean, validate: :boolean, verbose: :boolean],
        aliases: [j: :json, v: :verbose]
      )

    if opts[:validate] do
      run_validation(opts)
    else
      run_report(opts)
    end
  end

  defp run_report(opts) do
    truth = Prismatic.NCLB.PlatformTruth.compute_all()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(truth, pretty: true))
    else
      Mix.shell().info(Prismatic.NCLB.PlatformTruth.report())
    end
  end

  defp run_validation(opts) do
    # Read claims dynamically from CLAUDE.md header — no hardcoded values
    documented_claims = read_claude_md_claims()

    results = Prismatic.NCLB.PlatformTruth.validate_all(documented_claims)

    Mix.shell().info("\nCLAIM VALIDATION REPORT")
    Mix.shell().info("======================\n")

    for {key, value} <- results.passed do
      Mix.shell().info("  PASS  #{key}: #{value}")
    end

    for {key, info} <- results.drifted do
      Mix.shell().error("  DRIFT #{key}: claimed=#{info.claimed} actual=#{info.actual}")
    end

    for {key, reason} <- results.errors do
      Mix.shell().error("  ERROR #{key}: #{reason}")
    end

    total = length(results.passed) + length(results.drifted) + length(results.errors)

    Mix.shell().info(
      "\n#{length(results.passed)}/#{total} passed, #{length(results.drifted)} drifted, #{length(results.errors)} errors"
    )

    if opts[:verbose] do
      truth = Prismatic.NCLB.PlatformTruth.compute_all()
      Mix.shell().info("\nActual values:")
      Mix.shell().info("  AIAD Agents:    #{truth.agents.count}")
      Mix.shell().info("  AIAD Commands:  #{truth.commands.count}")
      Mix.shell().info("  Umbrella Apps:  #{truth.apps.count}")
      Mix.shell().info("  Source Files:   #{truth.source_files.count}")
      Mix.shell().info("  Test Files:     #{truth.test_files.count}")
      Mix.shell().info("  Pre-commit:     #{truth.hooks.pre_commit_count}")
    end

    if results.drifted != [] do
      Mix.raise(
        "Claim drift detected: #{length(results.drifted)} claim(s) do not match platform reality"
      )
    end
  end

  defp read_claude_md_claims do
    claude_md = Path.join(Prismatic.NCLB.PlatformTruth.platform_root(), "CLAUDE.md")

    case File.read(claude_md) do
      {:ok, content} ->
        claims = %{}

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*AIAD agents/, content) do
            [_, n] -> Map.put(claims, "aiad_agents", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*AIAD commands/, content) do
            [_, n] -> Map.put(claims, "aiad_commands", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*apps/, content) do
            [_, n] -> Map.put(claims, "umbrella_apps", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*source files/, content) do
            [_, n] -> Map.put(claims, "source_files", parse_num(n))
            _ -> claims
          end

        claims =
          case Regex.run(~r/(\d[\d,]+)\s*test files/, content) do
            [_, n] -> Map.put(claims, "test_files", parse_num(n))
            _ -> claims
          end

        if map_size(claims) == 0 do
          Mix.raise("Cannot parse claims from CLAUDE.md header — no recognized patterns found")
        else
          claims
        end

      {:error, _} ->
        Mix.raise("Cannot read CLAUDE.md — truth validation requires it")
    end
  end

  defp parse_num(str), do: str |> String.replace(",", "") |> String.to_integer()
end
