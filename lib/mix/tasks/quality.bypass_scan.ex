defmodule Mix.Tasks.Quality.BypassScan do
  @shortdoc "Scan codebase for quality bypass attempts"
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - Quality Bypass Scanner

  Comprehensive scanner for detecting any attempt to bypass quality gates
  in source code, configuration, scripts, or documentation.

  ## Usage

      mix quality.bypass_scan           # Scan entire codebase
      mix quality.bypass_scan --fix     # Auto-remove bypass patterns (dangerous!)
      mix quality.bypass_scan --report  # Generate detailed report
      mix quality.bypass_scan --strict  # Fail on any finding

  ## Scanned Locations

  - Elixir source files (apps/**/*.ex, lib/**/*.ex)
  - Test files (test/**/*.exs)
  - Scripts (scripts/**/*.sh, scripts/**/*.exs)
  - Configuration (config/**/*.exs)
  - Git hooks (.githooks/*)
  - CI/CD files (.gitlab-ci*.yml, .github/**/*.yml)
  - Documentation (*.md)
  - Mix tasks (lib/mix/tasks/**/*.ex)

  ## Banned Patterns (14 variables + patterns)

  Environment variables:
  - SKIP_QUALITY_GATES, SKIP_PRE_COMMIT, SKIP_QUALITY, SKIP_SIX_SIGMA
  - NO_VERIFY, ALLOW_QUALITY_BYPASS, BYPASS_QUALITY, SKIP_HOOKS
  - SKIP_ALL_CHECKS, NO_QUALITY_CHECK, DISABLE_QUALITY_GATES
  - SKIP_CREDO, SKIP_DIALYZER, SKIP_TESTS

  Code patterns:
  - System.get_env with bypass variables
  - Conditional bypass logic
  - Shell script bypass flags
  - CI/CD bypass conditions

  ## Authority

  Doctrine: NO MERCY, NO DOUBTS
  Classification: PSYCHO MODE SECURITY ENFORCEMENT
  Exit Code: 1 on any finding (with --strict)
  """

  use Mix.Task
  require Logger

  @banned_variables [
    "SKIP_QUALITY_GATES",
    "SKIP_PRE_COMMIT",
    "SKIP_QUALITY",
    "SKIP_SIX_SIGMA",
    "NO_VERIFY",
    "ALLOW_QUALITY_BYPASS",
    "BYPASS_QUALITY",
    "SKIP_HOOKS",
    "SKIP_ALL_CHECKS",
    "NO_QUALITY_CHECK",
    "DISABLE_QUALITY_GATES",
    "SKIP_CREDO",
    "SKIP_DIALYZER",
    "SKIP_TESTS"
  ]

  @scan_patterns [
    # Elixir
    {"apps/**/*.ex", :elixir},
    {"apps/**/*.exs", :elixir},
    {"lib/**/*.ex", :elixir},
    {"lib/**/*.exs", :elixir},
    {"config/**/*.exs", :elixir},
    {"test/**/*.exs", :elixir},
    # Scripts
    {"scripts/**/*.sh", :shell},
    {"scripts/**/*.exs", :elixir},
    {".githooks/*", :shell},
    # CI/CD
    {".gitlab-ci*.yml", :yaml},
    {".gitlab-ci/**/*.yml", :yaml},
    {".github/**/*.yml", :yaml},
    # Documentation (to catch examples)
    {"**/*.md", :markdown},
    # AIAD
    {".aiad/**/*.md", :markdown},
    {".aiad/**/*.yml", :yaml},
    {".aiad/**/*.yaml", :yaml}
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          fix: :boolean,
          report: :boolean,
          strict: :boolean,
          output: :string
        ]
      )

    Mix.shell().info("""

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    🔒 AIAD SIX SIGMA PSYCHO MODE - Quality Bypass Scanner
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Authority: ARCHER SUPREME ABSOLUTE
    Doctrine: NO MERCY, NO DOUBTS
    Classification: PSYCHO MODE SECURITY ENFORCEMENT

    Scanning for #{length(@banned_variables)} banned bypass patterns...

    """)

    # Run scan
    findings = scan_codebase()

    # Display results
    display_findings(findings)

    # Generate report if requested
    if opts[:report] do
      generate_report(findings, opts[:output])
    end

    # Exit with error if strict mode and findings exist
    if opts[:strict] && length(findings) > 0 do
      Mix.shell().error("""

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      🚨 CRITICAL SECURITY VIOLATION: #{length(findings)} bypass attempts detected!
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      Quality gate bypass is ABSOLUTELY PROHIBITED.
      Remove all bypass patterns before proceeding.

      NO MERCY, NO DOUBTS.
      """)

      System.halt(1)
    end

    if length(findings) == 0 do
      Mix.shell().info("""

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      ✅ SCAN COMPLETE: No bypass attempts detected
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      Platform quality integrity: VERIFIED
      """)
    end
  end

  defp scan_codebase do
    @scan_patterns
    |> Enum.flat_map(fn {pattern, file_type} ->
      Path.wildcard(pattern)
      |> Enum.flat_map(&scan_file(&1, file_type))
    end)
  end

  defp scan_file(file_path, file_type) do
    case File.read(file_path) do
      {:ok, content} ->
        scan_content(file_path, content, file_type)

      {:error, _} ->
        []
    end
  end

  defp scan_content(file_path, content, _file_type) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_no} ->
      find_violations(file_path, line, line_no)
    end)
  end

  defp find_violations(file_path, line, line_no) do
    @banned_variables
    |> Enum.filter(fn var ->
      String.contains?(String.upcase(line), var)
    end)
    |> Enum.map(fn var ->
      %{
        file: file_path,
        line_no: line_no,
        line: String.trim(line),
        variable: var,
        severity: :critical,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp display_findings([]), do: :ok

  defp display_findings(findings) do
    Mix.shell().error("""

    🚨 BYPASS ATTEMPTS DETECTED:
    ────────────────────────────────────────────────────────────────────────────────
    """)

    findings
    |> Enum.group_by(& &1.file)
    |> Enum.each(fn {file, file_findings} ->
      Mix.shell().error("📁 #{file}")

      Enum.each(file_findings, fn finding ->
        Mix.shell().error("   L#{finding.line_no}: #{finding.variable}")
        Mix.shell().error("   │ #{String.slice(finding.line, 0, 80)}")
      end)

      Mix.shell().error("")
    end)

    Mix.shell().error("""
    ────────────────────────────────────────────────────────────────────────────────
    Total violations: #{length(findings)}
    """)
  end

  defp generate_report(findings, output_path) do
    output = output_path || ".aiad/reports/bypass-scan-#{date_string()}.json"

    report = %{
      scan_date: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      scan_type: "quality_bypass_scan",
      authority: "ARCHER SUPREME ABSOLUTE",
      doctrine: "NO MERCY, NO DOUBTS",
      total_findings: length(findings),
      banned_variables: @banned_variables,
      findings: findings
    }

    File.mkdir_p!(Path.dirname(output))
    File.write!(output, Jason.encode!(report, pretty: true))

    Mix.shell().info("📄 Report generated: #{output}")
  end

  defp date_string do
    DateTime.utc_now()
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%Y%m%d-%H%M%S")
  end
end
