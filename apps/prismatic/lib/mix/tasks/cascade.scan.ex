defmodule Mix.Tasks.Cascade.Scan do
  @shortdoc "Scan codebase for quality violations using CASCADE patterns"

  @moduledoc """
  Scan the codebase for quality violations using CASCADE Pattern Library v2.0.

  ## Usage

      mix cascade.scan                    # Scan all domains
      mix cascade.scan --domain dialyzer  # Scan specific domain
      mix cascade.scan --format json      # Output as JSON
      mix cascade.scan --min-confidence 0.9  # Only high confidence

  ## Options

    * `--domain` - Filter to specific domain (can be repeated)
    * `--format` - Output format: text (default), json, csv
    * `--min-confidence` - Minimum confidence threshold (0.0-1.0)
    * `--output` - Write results to file
    * `--summary` - Show only summary, not individual violations
    * `--critical` - Show only critical severity
    * `--fixable` - Show only fixable violations

  ## Available Domains

    * dialyzer
    * credo
    * compilation
    * datetime_precision
    * guard_functions
    * impl_coverage
    * memory_safety
    * performance
    * regression_prevention
    * timing_patterns
    * todo_management
    * typespec_coverage
    * unsafe_map_access

  ## Examples

      # Full scan with report
      mix cascade.scan

      # Memory safety audit
      mix cascade.scan --domain memory_safety --critical

      # Export fixable violations to JSON
      mix cascade.scan --fixable --format json --output violations.json

      # Quick high-confidence scan
      mix cascade.scan --min-confidence 0.95 --summary
  """

  use Mix.Task

  alias Prismatic.CASCADE.{PatternDB, Scanner}

  @switches [
    domain: :keep,
    format: :string,
    min_confidence: :float,
    output: :string,
    summary: :boolean,
    critical: :boolean,
    fixable: :boolean,
    help: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      Application.ensure_all_started(:prismatic)

      domains = parse_domains(opts)
      format = Keyword.get(opts, :format, "text")
      min_confidence = Keyword.get(opts, :min_confidence, 0.0)

      Mix.shell().info("""

      ╔══════════════════════════════════════════════════════════════╗
      ║              CASCADE PATTERN LIBRARY v2.0                    ║
      ║                 NO MERCY, NO DOUBTS                          ║
      ╚══════════════════════════════════════════════════════════════╝

      📊 Pattern Database: #{PatternDB.pattern_count()} patterns across #{length(PatternDB.domains())} domains
      🔍 Scanning domains: #{inspect(domains)}
      📈 Min confidence: #{min_confidence * 100}%

      """)

      scan_opts = [
        domains: domains,
        min_confidence: min_confidence
      ]

      # Scanner.scan_all always returns {:ok, results} - no error handling needed
      {:ok, results} = Scanner.scan_all(scan_opts)
      filtered_results = filter_results(results, opts)
      output_results(filtered_results, format, opts)
    end
  end

  defp parse_domains(opts) do
    case Keyword.get_values(opts, :domain) do
      [] -> PatternDB.domains()
      domains -> Enum.map(domains, &String.to_existing_atom/1)
    end
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid domain. Available: #{inspect(PatternDB.domains())}")
      exit({:shutdown, 1})
  end

  defp filter_results(results, opts) do
    results
    |> maybe_filter_critical(Map.get(opts, :critical))
    |> maybe_filter_fixable(Map.get(opts, :fixable))
  end

  defp maybe_filter_critical(results, true),
    do: Enum.filter(results, &(&1.pattern.severity == :critical))

  defp maybe_filter_critical(results, _), do: results

  defp maybe_filter_fixable(results, true), do: Enum.filter(results, &(&1.suggested_fix != nil))
  defp maybe_filter_fixable(results, _), do: results

  defp output_results(results, format, opts) do
    content = format_results(results, format, opts)

    case Map.get(opts, :output) do
      nil ->
        Mix.shell().info(content)

      path ->
        File.write!(path, content)
        Mix.shell().info("Results written to #{path}")
    end

    # Exit with error code if violations found
    summary = Scanner.summary(results)

    critical_count = Map.get(summary.by_severity, :critical, 0)

    if summary.total_violations > 0 and critical_count > 0 do
      Mix.shell().error("\n⚠️  #{critical_count} critical violations found!")
    end
  end

  defp format_results(results, "text", opts) do
    if Map.get(opts, :summary) do
      format_summary(Scanner.summary(results))
    else
      Scanner.format_report(results)
    end
  end

  defp format_results(results, "json", _opts) do
    results
    |> Enum.map(fn r ->
      %{
        file: r.file,
        line: r.line,
        column: r.column,
        pattern_id: r.pattern.id,
        pattern_name: r.pattern.name,
        domain: r.pattern.domain,
        severity: r.pattern.severity,
        match: r.match,
        confidence: r.confidence,
        suggested_fix: r.suggested_fix
      }
    end)
    |> Jason.encode!(pretty: true)
  end

  defp format_results(results, "csv", _opts) do
    header = "file,line,column,pattern_id,domain,severity,confidence,match"

    rows =
      results
      |> Enum.map(fn r ->
        ~s(#{r.file},#{r.line},#{r.column},#{r.pattern.id},#{r.pattern.domain},#{r.pattern.severity},#{r.confidence},"#{String.replace(r.match, "\"", "\\\"")}")
      end)
      |> Enum.join("\n")

    header <> "\n" <> rows
  end

  defp format_summary(summary) do
    by_domain =
      summary.by_domain
      |> Enum.sort_by(fn {_, count} -> -count end)
      |> Enum.map(fn {domain, count} -> "  #{domain}: #{count}" end)
      |> Enum.join("\n")

    # Safe severity access using Map.get
    sev = summary.by_severity
    critical_count = Map.get(sev, :critical, 0)
    high_count = Map.get(sev, :high, 0)
    medium_count = Map.get(sev, :medium, 0)
    low_count = Map.get(sev, :low, 0)

    """

    ═══════════════════════════════════════════════════════════════
                        CASCADE SCAN SUMMARY
    ═══════════════════════════════════════════════════════════════

    📁 Files Scanned:    #{summary.total_files}
    ⚠️  Total Violations: #{summary.total_violations}
    🔧 Fixable:          #{summary.fixable}

    BY DOMAIN:
    #{by_domain}

    BY SEVERITY:
      🔴 Critical: #{critical_count}
      🟠 High:     #{high_count}
      🟡 Medium:   #{medium_count}
      🟢 Low:      #{low_count}

    ═══════════════════════════════════════════════════════════════
    """
  end
end
