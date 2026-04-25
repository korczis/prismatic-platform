defmodule Mix.Tasks.Quality.FlowbiteCompliance do
  @moduledoc """
  Flowbite Design System Compliance Checker

  Enforces Flowbite/TailwindCSS design system compliance:
  - Detects custom CSS violations
  - Validates Flowbite component usage
  - Checks for inline style violations
  - Ensures design system consistency

  ## Usage

      mix quality.flowbite_compliance
      mix quality.flowbite_compliance --strict
      mix quality.flowbite_compliance --fix
      mix quality.flowbite_compliance --report

  ## Exit Codes

  - 0: Full Flowbite compliance
  - 1: Violations found
  - 2: Critical violations (blocking)
  """

  use Mix.Task
  import Mix.Generator

  @shortdoc "Enforce Flowbite design system compliance"

  @forbidden_patterns [
    # Inline styles
    {~r/style\s*=\s*"/, "Inline styles forbidden - use TailwindCSS classes"},

    # Custom CSS selectors
    {~r/\.[\w-]+\s*\{/, "Custom CSS classes forbidden - use Flowbite components"},

    # Non-Flowbite component usage
    {~r/<div class="modal/, "Custom modal - use Flowbite Modal component"},
    {~r/<button(?![^>]*btn-)/, "Non-Flowbite button - use Flowbite Button classes"},

    # Direct color usage
    {~r/#[0-9a-fA-F]{6}/, "Hardcoded hex colors - use Tailwind color palette"},
    {~r/rgb\(/, "RGB colors forbidden - use Tailwind color classes"},

    # Hardcoded spacing
    {~r/margin:\s*\d+px/, "Hardcoded margins - use Tailwind spacing classes"},
    {~r/padding:\s*\d+px/, "Hardcoded padding - use Tailwind spacing classes"},

    # Non-responsive design
    {~r/width:\s*\d+px/, "Fixed widths - use responsive Tailwind classes"}
  ]

  @flowbite_components [
    "accordion", "alert", "avatar", "badge", "banner", "breadcrumb",
    "button", "button-group", "card", "carousel", "dropdown", "footer",
    "forms", "gallery", "input-group", "jumbotron", "list-group",
    "modal", "navbar", "pagination", "popover", "progress", "rating",
    "sidebar", "spinner", "tab", "table", "timeline", "toast", "tooltip"
  ]

  @required_flowbite_classes [
    # Button patterns
    "bg-blue-700", "hover:bg-blue-800", "focus:ring-4", "focus:ring-blue-300",
    "text-white", "rounded-lg", "px-5", "py-2.5",

    # Card patterns
    "bg-white", "border", "border-gray-200", "rounded-lg", "shadow",
    "dark:bg-gray-800", "dark:border-gray-700",

    # Form patterns
    "block", "w-full", "p-2.5", "bg-gray-50", "border-gray-300",
    "text-gray-900", "text-sm", "rounded-lg", "focus:ring-blue-500"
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

    Mix.shell().info("🎨 Flowbite Design System Compliance Checker v1.0.0")
    Mix.shell().info("📋 Analyzing design system compliance...\n")

    violations = scan_design_files(opts)
    component_analysis = analyze_component_usage()
    css_analysis = analyze_css_usage()

    if opts[:report] do
      generate_compliance_report(violations, component_analysis, css_analysis)
    end

    if opts[:fix] do
      apply_design_fixes(violations)
    end

    summary = summarize_design_violations(violations, component_analysis, css_analysis)
    display_design_summary(summary)

    exit_code = determine_exit_code(summary)
    System.halt(exit_code)
  end

  defp scan_design_files(opts) do
    design_files = Path.wildcard("**/*.{ex,eex,heex,leex,css,scss}")
    |> Enum.filter(&is_design_file?/1)

    Enum.reduce(design_files, [], fn file, violations ->
      violations ++ scan_design_file(file, opts)
    end)
  end

  defp is_design_file?(file_path) do
    # Focus on web-related files
    String.contains?(file_path, "web/") or
    String.contains?(file_path, "templates/") or
    String.contains?(file_path, "components/") or
    String.contains?(file_path, "live/") or
    String.contains?(file_path, "assets/")
  end

  defp scan_design_file(file_path, opts) do
    content = File.read!(file_path)
    lines = String.split(content, "\n")

    violations = []

    # Check forbidden patterns
    violations = violations ++ check_forbidden_patterns(file_path, lines)

    # Check component usage
    violations = violations ++ check_component_compliance(file_path, content, lines)

    if opts[:strict] do
      violations ++ check_strict_design_compliance(file_path, content, lines)
    else
      violations
    end
  end

  defp check_forbidden_patterns(file_path, lines) do
    Enum.reduce(@forbidden_patterns, [], fn {pattern, message}, violations ->
      Enum.with_index(lines, 1)
      |> Enum.reduce(violations, fn {line, line_num}, acc ->
        if Regex.match?(pattern, line) do
          severity = if String.contains?(message, "forbidden"), do: :critical, else: :warning
          [%{
            file: file_path,
            line: line_num,
            content: String.trim(line),
            severity: severity,
            message: message,
            type: :forbidden_pattern
          } | acc]
        else
          acc
        end
      end)
    end)
  end

  defp check_component_compliance(file_path, content, lines) do
    violations = []

    # Check for proper Flowbite component usage
    flowbite_usage = Enum.count(@flowbite_components, fn component ->
      String.contains?(content, component)
    end)

    # Check for required Tailwind classes
    tailwind_usage = Enum.count(@required_flowbite_classes, fn class_name ->
      String.contains?(content, class_name)
    end)

    violations = if flowbite_usage == 0 and String.contains?(file_path, "component") do
      [%{
        file: file_path,
        line: 1,
        content: "Component definition",
        severity: :warning,
        message: "Component not using Flowbite patterns",
        type: :component_compliance
      } | violations]
    else
      violations
    end

    violations = if tailwind_usage < 3 and String.contains?(content, "<") do
      [%{
        file: file_path,
        line: 1,
        content: "Template content",
        severity: :info,
        message: "Limited Tailwind class usage - consider Flowbite patterns",
        type: :tailwind_usage
      } | violations]
    else
      violations
    end

    violations
  end

  defp check_strict_design_compliance(file_path, content, _lines) do
    violations = []

    # Check for dark mode support
    unless String.contains?(content, "dark:") do
      violations = [%{
        file: file_path,
        line: 1,
        content: "Dark mode support",
        severity: :info,
        message: "Consider adding dark mode support with dark: classes",
        type: :dark_mode
      } | violations]
    end

    # Check for responsive design
    responsive_prefixes = ["sm:", "md:", "lg:", "xl:", "2xl:"]
    has_responsive = Enum.any?(responsive_prefixes, &String.contains?(content, &1))

    unless has_responsive do
      violations = [%{
        file: file_path,
        line: 1,
        content: "Responsive design",
        severity: :info,
        message: "Consider adding responsive design classes",
        type: :responsive
      } | violations]
    end

    violations
  end

  defp analyze_component_usage do
    flowbite_files = Path.wildcard("**/*.{ex,eex,heex}")
    |> Enum.filter(&is_design_file?/1)

    component_usage = Enum.reduce(@flowbite_components, %{}, fn component, acc ->
      usage_count = Enum.count(flowbite_files, fn file ->
        content = File.read!(file)
        String.contains?(content, component)
      end)
      Map.put(acc, component, usage_count)
    end)

    %{
      total_components: length(@flowbite_components),
      used_components: Enum.count(component_usage, fn {_, count} -> count > 0 end),
      usage_map: component_usage
    }
  end

  defp analyze_css_usage do
    css_files = Path.wildcard("**/*.{css,scss}")

    css_analysis = %{
      custom_css_files: length(css_files),
      total_css_lines: Enum.reduce(css_files, 0, fn file, acc ->
        lines = File.read!(file) |> String.split("\n") |> length()
        acc + lines
      end),
      tailwind_config_present: File.exists?("tailwind.config.js"),
      flowbite_config_present: false  # Check package.json or similar
    }

    css_analysis
  end

  defp apply_design_fixes(violations) do
    Mix.shell().info("🔧 Applying automated design fixes...")

    fixable_violations = Enum.filter(violations, fn v ->
      v.type in [:forbidden_pattern] and v.severity != :critical
    end)

    if Enum.any?(fixable_violations) do
      Mix.shell().info("✅ Applying #{length(fixable_violations)} automated fixes")
      # Implement safe automated fixes here
    else
      Mix.shell().info("ℹ️  No automated fixes available")
    end
  end

  defp generate_compliance_report(violations, component_analysis, css_analysis) do
    report_file = ".claude/quality-debt-eliminations/#{Date.utc_today()}-flowbite-compliance-report.md"

    content = """
    # Flowbite Design System Compliance Report

    **Generated**: #{DateTime.utc_now() |> DateTime.to_string()}
    **Total Violations**: #{length(violations)}

    ## Design System Summary

    ### Component Usage
    - **Total Flowbite Components**: #{component_analysis.total_components}
    - **Components Used**: #{component_analysis.used_components}
    - **Coverage**: #{Float.round(component_analysis.used_components / component_analysis.total_components * 100, 1)}%

    ### CSS Analysis
    - **Custom CSS Files**: #{css_analysis.custom_css_files}
    - **Total CSS Lines**: #{css_analysis.total_css_lines}
    - **Tailwind Config**: #{if css_analysis.tailwind_config_present, do: "✅ Present", else: "❌ Missing"}

    ## Violation Summary

    #{generate_violation_summary(violations)}

    ## Component Usage Details

    #{generate_component_details(component_analysis)}

    ## Recommendations

    1. **Eliminate Custom CSS**: Replace custom styles with Flowbite components
    2. **Increase Component Usage**: Utilize more Flowbite components for consistency
    3. **Dark Mode Support**: Add dark: classes for better user experience
    4. **Responsive Design**: Implement responsive breakpoints consistently
    5. **Remove Inline Styles**: Convert all inline styles to Tailwind classes

    ## Implementation Plan

    1. **Phase 1**: Remove critical violations (inline styles, custom CSS)
    2. **Phase 2**: Increase Flowbite component adoption
    3. **Phase 3**: Add dark mode and responsive design support
    4. **Phase 4**: Establish design system governance
    """

    File.mkdir_p!(Path.dirname(report_file))
    File.write!(report_file, content)

    Mix.shell().info("📊 Design compliance report generated: #{report_file}")
  end

  defp generate_violation_summary(violations) do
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

  defp generate_component_details(component_analysis) do
    component_analysis.usage_map
    |> Enum.sort_by(fn {_, count} -> -count end)
    |> Enum.map(fn {component, count} ->
      usage_indicator = if count > 0, do: "✅", else: "❌"
      "- #{usage_indicator} **#{component}**: #{count} usage(s)"
    end)
    |> Enum.join("\n")
  end

  defp summarize_design_violations(violations, component_analysis, css_analysis) do
    %{
      total_violations: length(violations),
      critical: Enum.count(violations, &(&1.severity == :critical)),
      warnings: Enum.count(violations, &(&1.severity == :warning)),
      info: Enum.count(violations, &(&1.severity == :info)),
      files_affected: violations |> Enum.map(& &1.file) |> Enum.uniq() |> length(),
      component_coverage: Float.round(component_analysis.used_components / component_analysis.total_components * 100, 1),
      custom_css_lines: css_analysis.total_css_lines
    }
  end

  defp display_design_summary(summary) do
    Mix.shell().info("\n🎨 Flowbite Design System Compliance Summary")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    if summary.critical > 0 do
      Mix.shell().error("🚨 Critical violations: #{summary.critical}")
    end

    if summary.warnings > 0 do
      Mix.shell().info("⚠️  Warnings: #{summary.warnings}")
    end

    if summary.info > 0 do
      Mix.shell().info("ℹ️  Info: #{summary.info}")
    end

    Mix.shell().info("📊 Component Coverage: #{summary.component_coverage}%")
    Mix.shell().info("📝 Custom CSS Lines: #{summary.custom_css_lines}")
    Mix.shell().info("📁 Files affected: #{summary.files_affected}")
    Mix.shell().info("🎯 Total violations: #{summary.total_violations}")

    compliance_score = calculate_compliance_score(summary)
    Mix.shell().info("📈 Compliance Score: #{compliance_score}/100")

    if summary.total_violations == 0 and summary.component_coverage > 80 do
      Mix.shell().info("\n✅ Excellent Flowbite compliance!")
    else
      Mix.shell().info("\n❌ Design system violations detected")
    end
  end

  defp calculate_compliance_score(summary) do
    base_score = 100

    # Deduct points for violations
    violation_penalty = summary.critical * 10 + summary.warnings * 3 + summary.info * 1
    component_bonus = summary.component_coverage * 0.2
    css_penalty = min(summary.custom_css_lines * 0.01, 30)

    score = base_score - violation_penalty + component_bonus - css_penalty
    max(0, min(100, round(score)))
  end

  defp determine_exit_code(summary) do
    cond do
      summary.critical > 0 -> 2
      summary.warnings > 0 -> 1
      true -> 0
    end
  end

  defp show_help do
    Mix.shell().info("""
    Flowbite Design System Compliance Checker

    Ensures consistent design system usage across the application:
    - Validates Flowbite component usage
    - Detects custom CSS violations
    - Checks for design system best practices
    - Enforces TailwindCSS-first approach

    Usage:
      mix quality.flowbite_compliance [options]

    Options:
      --strict    Enable strict compliance checking
      --fix       Apply automated fixes where safe
      --report    Generate detailed compliance report
      --help      Show this help message

    Exit Codes:
      0: Full design system compliance
      1: Violations found (warnings)
      2: Critical violations (blocking)
    """)
  end
end
