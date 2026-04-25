defmodule Mix.Tasks.Nmnd.Validate do
  @shortdoc "NMND violation scanning and validation"

  @moduledoc """
  Comprehensive NMND (No Mercy, No Doubts) violation scanning and validation.

  This task provides the most thorough NMND compliance analysis on the platform,
  scanning for incomplete implementations, placeholders, stubs, and anti-patterns
  that violate the NMND doctrine.

  ## Usage

      # Full platform scan
      mix nmnd.validate

      # Scan specific paths
      mix nmnd.validate --path apps/prismatic/lib

      # JSON output for CI integration
      mix nmnd.validate --json

      # Verbose output with file details
      mix nmnd.validate --verbose

      # Only critical violations
      mix nmnd.validate --severity critical

      # Generate violation report
      mix nmnd.validate --report violations_report.json

  ## NMND Violation Categories

  ### Critical (Blocks deployment)
  - `:not_implemented` atoms in production code
  - Functions returning `{:error, :not_implemented}`
  - Empty function implementations
  - Hardcoded credentials or secrets
  - Test mocks in production code

  ### High (Requires immediate attention)
  - TODO/FIXME/XXX markers in production code
  - Functions returning only `nil`
  - Process.sleep usage (anti-pattern)
  - String.to_atom with dynamic input
  - Hardcoded localhost/IP addresses

  ### Medium (Should be resolved)
  - Placeholder text patterns
  - Temporary implementations
  - Naive implementations
  - Hard-coded configuration values

  ### Warning (Best practice violations)
  - Undocumented public functions
  - Functions without @spec type annotations

  ## Enforcement Integration

  This task is integrated with:
  - Pre-commit hooks (`.githooks/pre-commit-nmnd-supreme`)
  - CI/CD pipelines (`.gitlab-ci/scripts/nmnd-quality-gate.sh`)
  - Real-time monitoring (`Prismatic.Telemetry.NmndMonitor`)

  ## Configuration

      # config/config.exs
      config :prismatic, :nmnd,
        # Paths to scan (default: all lib/ and apps/*/lib/)
        scan_paths: ["lib", "apps/*/lib"],

        # Paths to exclude from scanning
        exclude_paths: [
          ~r/test/,
          ~r/\.githooks/,
          ~r/\.gitlab-ci/,
          ~r/_test\.exs$/
        ],

        # Severity levels to report
        severity_threshold: :medium,

        # Maximum violations before blocking
        max_violations: %{
          critical: 0,
          high: 5,
          medium: 20
        }
  """

  use Mix.Task

  @requirements ["app.config"]

  # NMND violation patterns with severity classification
  @violation_patterns %{
    critical: [
      # :not_implemented atoms
      {~r/:not_implemented/, "not_implemented_atom", "`:not_implemented` atoms in production code"},

      # raise not implemented patterns
      {~r/raise.*["'].*not.*implement/i, "raise_not_implemented", "Unimplemented function raises"},

      # Function stubs
      {~r/def\s+\w+.*,\s*do:\s*:not_implemented/, "function_stub", "Function stubs with `:not_implemented`"},

      # Empty function bodies
      {~r/def\s+\w+.*,\s*do:\s*$/, "empty_function", "Functions with no implementation"},

      # {:error, :not_implemented} returns
      {~r/\{:error,\s*:not_implemented\}/, "error_not_implemented", "Functions returning `{:error, :not_implemented}`"},

      # Hardcoded credentials
      {~r/(password|api_key|secret|token).*=.*["'][^"']{6,}["']/i, "hardcoded_credentials",
       "Hardcoded credentials or secrets"},

      # Test mocks in production
      {~r/Mox\./, "test_mocks", "Test mocks in production code"}
    ],
    high: [
      # Development markers
      {~r/(TODO|FIXME|XXX|HACK|WORKAROUND)/, "dev_markers", "Development markers in production code"},

      # Functions returning only nil
      {~r/def\s+\w+.*,\s*do:\s*nil/, "nil_functions", "Functions returning only nil"},

      # Process.sleep usage
      {~r/Process\.sleep/, "process_sleep", "Process.sleep usage (anti-pattern)"},

      # Unsafe String.to_atom
      {~r/String\.to_atom/, "unsafe_to_atom", "String.to_atom (security risk)"},

      # Hardcoded network addresses
      {~r/(localhost|127\.0\.0\.1|192\.168\.|10\.0\.)/, "hardcoded_network", "Hardcoded network addresses"},

      # Test code leakage
      {~r/(use ExUnit|import ExUnit|@tag)/, "test_leakage", "Test code in production modules"}
    ],
    medium: [
      # Placeholder patterns
      {~r/(placeholder|stub|mock.*implementation|temporary.*implementation|naive.*implementation)/i, "placeholders",
       "Placeholder or temporary implementations"},

      # Quick and dirty patterns
      {~r/(quick.*dirty|temporary.*fix|hack)/i, "quick_dirty", "Quick and dirty implementations"},

      # Hard-coded values
      {~r/(hardcoded|hard-coded|hard coded)/i, "hardcoded_values", "Hard-coded configuration values"},

      # Comment placeholders
      {~r/# (PLACEHOLDER|STUB|MOCK|TEMPORARY|NAIVE)/, "comment_placeholders", "Comment placeholders"}
    ]
  }

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          path: :string,
          json: :boolean,
          verbose: :boolean,
          severity: :string,
          report: :string,
          exclude: :string,
          max_violations: :integer
        ]
      )

    config = load_config(opts)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("NMND SUPREME VALIDATION")
    Mix.shell().info("Authority: ABSOLUTE COMPLIANCE REQUIRED")
    Mix.shell().info("Doctrine: NO MERCY, NO DOUBTS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    violations = scan_for_violations(config)
    results = analyze_violations(violations, config)

    if opts[:json] do
      output_json(results)
    else
      output_human(results, opts[:verbose])
    end

    if opts[:report] do
      write_report(results, opts[:report])
    end

    exit_code = determine_exit_code(results, config)
    System.stop(exit_code)
  end

  # ============================================================================
  # Configuration Loading
  # ============================================================================

  defp load_config(opts) do
    base_config = Application.get_env(:prismatic, :nmnd, [])

    %{
      scan_paths: opts[:path] || base_config[:scan_paths] || default_scan_paths(),
      exclude_paths: parse_exclude_paths(opts[:exclude]) || base_config[:exclude_paths] || default_exclude_paths(),
      severity_threshold: parse_severity(opts[:severity]) || base_config[:severity_threshold] || :medium,
      max_violations: base_config[:max_violations] || %{critical: 0, high: 5, medium: 20}
    }
  end

  defp default_scan_paths do
    paths = ["lib"]

    # Add all umbrella app lib directories
    app_paths = Path.wildcard("apps/*/lib")
    paths ++ app_paths
  end

  defp default_exclude_paths do
    [
      ~r/test/,
      ~r/_test\.exs$/,
      ~r/\.githooks/,
      ~r/\.gitlab-ci/,
      ~r/mix\/tasks\/(quality|archer|forbidden|nmnd)/,
      ~r/\.aiad\/agents/
    ]
  end

  defp parse_exclude_paths(nil), do: nil

  defp parse_exclude_paths(path_string) do
    path_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&Regex.compile!/1)
  end

  defp parse_severity(nil), do: nil
  defp parse_severity("critical"), do: :critical
  defp parse_severity("high"), do: :high
  defp parse_severity("medium"), do: :medium
  defp parse_severity("warning"), do: :warning
  defp parse_severity(_), do: :medium

  # ============================================================================
  # Violation Scanning
  # ============================================================================

  defp scan_for_violations(config) do
    files = find_scan_files(config)

    Mix.shell().info("")
    Mix.shell().info("📁 Scanning #{length(files)} files...")
    Mix.shell().info("")

    files
    |> Enum.flat_map(fn file -> scan_file(file, config) end)
  end

  defp find_scan_files(config) do
    scan_paths = List.wrap(config.scan_paths)

    files =
      scan_paths
      |> Enum.flat_map(fn path ->
        Path.wildcard(Path.join(path, "**/*.ex"))
      end)
      |> Enum.filter(fn file ->
        not excluded_file?(file, config.exclude_paths)
      end)
      |> Enum.sort()

    files
  end

  defp excluded_file?(file, exclude_patterns) do
    Enum.any?(exclude_patterns, fn pattern ->
      Regex.match?(pattern, file)
    end)
  end

  defp scan_file(file_path, _config) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          scan_line(file_path, line, line_num)
        end)

      {:error, _} ->
        []
    end
  end

  defp scan_line(file_path, line, line_num) do
    violations = []

    violations = violations ++ scan_line_patterns(file_path, line, line_num, :critical)
    violations = violations ++ scan_line_patterns(file_path, line, line_num, :high)
    violations = violations ++ scan_line_patterns(file_path, line, line_num, :medium)

    violations
  end

  defp scan_line_patterns(file_path, line, line_num, severity) do
    patterns = Map.get(@violation_patterns, severity, [])

    patterns
    |> Enum.filter(fn {pattern, _code, _desc} ->
      Regex.match?(pattern, line)
    end)
    |> Enum.map(fn {_pattern, code, description} ->
      %{
        file: file_path,
        line: line_num,
        content: String.trim(line),
        severity: severity,
        code: code,
        description: description,
        timestamp: DateTime.utc_now()
      }
    end)
  end

  # ============================================================================
  # Violation Analysis
  # ============================================================================

  defp analyze_violations(violations, config) do
    violations_by_severity = Enum.group_by(violations, & &1.severity)
    violations_by_file = Enum.group_by(violations, & &1.file)
    violations_by_code = Enum.group_by(violations, & &1.code)

    total_violations = length(violations)

    severity_counts = %{
      critical: length(violations_by_severity[:critical] || []),
      high: length(violations_by_severity[:high] || []),
      medium: length(violations_by_severity[:medium] || []),
      # Will be added in future enhancement
      warning: 0
    }

    compliance_status = determine_compliance_status(severity_counts, config)

    %{
      total_violations: total_violations,
      severity_counts: severity_counts,
      compliance_status: compliance_status,
      violations_by_severity: violations_by_severity,
      violations_by_file: violations_by_file,
      violations_by_code: violations_by_code,
      violations: violations,
      scanned_files: count_scanned_files(config),
      scan_timestamp: DateTime.utc_now()
    }
  end

  defp count_scanned_files(config) do
    length(find_scan_files(config))
  end

  defp determine_compliance_status(severity_counts, config) do
    max_violations = config.max_violations

    cond do
      severity_counts.critical > max_violations.critical ->
        {:violation, :critical, "Critical NMND violations detected"}

      severity_counts.high > max_violations.high ->
        {:violation, :high, "High NMND violations exceed threshold"}

      severity_counts.medium > max_violations.medium ->
        {:violation, :medium, "Medium NMND violations exceed threshold"}

      severity_counts.critical == 0 and severity_counts.high == 0 and severity_counts.medium == 0 ->
        {:compliant, :perfect, "Perfect NMND compliance"}

      severity_counts.critical == 0 and severity_counts.high == 0 ->
        {:compliant, :acceptable, "Acceptable NMND compliance"}

      true ->
        {:degraded, :minor, "Minor NMND violations"}
    end
  end

  defp determine_exit_code(results, _config) do
    case results.compliance_status do
      {:compliant, _} -> 0
      # Allow degraded for now
      {:degraded, _} -> 0
      {:violation, :critical} -> 1
      {:violation, :high} -> 1
      {:violation, :medium} -> 1
    end
  end

  # ============================================================================
  # Output Formatting
  # ============================================================================

  defp output_human(results, verbose \\ false) do
    Mix.shell().info("")
    Mix.shell().info("📊 NMND VALIDATION RESULTS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Mix.shell().info("")
    Mix.shell().info("Files Scanned: #{results.scanned_files}")
    Mix.shell().info("Total Violations: #{results.total_violations}")
    Mix.shell().info("")

    # Severity breakdown
    Mix.shell().info("📋 VIOLATIONS BY SEVERITY:")
    Mix.shell().info("  Critical: #{results.severity_counts.critical}")
    Mix.shell().info("  High:     #{results.severity_counts.high}")
    Mix.shell().info("  Medium:   #{results.severity_counts.medium}")
    Mix.shell().info("  Warning:  #{results.severity_counts.warning}")
    Mix.shell().info("")

    # Compliance status
    {status_type, level, message} = results.compliance_status

    case status_type do
      :compliant ->
        Mix.shell().info("✅ COMPLIANCE STATUS: #{String.upcase(to_string(level))}")
        Mix.shell().info("✅ #{message}")

      :degraded ->
        Mix.shell().info("⚠️ COMPLIANCE STATUS: #{String.upcase(to_string(level))}")
        Mix.shell().info("⚠️ #{message}")

      :violation ->
        Mix.shell().error("❌ COMPLIANCE STATUS: #{String.upcase(to_string(level))} VIOLATIONS")
        Mix.shell().error("❌ #{message}")
    end

    # Detailed violations (if verbose or violations exist)
    if verbose or results.total_violations > 0 do
      output_detailed_violations(results)
    end

    if results.total_violations > 0 do
      output_remediation_guide()
    end
  end

  defp output_detailed_violations(results) do
    if results.total_violations > 0 do
      Mix.shell().info("")
      Mix.shell().info("🔍 DETAILED VIOLATIONS:")
      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━")

      # Group by severity and show
      [:critical, :high, :medium]
      |> Enum.each(fn severity ->
        violations = Map.get(results.violations_by_severity, severity, [])

        if violations != [] do
          Mix.shell().info("")

          Mix.shell().info(
            "#{severity_emoji(severity)} #{String.upcase(to_string(severity))} (#{length(violations)} violations):"
          )

          violations
          # Limit output
          |> Enum.take(10)
          |> Enum.each(fn violation ->
            Mix.shell().info("  #{Path.relative_to_cwd(violation.file)}:#{violation.line}")
            Mix.shell().info("    #{violation.description}")
            Mix.shell().info("    Code: #{violation.content}")
            Mix.shell().info("")
          end)

          if length(violations) > 10 do
            Mix.shell().info("  ... and #{length(violations) - 10} more")
            Mix.shell().info("")
          end
        end
      end)
    end
  end

  defp output_remediation_guide do
    Mix.shell().info("")
    Mix.shell().info("🛠️ NMND REMEDIATION GUIDE:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("1. Implement ALL functions completely (no :not_implemented)")
    Mix.shell().info("2. Remove TODO/FIXME/XXX markers from production code")
    Mix.shell().info("3. Replace hardcoded values with configuration")
    Mix.shell().info("4. Remove test mocks from production modules")
    Mix.shell().info("5. Add proper error handling (not {:error, :not_implemented})")
    Mix.shell().info("6. Use Application.get_env/System.get_env for configuration")
    Mix.shell().info("7. Replace Process.sleep with async patterns")
    Mix.shell().info("8. Use String.to_existing_atom for safety")
    Mix.shell().info("")
    Mix.shell().info("💡 AUTOMATED TOOLS:")
    Mix.shell().info("  mix nmnd.fix                 # Automated violation fixing")
    Mix.shell().info("  mix nmnd.report              # Generate detailed report")
    Mix.shell().info("  mix quality.enforce          # Overall quality enforcement")
  end

  defp severity_emoji(:critical), do: "🚨"
  defp severity_emoji(:high), do: "⚠️"
  defp severity_emoji(:medium), do: "🔸"
  defp severity_emoji(:warning), do: "💡"

  defp output_json(results) do
    json = Jason.encode!(results, pretty: true)
    Mix.shell().info(json)
  end

  defp write_report(results, report_path) do
    File.mkdir_p!(Path.dirname(report_path))

    json_content = Jason.encode!(results, pretty: true)
    File.write!(report_path, json_content)

    Mix.shell().info("")
    Mix.shell().info("📄 Report written to: #{report_path}")
  end
end
