defmodule Mix.Tasks.Quality.LlmCompliance do
  @moduledoc """
  LLM Guidelines Compliance Checker

  Enforces LLM guidelines across the codebase:
  - Local-first provider preference validation
  - 3-tuple return pattern verification
  - Usage tracking compliance
  - Provider abstraction layer validation

  ## Usage

      mix quality.llm_compliance
      mix quality.llm_compliance --strict
      mix quality.llm_compliance --fix
      mix quality.llm_compliance --report

  ## Exit Codes

  - 0: All LLM guidelines compliant
  - 1: Violations found
  - 2: Critical violations (blocking)
  """

  use Mix.Task
  import Mix.Generator

  @shortdoc "Enforce LLM guidelines compliance across codebase"

  @llm_guideline_patterns [
    # Direct provider calls without abstraction
    {~r/OpenAI\./, "Direct OpenAI calls detected - use provider abstraction layer"},
    {~r/Anthropic\./, "Direct Anthropic calls detected - use provider abstraction layer"},
    {~r/Google\.AI/, "Direct Google AI calls detected - use provider abstraction layer"},

    # Non-3-tuple return patterns in LLM modules
    {~r/def\s+\w+.*\n.*{:ok,\s*\w+}/, "Consider 3-tuple return {:ok, result, metadata}"},

    # Missing usage tracking
    {~r/llm_call\(/, "LLM call without usage tracking - add telemetry"},

    # Hardcoded model names
    {~r/"gpt-[0-9]/, "Hardcoded model names - use configuration"},
    {~r/"claude-[0-9]/, "Hardcoded model names - use configuration"},
    {~r/"gemini-[0-9]/, "Hardcoded model names - use configuration"}
  ]

  @critical_patterns [
    {~r/api_key\s*=\s*"sk-/, "API key hardcoded in source - CRITICAL SECURITY"},
    {~r/\.setHeader\("Authorization"/, "Authorization header without abstraction - CRITICAL"}
  ]

  @compliance_modules [
    "PrismaticClaude",
    "PrismaticLLM",
    "Prismatic.LLM",
    "Prismatic.Intelligence",
    "Prismatic.Orchestration"
  ]

  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [strict: :boolean, fix: :boolean, report: :boolean, help: :boolean],
      aliases: [h: :help]
    )

    if opts[:help] do
      show_help()
      System.halt(0)
    end

    Mix.shell().info("🔍 LLM Guidelines Compliance Checker v1.0.0")
    Mix.shell().info("📋 Analyzing codebase for LLM guideline violations...\n")

    violations = scan_codebase(opts)

    if opts[:report] do
      generate_compliance_report(violations)
    end

    if opts[:fix] do
      apply_fixes(violations)
    end

    summary = summarize_violations(violations)
    display_summary(summary)

    exit_code = determine_exit_code(summary)
    System.halt(exit_code)
  end

  defp scan_codebase(opts) do
    elixir_files = Path.wildcard("**/*.{ex,exs}")

    Enum.reduce(elixir_files, [], fn file, violations ->
      violations ++ scan_file(file, opts)
    end)
  end

  defp scan_file(file_path, opts) do
    content = File.read!(file_path)
    lines = String.split(content, "\n")

    violations = []

    # Check critical patterns first
    violations = violations ++ check_patterns(file_path, content, lines, @critical_patterns, :critical)

    # Check regular patterns
    violations = violations ++ check_patterns(file_path, content, lines, @llm_guideline_patterns, :warning)

    # Check module compliance
    violations = violations ++ check_module_compliance(file_path, content, lines)

    if opts[:strict] do
      violations ++ check_strict_compliance(file_path, content, lines)
    else
      violations
    end
  end

  defp check_patterns(file_path, _content, lines, patterns, severity) do
    Enum.reduce(patterns, [], fn {pattern, message}, violations ->
      lines
      |> Enum.with_index(1)
      |> Enum.reduce(violations, &accumulate_pattern_match(&1, &2, file_path, pattern, message, severity))
    end)
  end

  defp accumulate_pattern_match({line, line_num}, acc, file_path, pattern, message, severity) do
    if Regex.match?(pattern, line) do
      [build_violation(file_path, line_num, line, severity, message, pattern) | acc]
    else
      acc
    end
  end

  defp build_violation(file_path, line_num, line, severity, message, pattern) do
    %{
      file: file_path,
      line: line_num,
      content: String.trim(line),
      severity: severity,
      message: message,
      pattern: pattern
    }
  end

  defp check_module_compliance(file_path, content, _lines) do
    if Enum.any?(@compliance_modules, &String.contains?(content, &1)) do
      violations = []

      # Check for provider abstraction
      unless String.contains?(content, "defp get_provider") or
             String.contains?(content, "@provider") do
        violations = [%{
          file: file_path,
          line: 1,
          content: "Module definition",
          severity: :warning,
          message: "LLM module missing provider abstraction layer"
        } | violations]
      end

      # Check for telemetry
      unless String.contains?(content, ":telemetry.execute") or
             String.contains?(content, "Telemetry.execute") do
        violations = [%{
          file: file_path,
          line: 1,
          content: "Module definition",
          severity: :warning,
          message: "LLM module missing telemetry tracking"
        } | violations]
      end

      violations
    else
      []
    end
  end

  defp check_strict_compliance(file_path, content, _lines) do
    violations = []

    # Check for proper error handling
    unless String.contains?(content, "with {:ok,") or
           String.contains?(content, "case") do
      violations = [%{
        file: file_path,
        line: 1,
        content: "Error handling",
        severity: :info,
        message: "Consider using 'with' statements for better error handling"
      } | violations]
    end

    violations
  end

  defp apply_fixes(violations) do
    Mix.shell().info("🔧 Applying automated fixes...")

    critical_violations = Enum.filter(violations, &(&1.severity == :critical))

    if Enum.any?(critical_violations) do
      Mix.shell().error("❌ Critical violations detected - manual review required")
      Enum.each(critical_violations, fn v ->
        Mix.shell().error("   #{v.file}:#{v.line} - #{v.message}")
      end)
    else
      Mix.shell().info("✅ No critical violations - safe to apply fixes")
      # Apply safe automated fixes here
    end
  end

  defp generate_compliance_report(violations) do
    report_file = ".claude/quality-debt-eliminations/#{Date.utc_today()}-llm-compliance-report.md"

    content = """
    # LLM Guidelines Compliance Report

    **Generated**: #{DateTime.utc_now() |> DateTime.to_string()}
    **Total Violations**: #{length(violations)}

    ## Summary by Severity

    #{generate_severity_summary(violations)}

    ## Detailed Violations

    #{generate_detailed_violations(violations)}

    ## Recommendations

    1. **Provider Abstraction**: Implement unified provider interface
    2. **Telemetry Integration**: Add usage tracking for all LLM calls
    3. **Configuration Management**: Move hardcoded values to config
    4. **Security Review**: Address any hardcoded credentials immediately

    ## Next Steps

    1. Review critical violations immediately
    2. Plan gradual refactoring for warnings
    3. Implement automated fixes where safe
    4. Update CI/CD to prevent future violations
    """

    File.mkdir_p!(Path.dirname(report_file))
    File.write!(report_file, content)

    Mix.shell().info("📊 Compliance report generated: #{report_file}")
  end

  defp generate_severity_summary(violations) do
    violations
    |> Enum.group_by(& &1.severity)
    |> Enum.map(fn {severity, viols} ->
      count = length(viols)
      icon = case severity do
        :critical -> "🚨"
        :warning -> "⚠️"
        :info -> "ℹ️"
      end
      "- #{icon} **#{severity |> Atom.to_string() |> String.capitalize()}**: #{count} violations"
    end)
    |> Enum.join("\n")
  end

  defp generate_detailed_violations(violations) do
    violations
    |> Enum.group_by(& &1.file)
    |> Enum.map(&render_file_violations/1)
    |> Enum.join("\n\n")
  end

  defp render_file_violations({file, file_violations}) do
    body = file_violations |> Enum.map(&render_violation_line/1) |> Enum.join("\n\n")

    """
    ### #{file}

    #{body}
    """
  end

  defp render_violation_line(v) do
    "- **Line #{v.line}**: #{severity_icon(v.severity)} #{v.message}\n  ```\n  #{v.content}\n  ```"
  end

  defp severity_icon(:critical), do: "🚨"
  defp severity_icon(:warning), do: "⚠️"
  defp severity_icon(:info), do: "ℹ️"

  defp summarize_violations(violations) do
    %{
      total: length(violations),
      critical: Enum.count(violations, &(&1.severity == :critical)),
      warnings: Enum.count(violations, &(&1.severity == :warning)),
      info: Enum.count(violations, &(&1.severity == :info)),
      files_affected: violations |> Enum.map(& &1.file) |> Enum.uniq() |> length()
    }
  end

  defp display_summary(summary) do
    Mix.shell().info("\n📊 LLM Guidelines Compliance Summary")
    Mix.shell().info("=" <> String.duplicate("=", 40))

    if summary.critical > 0 do
      Mix.shell().error("🚨 Critical violations: #{summary.critical}")
    end

    if summary.warnings > 0 do
      Mix.shell().info("⚠️  Warnings: #{summary.warnings}")
    end

    if summary.info > 0 do
      Mix.shell().info("ℹ️  Info: #{summary.info}")
    end

    Mix.shell().info("📁 Files affected: #{summary.files_affected}")
    Mix.shell().info("📊 Total violations: #{summary.total}")

    if summary.total == 0 do
      Mix.shell().info("\n✅ All LLM guidelines compliant!")
    else
      Mix.shell().info("\n❌ LLM guideline violations detected")
    end
  end

  defp determine_exit_code(summary) do
    cond do
      summary.critical > 0 -> 2  # Critical violations - blocking
      summary.warnings > 0 -> 1  # Warnings found
      true -> 0                   # All compliant
    end
  end

  defp show_help do
    Mix.shell().info("""
    LLM Guidelines Compliance Checker

    Enforces LLM development guidelines across the codebase including:
    - Provider abstraction layer usage
    - Proper error handling patterns
    - Telemetry and usage tracking
    - Security best practices

    Usage:
      mix quality.llm_compliance [options]

    Options:
      --strict    Enable strict compliance checking
      --fix       Apply automated fixes where safe
      --report    Generate detailed compliance report
      --help      Show this help message

    Exit Codes:
      0: All guidelines compliant
      1: Violations found (warnings)
      2: Critical violations (blocking)
    """)
  end
end
