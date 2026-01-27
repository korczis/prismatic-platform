defmodule Mix.Tasks.Docs.Enforce do
  @moduledoc """
  Runs full documentation enforcement check for CI/CD.

  This task performs comprehensive documentation validation and returns
  a pass/fail verdict suitable for CI/CD pipeline integration. It combines
  all documentation checks into a single enforcement gate.

  ## Usage

      # Run full enforcement
      mix docs.enforce

      # Quick mode (skip external link checks)
      mix docs.enforce --quick

      # Strict mode (treat warnings as errors)
      mix docs.enforce --strict

  ## Options

    * `--quick` - Skip slow checks (external links)
    * `--strict` - Treat warnings as errors
    * `--format` - Output format: text, json (default: text)
    * `--report` - Generate detailed report file

  ## Enforcement Checks

  1. **File Presence** - Required files exist (README.md, CLAUDE.md)
  2. **Content Validation** - Required sections present
  3. **Link Integrity** - Internal links are valid
  4. **Hierarchical Structure** - Proper cross-references

  ## Exit Codes

    * 0 - All documentation requirements met
    * 1 - Documentation requirements not met

  ## Integration

  This task is designed for use in:
  - Pre-commit hooks
  - CI/CD pipelines
  - Quality gates

  Example GitLab CI usage:

      docs_enforcement:
        stage: quality
        script:
          - mix docs.enforce --strict
  """

  use Mix.Task

  @shortdoc "Runs full documentation enforcement check for CI/CD"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          quick: :boolean,
          strict: :boolean,
          format: :string,
          report: :string
        ],
        aliases: [q: :quick, s: :strict, f: :format, r: :report]
      )

    quick = Keyword.get(opts, :quick, false)
    strict = Keyword.get(opts, :strict, false)
    format = Keyword.get(opts, :format, "text")
    report_file = Keyword.get(opts, :report, nil)

    start_time = System.monotonic_time(:millisecond)

    # Print header
    if format == "text" do
      Mix.shell().info("")
      Mix.shell().info("=================================================================")
      Mix.shell().info("PRISMATIC DOCUMENTATION ENFORCEMENT")
      Mix.shell().info("NO MERCY, NO DOUBTS")
      Mix.shell().info("=================================================================")
      Mix.shell().info("")

      if quick do
        Mix.shell().info("Mode: QUICK (skipping slow checks)")
      end

      if strict do
        Mix.shell().info("Mode: STRICT (warnings = errors)")
      end

      Mix.shell().info("")
    end

    # Run all checks
    results = run_all_checks(quick)

    # Calculate verdict
    {verdict, issues} = calculate_verdict(results, strict)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Output results
    case format do
      "json" ->
        output_json(results, verdict, issues, duration_ms)

      _ ->
        output_text(results, verdict, issues, duration_ms)
    end

    # Generate report if requested
    if report_file do
      generate_report(report_file, results, verdict, issues, duration_ms)
    end

    # Exit with appropriate code
    if verdict == :pass do
      System.halt(0)
    else
      System.halt(1)
    end
  end

  defp run_all_checks(quick) do
    checks = %{}

    # Check 1: Documentation coverage
    {:ok, coverage} = PrismaticTooling.Docs.coverage_stats()
    checks = Map.put(checks, :coverage, coverage)

    # Check 2: Validation
    {:ok, validation} = PrismaticTooling.Docs.validate_all(check_links: not quick)
    checks = Map.put(checks, :validation, validation)

    # Check 3: Hierarchical links
    {:ok, hierarchy} = PrismaticTooling.Docs.LinkChecker.check_hierarchical_links()
    checks = Map.put(checks, :hierarchy, hierarchy)

    # Check 4: Link integrity (unless quick mode)
    checks =
      if quick do
        checks
      else
        {:ok, links} = PrismaticTooling.Docs.validate_links(check_external: false)
        Map.put(checks, :links, links)
      end

    checks
  end

  defp calculate_verdict(results, strict) do
    issues = []

    # Check coverage threshold (95% required)
    coverage = results.coverage
    issues =
      if coverage.coverage_percentage < 95.0 do
        [
          %{
            type: :coverage,
            severity: :error,
            message: "Coverage #{Float.round(coverage.coverage_percentage, 1)}% is below 95% threshold"
          }
          | issues
        ]
      else
        issues
      end

    # Check validation errors
    validation = results.validation
    error_count = Enum.count(validation, fn r -> r.status == :error end)
    warning_count = Enum.count(validation, fn r -> r.status == :warning end)

    issues =
      if error_count > 0 do
        [
          %{
            type: :validation,
            severity: :error,
            message: "#{error_count} apps have documentation errors"
          }
          | issues
        ]
      else
        issues
      end

    issues =
      if strict and warning_count > 0 do
        [
          %{
            type: :validation,
            severity: :error,
            message: "#{warning_count} apps have documentation warnings (strict mode)"
          }
          | issues
        ]
      else
        issues
      end

    # Check hierarchical compliance
    hierarchy = results.hierarchy
    issues =
      if hierarchy.non_compliant_apps > 0 do
        [
          %{
            type: :hierarchy,
            severity: :warning,
            message: "#{hierarchy.non_compliant_apps} apps have hierarchical link issues"
          }
          | issues
        ]
      else
        issues
      end

    # Check broken links (if available)
    issues =
      if Map.has_key?(results, :links) do
        links = results.links

        if links.broken_links > 0 do
          [
            %{
              type: :links,
              severity: :error,
              message: "#{links.broken_links} broken links found"
            }
            | issues
          ]
        else
          issues
        end
      else
        issues
      end

    # Determine verdict
    has_errors = Enum.any?(issues, fn i -> i.severity == :error end)
    verdict = if has_errors, do: :fail, else: :pass

    {verdict, Enum.reverse(issues)}
  end

  defp output_text(results, verdict, issues, duration_ms) do
    coverage = results.coverage
    validation = results.validation
    hierarchy = results.hierarchy

    # Print check results
    Mix.shell().info("Check Results:")
    Mix.shell().info("")

    # Coverage
    coverage_status = if coverage.coverage_percentage >= 95.0, do: "[OK]", else: "[FAIL]"
    Mix.shell().info("  #{coverage_status} Coverage: #{Float.round(coverage.coverage_percentage, 1)}%")
    Mix.shell().info("        - README.md: #{Float.round(coverage.readme_coverage, 1)}%")
    Mix.shell().info("        - CLAUDE.md: #{Float.round(coverage.claude_coverage, 1)}%")
    Mix.shell().info("")

    # Validation
    error_count = Enum.count(validation, fn r -> r.status == :error end)
    warning_count = Enum.count(validation, fn r -> r.status == :warning end)
    ok_count = Enum.count(validation, fn r -> r.status == :ok end)

    validation_status = if error_count == 0, do: "[OK]", else: "[FAIL]"
    Mix.shell().info("  #{validation_status} Validation: #{ok_count}/#{length(validation)} apps passed")
    Mix.shell().info("        - Errors: #{error_count}")
    Mix.shell().info("        - Warnings: #{warning_count}")
    Mix.shell().info("")

    # Hierarchy
    hierarchy_status = if hierarchy.non_compliant_apps == 0, do: "[OK]", else: "[WARN]"
    Mix.shell().info("  #{hierarchy_status} Hierarchy: #{hierarchy.compliant_apps}/#{hierarchy.total_apps} compliant")
    Mix.shell().info("")

    # Links (if available)
    if Map.has_key?(results, :links) do
      links = results.links
      links_status = if links.broken_links == 0, do: "[OK]", else: "[FAIL]"
      Mix.shell().info("  #{links_status} Links: #{links.valid_links}/#{links.total_links} valid")
      Mix.shell().info("        - Broken: #{links.broken_links}")
      Mix.shell().info("")
    end

    # Print issues
    if length(issues) > 0 do
      Mix.shell().info("")
      Mix.shell().info("Issues Found:")
      Mix.shell().info("")

      for issue <- issues do
        icon = if issue.severity == :error, do: "[X]", else: "[~]"
        Mix.shell().info("  #{icon} [#{issue.type}] #{issue.message}")
      end
    end

    # Print verdict
    Mix.shell().info("")
    Mix.shell().info("=================================================================")

    if verdict == :pass do
      Mix.shell().info("VERDICT: PASS")
    else
      Mix.shell().error("VERDICT: FAIL")
    end

    Mix.shell().info("Duration: #{duration_ms}ms")
    Mix.shell().info("=================================================================")
  end

  defp output_json(results, verdict, issues, duration_ms) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      verdict: verdict,
      duration_ms: duration_ms,
      issues: issues,
      coverage: %{
        total_apps: results.coverage.total_apps,
        compliant_apps: results.coverage.apps_compliant,
        coverage_percentage: Float.round(results.coverage.coverage_percentage, 2),
        readme_coverage: Float.round(results.coverage.readme_coverage, 2),
        claude_coverage: Float.round(results.coverage.claude_coverage, 2)
      },
      validation: %{
        errors: Enum.count(results.validation, fn r -> r.status == :error end),
        warnings: Enum.count(results.validation, fn r -> r.status == :warning end),
        passed: Enum.count(results.validation, fn r -> r.status == :ok end)
      },
      hierarchy: %{
        total_apps: results.hierarchy.total_apps,
        compliant_apps: results.hierarchy.compliant_apps,
        compliance_percentage: Float.round(results.hierarchy.compliance_percentage, 2)
      }
    }

    json = Jason.encode!(output, pretty: true)
    Mix.shell().info(json)
  end

  defp generate_report(file_path, results, verdict, issues, duration_ms) do
    report = """
    # Documentation Enforcement Report

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Verdict**: #{if verdict == :pass, do: "PASS", else: "FAIL"}
    **Duration**: #{duration_ms}ms

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total Apps | #{results.coverage.total_apps} |
    | Coverage | #{Float.round(results.coverage.coverage_percentage, 1)}% |
    | README.md | #{Float.round(results.coverage.readme_coverage, 1)}% |
    | CLAUDE.md | #{Float.round(results.coverage.claude_coverage, 1)}% |
    | Validation Errors | #{Enum.count(results.validation, fn r -> r.status == :error end)} |
    | Hierarchical Compliance | #{Float.round(results.hierarchy.compliance_percentage, 1)}% |

    ## Issues

    #{format_issues_for_report(issues)}

    ## Missing Documentation

    #{format_missing_for_report(results.coverage.missing_files)}

    ---
    Generated by Prismatic Documentation Enforcement System
    """

    File.write!(file_path, report)
    Mix.shell().info("Report generated: #{file_path}")
  end

  defp format_issues_for_report([]), do: "No issues found."

  defp format_issues_for_report(issues) do
    issues
    |> Enum.map(fn issue ->
      "- **[#{issue.severity}]** [#{issue.type}] #{issue.message}"
    end)
    |> Enum.join("\n")
  end

  defp format_missing_for_report([]), do: "All documentation files present."

  defp format_missing_for_report(missing) do
    missing
    |> Enum.map(fn m ->
      "- **#{m.app}**: #{Enum.join(m.files, ", ")}"
    end)
    |> Enum.join("\n")
  end
end
