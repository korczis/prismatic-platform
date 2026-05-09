# TACH:EXEMPT - Infrastructure mix task
defmodule Mix.Tasks.Claim.Validate do
  @moduledoc """
  Comprehensive claim validation across all platform documentation.

  Parses numeric claims from CLAUDE.md, README.md, and AGENTS.md, then validates
  each against computed truth from `Prismatic.NCLB.PlatformTruth`.

  ## Usage

      mix claim.validate            # Validate all claims, exit non-zero on drift
      mix claim.validate --json     # Machine-readable JSON output
      mix claim.validate --strict   # Zero-tolerance: any drift or error is fatal
      mix claim.validate --verbose  # Show computed truth values alongside claims

  ## Exit Codes

  - 0: All claims verified (or only non-critical errors in non-strict mode)
  - 1: Critical claim drift detected

  ## Integration

  Designed for CI pipelines. Add to `check.ci` alias or pre-commit hooks.
  """

  use Mix.Task

  @shortdoc "Validate all platform claims against computed truth (NCLB enforcement)"

  @doc "Validate numeric claims in CLAUDE/README/AGENTS against PlatformTruth; --strict treats any drift as fatal."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [json: :boolean, strict: :boolean, verbose: :boolean],
        aliases: [j: :json, s: :strict, v: :verbose]
      )

    results = Prismatic.NCLB.PlatformTruth.validate_all_claims()

    if opts[:json] do
      output = %{
        status: determine_status(results, opts),
        sources_checked: results.sources_checked,
        passed: length(results.passed),
        drifted: length(results.drifted),
        errors: length(results.errors),
        details: %{
          passed: Enum.map(results.passed, &Map.take(&1, [:file, :key, :actual])),
          drifted: Enum.map(results.drifted, &Map.take(&1, [:file, :key, :claimed, :actual])),
          errors: Enum.map(results.errors, &Map.take(&1, [:file, :key, :reason]))
        }
      }

      Mix.shell().info(Jason.encode!(output, pretty: true))
    else
      report_results(results, opts)
    end

    if should_fail?(results, opts) do
      drift_count = length(results.drifted)
      error_count = length(results.errors)

      Mix.raise(
        "Claim validation failed: #{drift_count} drifted, #{error_count} errors. " <>
          "Run `mix truth.report` to see current values, then update documentation."
      )
    end
  end

  defp report_results(results, opts) do
    Mix.shell().info("\nCLAIM VALIDATION REPORT")
    Mix.shell().info("======================")
    Mix.shell().info("Sources: #{Enum.join(results.sources_checked, ", ")}\n")

    for item <- results.passed do
      Mix.shell().info("  PASS  [#{item.file}] #{item.key} = #{item.actual}")
    end

    for item <- results.drifted do
      Mix.shell().error(
        "  DRIFT [#{item.file}] #{item.key}: claimed=#{item.claimed} actual=#{item.actual}"
      )
    end

    for item <- results.errors do
      Mix.shell().error("  ERROR [#{item.file}] #{item.key}: #{item.reason}")
    end

    total = length(results.passed) + length(results.drifted) + length(results.errors)

    Mix.shell().info(
      "\n#{length(results.passed)}/#{total} passed, " <>
        "#{length(results.drifted)} drifted, " <>
        "#{length(results.errors)} errors"
    )

    if opts[:verbose] do
      truth = Prismatic.NCLB.PlatformTruth.compute_all()
      Mix.shell().info("\nComputed truth values:")
      Mix.shell().info("  AIAD Agents:       #{truth.agents.count}")
      Mix.shell().info("  AIAD Commands:     #{truth.commands.count}")
      Mix.shell().info("  Umbrella Apps:     #{truth.apps.count}")
      Mix.shell().info("  Source Files:      #{truth.source_files.count}")
      Mix.shell().info("  Test Files:        #{truth.test_files.count}")
      Mix.shell().info("  OSINT Adapters:    #{truth.osint_adapters.count}")
      Mix.shell().info("  Glossary Terms:    #{truth.glossary_terms.count}")
      Mix.shell().info("  Playwright Specs:  #{truth.playwright_specs.count}")
      Mix.shell().info("  CI Blocking:       #{truth.ci_blocking_pillars.count}")
    end
  end

  defp determine_status(results, opts) do
    cond do
      results.drifted != [] -> "drifted"
      opts[:strict] and results.errors != [] -> "errors"
      true -> "passed"
    end
  end

  defp should_fail?(results, opts) do
    results.drifted != [] or (opts[:strict] and results.errors != [])
  end
end
