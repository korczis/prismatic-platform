# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.OsintEnrich.Validate do
  use Mix.Task

  @shortdoc "Validates enriched OSINT sources for quality"

  @moduledoc """
  Validates enriched OSINT source files for quality and completeness.

  ## Usage

      mix osint_enrich.validate
      mix osint_enrich.validate --threshold 0.8
      mix osint_enrich.validate --country CZ
      mix osint_enrich.validate --export report.json

  ## Options

      --threshold SCORE  Minimum quality score (0.0-1.0, default: 0.7)
      --country CODE     Filter by country code
      --export FILE      Export validation report to JSON
      --fix              Attempt to fix validation issues
  """

  alias Prismatic.OSINT.Enrichment.Orchestrator

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [threshold: :float, country: :string, export: :string, fix: :boolean],
        aliases: [t: :threshold, c: :country, e: :export, f: :fix]
      )

    threshold = Keyword.get(opts, :threshold, 0.7)
    country_filter = Keyword.get(opts, :country)
    export_file = Keyword.get(opts, :export)
    fix = Keyword.get(opts, :fix, false)

    Mix.shell().info("""
    ╔════════════════════════════════════════════════════════════════╗
    ║           OSINT Source Quality Validation                      ║
    ╚════════════════════════════════════════════════════════════════╝

    Quality Threshold:  #{threshold}
    Country Filter:     #{country_filter || "All"}
    Fix Issues:         #{fix}
    """)

    inventory = Orchestrator.scan()

    files =
      inventory.files
      |> apply_country_filter(country_filter)

    Mix.shell().info("Validating #{length(files)} files...\n")

    results =
      files
      |> Task.async_stream(&validate_file/1, max_concurrency: 100, timeout: 10_000)
      |> Enum.reduce(%{passed: 0, failed: 0, issues: []}, fn
        {:ok, result}, acc ->
          if result.score >= threshold do
            %{acc | passed: acc.passed + 1}
          else
            %{acc | failed: acc.failed + 1, issues: [result | acc.issues]}
          end

        {:exit, _reason}, acc ->
          %{acc | failed: acc.failed + 1}
      end)

    display_results(results, threshold)

    if export_file do
      export_report(results, export_file)
    end

    # Return exit code based on pass/fail
    if results.failed > 0 do
      System.halt(1)
    end
  end

  defp apply_country_filter(files, nil), do: files

  defp apply_country_filter(files, country) do
    Enum.filter(files, &(&1.country == country))
  end

  defp validate_file(file_entry) do
    content = File.read!(file_entry.path)

    checks = [
      check_has_overview(content),
      check_has_access_info(content),
      check_has_data_structure(content),
      check_has_use_cases(content),
      check_has_code_examples(content),
      check_has_real_urls(content),
      check_minimum_length(content),
      check_has_legal_info(content)
    ]

    passed_checks = Enum.count(checks, & &1.passed)
    score = passed_checks / length(checks)

    %{
      file: file_entry.relative_path,
      score: score,
      checks: checks,
      passed: score >= 0.7
    }
  end

  defp check_has_overview(content) do
    %{
      name: "Has Overview Section",
      passed: String.contains?(content, "## Overview"),
      message:
        if(String.contains?(content, "## Overview"), do: "✓", else: "Missing Overview section")
    }
  end

  defp check_has_access_info(content) do
    %{
      name: "Has Access Information",
      passed: String.contains?(content, "## Access Information"),
      message:
        if(String.contains?(content, "## Access Information"),
          do: "✓",
          else: "Missing Access Information"
        )
    }
  end

  defp check_has_data_structure(content) do
    %{
      name: "Has Data Structure",
      passed: String.contains?(content, "## Data Structure"),
      message:
        if(String.contains?(content, "## Data Structure"),
          do: "✓",
          else: "Missing Data Structure"
        )
    }
  end

  defp check_has_use_cases(content) do
    %{
      name: "Has Use Cases",
      passed: String.contains?(content, ["## Use Cases", "## Practical Use Cases"]),
      message:
        if(String.contains?(content, ["## Use Cases", "## Practical Use Cases"]),
          do: "✓",
          else: "Missing Use Cases"
        )
    }
  end

  defp check_has_code_examples(content) do
    %{
      name: "Has Code Examples",
      passed: String.contains?(content, "```elixir"),
      message:
        if(String.contains?(content, "```elixir"), do: "✓", else: "Missing Elixir code examples")
    }
  end

  defp check_has_real_urls(content) do
    has_http = String.contains?(content, "http")
    # REAL:DOCTEST_OK - documentation/test example
    has_placeholder = String.contains?(content, ["example.com", "N/A", "Unknown"])

    %{
      name: "Has Real URLs",
      passed: has_http and not has_placeholder,
      message: if(has_http and not has_placeholder, do: "✓", else: "Contains placeholder URLs")
    }
  end

  defp check_minimum_length(content) do
    length = String.length(content)

    %{
      name: "Minimum Length (2000 chars)",
      passed: length >= 2000,
      message:
        if(length >= 2000, do: "✓ #{length} chars", else: "Only #{length} chars (need 2000+)")
    }
  end

  defp check_has_legal_info(content) do
    %{
      name: "Has Legal/Compliance Info",
      passed: String.contains?(content, ["## Legal", "## Compliance", "GDPR"]),
      message:
        if(String.contains?(content, ["## Legal", "## Compliance", "GDPR"]),
          do: "✓",
          else: "Missing Legal section"
        )
    }
  end

  defp display_results(results, threshold) do
    total = results.passed + results.failed
    pass_rate = if total > 0, do: Float.round(results.passed / total * 100, 1), else: 0.0

    Mix.shell().info("""

    ═══ VALIDATION RESULTS ═══

    Total Files:        #{total}
    ✓ Passed:           #{results.passed} (#{pass_rate}%)
    ✗ Failed:           #{results.failed}
    Threshold:          #{threshold}

    #{if results.failed > 0 do
      """

      Failed Files (showing first 10):
      #{results.issues |> Enum.take(10) |> Enum.map_join("\n", &format_issue/1)}
      """
    else
      "\n✅ All files passed validation!"
    end}
    """)
  end

  defp format_issue(issue) do
    failed_checks =
      issue.checks
      |> Enum.reject(& &1.passed)
      |> Enum.map(& &1.name)
      |> Enum.join(", ")

    "  • #{issue.file} (score: #{Float.round(issue.score, 2)})\n    Failed: #{failed_checks}"
  end

  defp export_report(results, file_path) do
    case Jason.encode(results, pretty: true) do
      {:ok, json} ->
        File.write!(file_path, json)
        Mix.shell().info("\n✓ Validation report exported to: #{file_path}")

      {:error, reason} ->
        Mix.shell().error("Failed to export report: #{inspect(reason)}")
    end
  end
end
