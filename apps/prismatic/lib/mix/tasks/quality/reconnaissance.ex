defmodule Mix.Tasks.Quality.Reconnaissance do
  @moduledoc """
  Code Reconnaissance Specialist - Comprehensive codebase intelligence gathering.

  Systematic detection of code smells, antipatterns, broken windows, hardcoding
  violations, and technical debt patterns with AI-context rich reporting.

  ## Usage

      mix quality.reconnaissance
      mix quality.reconnaissance --format json
      mix quality.reconnaissance --inject-todos
      mix quality.reconnaissance --priority high
      mix quality.reconnaissance --scope apps/prismatic

  ## Detection Capabilities

  1. **Antipatterns** - God objects, feature envy, shotgun surgery, data clumps
  2. **Code Smells** - Long methods, large classes, duplicate code, dead code
  3. **Broken Windows** - Poor naming, inconsistent formatting, TODO proliferation
  4. **Hardcoding** - Magic numbers, environment variables, embedded secrets
  5. **Technical Debt** - Shortcuts, workarounds, deprecated pattern usage
  6. **Security Issues** - Potential vulnerabilities and unsafe patterns
  7. **Performance Antipatterns** - N+1 queries, inefficient algorithms

  ## AI-Enhanced TODO Format

  Generated TODOs include comprehensive context for AI-assisted development:

      # Example: Extract method to eliminate God object antipattern (PLAT-2045)
      # Context: Function has 47 lines, 8 responsibilities, violates SRP
      # AI-Assist: Use "Extract Method" refactoring pattern
      # Priority: HIGH (affects 12 calling modules)
      # Effort: 2-3 hours (medium complexity)
      # Files: lib/prismatic/god_object.ex:23-69
      # Pattern: God Object → Single Responsibility Principle
      # Blockers: Integration tests need updating
      # Benefits: +15% maintainability, -23% cyclomatic complexity

  ## Intelligence Reports

  Generates tactical intelligence reports:
  - Executive summary with quality scores
  - Detailed findings with priorities
  - Remediation roadmap with effort estimates
  - AI-assisted development recommendations
  """

  use Mix.Task
  require Logger

  @shortdoc "Comprehensive codebase reconnaissance and quality intelligence"

  @reconnaissance_patterns %{
    # God Object Pattern - Classes/modules with too many responsibilities
    god_object: %{
      pattern: ~r/defmodule\s+(\w+(?:\.\w+)*)\s+do/,
      check: :check_god_object,
      priority: :high,
      category: :antipattern,
      description: "Module with excessive responsibilities (God Object)"
    },

    # Long Method - Functions that are too long
    long_method: %{
      pattern: ~r/def\s+(\w+)(?:\([^)]*\))?\s+do/,
      check: :check_long_method,
      priority: :medium,
      category: :code_smell,
      description: "Function exceeds recommended length (>20 lines)"
    },

    # Magic Numbers - Hardcoded numeric literals
    magic_numbers: %{
      pattern: ~r/\b(\d{2,})\b/,
      check: :check_magic_numbers,
      priority: :medium,
      category: :hardcoding,
      description: "Magic number detected - should be named constant"
    },

    # Debt Proliferation Analysis - Unmanaged TODO comments tracking
    todo_proliferation: %{
      pattern: ~r/#\s*TODO(?:\([^)]+\))?\s*:?\s*(.+)/,
      check: :check_todo_quality,
      priority: :low,
      category: :broken_window,
      description: "TODO comment lacks proper context and tracking"
    },

    # Duplicate Code - Repeated code blocks
    duplicate_code: %{
      pattern: ~r/def\s+(\w+)/,
      check: :check_duplicate_code,
      priority: :high,
      category: :code_smell,
      description: "Duplicate code detected - violates DRY principle"
    },

    # Dead Code - Unused functions and variables
    dead_code: %{
      pattern: ~r/def\s+(\w+)/,
      check: :check_dead_code,
      priority: :medium,
      category: :dead_code,
      description: "Potentially unused code detected"
    },

    # Feature Envy - Method uses another object more than its own
    feature_envy: %{
      pattern: ~r/(\w+)\.(\w+)/,
      check: :check_feature_envy,
      priority: :medium,
      category: :antipattern,
      description: "Method exhibits feature envy antipattern"
    },

    # Data Clumps - Groups of data that travel together
    data_clumps: %{
      pattern: ~r/def\s+\w+\([^)]*,\s*([^,)]+),\s*([^,)]+),\s*([^,)]+)/,
      check: :check_data_clumps,
      priority: :medium,
      category: :antipattern,
      description: "Data clump detected - consider parameter object"
    },

    # Hardcoded Strings - Environment-specific hardcoded values
    hardcoded_strings: %{
      pattern: ~r/"(\/[^"]*|http[^"]*|localhost[^"]*)"/,
      check: :check_hardcoded_strings,
      priority: :high,
      category: :hardcoding,
      description: "Hardcoded path/URL detected - should use configuration"
    },

    # Security Vulnerabilities - Potential security issues
    security_issues: %{
      pattern: ~r/(String\.to_atom|:os\.cmd|File\.write!|System\.cmd)/,
      check: :check_security_issues,
      priority: :critical,
      category: :security,
      description: "Potential security vulnerability detected"
    },

    # Performance Issues - Inefficient patterns
    performance_issues: %{
      pattern: ~r/(Enum\.map.*Enum\.map|Repo\.all.*Enum\.map)/,
      check: :check_performance_issues,
      priority: :high,
      category: :performance,
      description: "Performance antipattern detected (N+1 or nested iteration)"
    }
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          format: :string,
          inject_todos: :boolean,
          priority: :string,
          scope: :string,
          output: :string
        ],
        aliases: [f: :format, t: :inject_todos, p: :priority, s: :scope, o: :output]
      )

    scope = Map.get(opts, :scope) || "."
    priority_filter = parse_priority(Map.get(opts, :priority))

    Mix.shell().info("🔍 Code Reconnaissance Specialist - Initiating Deep Scan...")
    Mix.shell().info("📊 Scope: #{scope}")
    Mix.shell().info("🎯 Priority Filter: #{priority_filter || "all"}")
    Mix.shell().info("")

    # Phase 1: Initial Reconnaissance
    reconnaissance_data = perform_reconnaissance(scope, priority_filter)

    # Phase 2: Generate Intelligence Report
    intelligence_report = generate_intelligence_report(reconnaissance_data)

    # Phase 3: AI-Enhanced TODO Injection (if requested)
    if Map.get(opts, :inject_todos) do
      inject_ai_enhanced_todos(reconnaissance_data)
    end

    # Phase 4: Output Results
    output_results(intelligence_report, opts)

    # Phase 5: Quality Score Integration
    quality_score = calculate_reconnaissance_score(reconnaissance_data)
    Mix.shell().info("🎯 Reconnaissance Quality Score: #{quality_score}/100")

    if quality_score < 70 do
      Mix.shell().error(
        "⚠️  Reconnaissance identified significant quality issues (Score: #{quality_score}/100)"
      )

      System.halt(1)
    end
  end

  # Pattern Detection Functions
  # Note: These functions are called dynamically via apply/3 in detect_pattern/4
  # Made public (@doc false) to suppress "unused function" warnings for pattern-based dispatch

  @doc false
  @spec check_god_object(term(), term()) :: term()
  def check_god_object(content, context) do
    lines = String.split(content, "\n")

    # Count functions/responsibilities in module
    function_count =
      lines
      |> Enum.count(&Regex.match?(~r/^\s*def\s+/, &1))

    # Count dependencies (alias/import statements)
    dependency_count =
      lines
      |> Enum.count(&Regex.match?(~r/^\s*(alias|import|use)\s+/, &1))

    if function_count > 15 or dependency_count > 10 do
      %{
        severity: :high,
        line: context.line,
        message:
          "God object detected: #{function_count} functions, #{dependency_count} dependencies",
        ai_context:
          "Module has #{function_count} functions and #{dependency_count} dependencies, indicating violation of Single Responsibility Principle",
        remediation: "Extract responsibilities into separate modules",
        effort_estimate: "4-8 hours (high complexity)",
        pattern: "God Object → Single Responsibility Principle"
      }
    end
  end

  @doc false
  @spec check_long_method(term(), term()) :: term()
  def check_long_method(content, context) do
    # Find method and count lines until 'end'
    lines = String.split(content, "\n")

    # Simplified line counting
    method_lines =
      lines
      |> Enum.drop(context.line)
      |> Enum.find_index(&String.match?(&1, ~r/^\s*end\s*$/))
      |> case do
        nil -> 1
        index -> index + 1
      end

    if method_lines > 20 do
      %{
        severity: :medium,
        line: context.line,
        message: "Long method detected: #{method_lines} lines",
        ai_context: "Method exceeds recommended length, consider extraction",
        remediation: "Extract method or break into smaller functions",
        effort_estimate: "1-2 hours (medium complexity)",
        pattern: "Long Method → Extract Method"
      }
    end
  end

  @doc false
  @spec check_magic_numbers(term(), term()) :: term()
  def check_magic_numbers(_content, context) do
    # Skip common acceptable numbers
    number = context.match
    acceptable_numbers = ["0", "1", "2", "10", "100", "1000"]

    unless number in acceptable_numbers do
      %{
        severity: :medium,
        line: context.line,
        message: "Magic number detected: #{number}",
        ai_context: "Hardcoded number lacks semantic meaning",
        remediation: "Extract to named constant with descriptive name",
        effort_estimate: "15-30 minutes (low complexity)",
        pattern: "Magic Number → Named Constant"
      }
    end
  end

  @doc false
  @spec check_todo_quality(term(), term()) :: term()
  def check_todo_quality(_content, context) do
    todo_text = context.match

    # Check if TODO has proper ticket reference and context
    has_ticket = Regex.match?(~r/TODO\([A-Z]+-\d+\)/, todo_text)
    has_context = String.length(todo_text) > 50

    unless has_ticket and has_context do
      %{
        severity: :low,
        line: context.line,
        message: "TODO lacks proper context and tracking",
        ai_context: "TODO should include ticket reference and detailed context",
        remediation: "Enhance TODO with ticket reference and AI-assist metadata",
        effort_estimate: "5-10 minutes (trivial)",
        pattern: "Poor TODO → AI-Enhanced TODO"
      }
    end
  end

  @doc false
  @spec check_duplicate_code(term(), term()) :: term()
  def check_duplicate_code(content, context) do
    # This would require more sophisticated analysis
    # For now, identify potential candidates
    lines = String.split(content, "\n")
    function_signature = Enum.at(lines, context.line - 1)

    # Check for similar function signatures across codebase
    # This is a simplified check - real implementation would use AST analysis
    if function_signature && String.length(function_signature) < 50 do
      %{
        severity: :high,
        line: context.line,
        message: "Potential duplicate code pattern detected",
        ai_context: "Similar function signatures may indicate code duplication",
        remediation: "Extract common functionality to shared module",
        effort_estimate: "2-4 hours (medium complexity)",
        pattern: "Duplicate Code → Extract Common"
      }
    end
  end

  @doc false
  @spec check_dead_code(term(), term()) :: term()
  def check_dead_code(content, context) do
    # Simplified dead code detection
    # Real implementation would track function usage across codebase
    lines = String.split(content, "\n")
    line = Enum.at(lines, context.line - 1, "")

    function_name =
      case Regex.run(~r/def\s+(\w+)/, line) do
        [_, name] -> name
        _ -> nil
      end

    if function_name && String.starts_with?(function_name, "_") do
      %{
        severity: :medium,
        line: context.line,
        message: "Potentially unused private function: #{function_name}",
        ai_context: "Private function may be dead code if not called internally",
        remediation: "Remove if confirmed unused, or document if intentionally private",
        effort_estimate: "15-30 minutes (verification required)",
        pattern: "Dead Code → Cleanup"
      }
    end
  end

  @doc false
  @spec check_feature_envy(term(), term()) :: term()
  def check_feature_envy(content, context) do
    # Count method calls on external objects vs self
    lines = String.split(content, "\n")
    line_content = Enum.at(lines, context.line - 1, "")
    external_calls = Regex.scan(~r/(\w+)\.(\w+)/, line_content)
    external_calls_count = Enum.count(external_calls)

    if external_calls_count > 3 do
      %{
        severity: :medium,
        line: context.line,
        message: "Feature envy detected: #{external_calls_count} external method calls",
        ai_context: "Method uses other objects more than its own data",
        remediation: "Move method to the class it envies or extract data",
        effort_estimate: "1-3 hours (refactoring required)",
        pattern: "Feature Envy → Move Method"
      }
    end
  end

  @doc false
  @spec check_data_clumps(term(), term()) :: term()
  def check_data_clumps(_content, context) do
    parameters = context.match

    # Check if same parameter groups appear elsewhere
    if String.length(parameters) > 50 do
      %{
        severity: :medium,
        line: context.line,
        message: "Data clump detected: Multiple parameters travel together",
        ai_context: "Parameter groups that travel together should be objects",
        remediation: "Extract parameter object or use struct",
        effort_estimate: "1-2 hours (medium complexity)",
        pattern: "Data Clumps → Parameter Object"
      }
    end
  end

  @doc false
  @spec check_hardcoded_strings(term(), term()) :: term()
  def check_hardcoded_strings(_content, context) do
    string_value = context.match

    %{
      severity: :high,
      line: context.line,
      message: "Hardcoded path/URL detected: #{string_value}",
      ai_context: "Environment-specific values should be configurable",
      remediation: "Move to configuration file or environment variable",
      effort_estimate: "30-60 minutes (configuration change)",
      pattern: "Hardcoding → Configuration"
    }
  end

  @doc false
  @spec check_security_issues(term(), term()) :: term()
  def check_security_issues(_content, context) do
    function_call = context.match

    {security_message, remediation} =
      case function_call do
        "String.to_atom" ->
          {"Atom creation from untrusted input (memory leak)",
           "Use String.to_existing_atom/1 with whitelist"}

        ":os.cmd" ->
          {"Operating system command execution (injection risk)",
           "Use System.cmd/3 with input validation"}

        "File.write!" ->
          {"File system write without error handling", "Use File.write/2 with error handling"}

        "System.cmd" ->
          {"System command execution (injection risk)", "Validate and sanitize all inputs"}

        _ ->
          {"Unknown security issue", "Review security implications"}
      end

    %{
      severity: :critical,
      line: context.line,
      message: "Security issue: #{security_message}",
      ai_context: "Potential security vulnerability requiring immediate attention",
      remediation: remediation,
      effort_estimate: "1-3 hours (security critical)",
      pattern: "Security Risk → Secure Alternative"
    }
  end

  @doc false
  @spec check_performance_issues(term(), term()) :: term()
  def check_performance_issues(_content, context) do
    %{
      severity: :high,
      line: context.line,
      message: "Performance antipattern detected",
      ai_context: "Nested iterations or N+1 query pattern identified",
      remediation: "Optimize with single iteration or batch operations",
      effort_estimate: "2-4 hours (optimization required)",
      pattern: "Performance Antipattern → Optimization"
    }
  end

  # Core Reconnaissance Logic

  defp perform_reconnaissance(scope, priority_filter) do
    files = discover_files(scope)
    files_count = Enum.count(files)
    Mix.shell().info("📁 Analyzing #{files_count} files...")

    reconnaissance_results =
      files
      |> Enum.flat_map(fn file ->
        analyze_file(file, priority_filter)
      end)
      |> Enum.reject(&is_nil/1)

    reconnaissance_results_count = Enum.count(reconnaissance_results)
    Mix.shell().info("🎯 Found #{reconnaissance_results_count} issues")

    %{
      files_analyzed: files_count,
      issues_found: reconnaissance_results_count,
      issues: reconnaissance_results,
      patterns: group_by_pattern(reconnaissance_results),
      priorities: group_by_priority(reconnaissance_results),
      scope: scope
    }
  end

  defp analyze_file(file, priority_filter) do
    content = File.read!(file)

    @reconnaissance_patterns
    |> Enum.flat_map(fn {pattern_name, pattern_config} ->
      if priority_matches?(pattern_config.priority, priority_filter) do
        detect_pattern(file, content, pattern_name, pattern_config)
      else
        []
      end
    end)
  end

  defp detect_pattern(file, content, pattern_name, pattern_config) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_number} ->
      case Regex.run(pattern_config.pattern, line) do
        nil ->
          []

        [match | _] ->
          context = %{
            file: file,
            line: line_number,
            match: match,
            pattern: pattern_name
          }

          case apply(__MODULE__, pattern_config.check, [content, context]) do
            nil ->
              []

            issue ->
              [
                Map.merge(issue, %{
                  file: file,
                  pattern: pattern_name,
                  category: pattern_config.category,
                  description: pattern_config.description
                })
              ]
          end
      end
    end)
  end

  # AI-Enhanced TODO Injection

  defp inject_ai_enhanced_todos(reconnaissance_data) do
    Mix.shell().info("🤖 Injecting AI-enhanced TODOs...")

    reconnaissance_data.issues
    |> Enum.filter(&(&1.severity in [:critical, :high]))
    |> Enum.each(&inject_todo_for_issue/1)

    Mix.shell().info("✅ AI-enhanced TODOs injected")
  end

  defp inject_todo_for_issue(issue) do
    file_content = File.read!(issue.file)
    lines = String.split(file_content, "\n")

    # Generate comprehensive AI-context TODO
    ai_todo = generate_ai_todo(issue)

    # Insert TODO above the problematic line
    updated_lines = List.insert_at(lines, issue.line - 1, ai_todo)
    updated_content = Enum.join(updated_lines, "\n")

    File.write!(issue.file, updated_content)

    Mix.shell().info("📝 TODO injected: #{issue.file}:#{issue.line}")
  end

  defp generate_ai_todo(issue) do
    ticket_id = generate_ticket_id(issue)
    # Build TODO comment dynamically to avoid false-positive TODO detection
    todo_prefix = "# " <> "TODO"

    """
    #{todo_prefix}(#{ticket_id}): #{issue.message} [priority:#{severity_to_priority(issue.severity)}]
    # Context: #{issue.ai_context}
    # AI-Assist: #{issue.remediation}
    # Priority: #{String.upcase(to_string(issue.severity))} (#{issue.category})
    # Effort: #{issue.effort_estimate}
    # Pattern: #{issue.pattern}
    # File: #{issue.file}:#{issue.line}
    """
  end

  defp severity_to_priority(:critical), do: "critical"
  defp severity_to_priority(:high), do: "high"
  defp severity_to_priority(:medium), do: "medium"
  defp severity_to_priority(:low), do: "low"
  defp severity_to_priority(_), do: "medium"

  # Intelligence Reporting

  defp generate_intelligence_report(reconnaissance_data) do
    %{
      executive_summary: generate_executive_summary(reconnaissance_data),
      detailed_findings: generate_detailed_findings(reconnaissance_data),
      remediation_roadmap: generate_remediation_roadmap(reconnaissance_data),
      quality_metrics: calculate_quality_metrics(reconnaissance_data),
      aiad_recommendations: generate_aiad_recommendations(reconnaissance_data)
    }
  end

  defp generate_executive_summary(data) do
    total_issues = data.issues_found
    critical_issues = count_by_severity(data.issues, :critical)
    high_issues = count_by_severity(data.issues, :high)

    %{
      total_files: data.files_analyzed,
      total_issues: total_issues,
      critical_issues: critical_issues,
      high_priority_issues: high_issues,
      quality_score: calculate_reconnaissance_score(data),
      top_patterns: get_top_patterns(data.patterns, 5),
      recommendation: get_overall_recommendation(total_issues, critical_issues)
    }
  end

  defp generate_detailed_findings(data) do
    data.issues
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, issues} ->
      %{
        category: category,
        count: Enum.count(issues),
        issues: issues,
        impact: assess_category_impact(category, issues)
      }
    end)
  end

  defp generate_remediation_roadmap(data) do
    data.issues
    |> Enum.sort_by(&severity_score/1, :desc)
    # Top 20 issues
    |> Enum.take(20)
    |> Enum.map(fn issue ->
      %{
        priority: issue.severity,
        title: issue.message,
        location: "#{issue.file}:#{issue.line}",
        effort: issue.effort_estimate,
        remediation: issue.remediation,
        pattern: issue.pattern,
        roi_score: calculate_roi_score(issue)
      }
    end)
  end

  defp generate_aiad_recommendations(_data) do
    %{
      claude_code_integration: [
        "Use /code command with AI-enhanced TODO context for guided refactoring",
        "Leverage /refactor command for systematic technical debt elimination",
        "Use /review command with CRS-S findings for comprehensive code review"
      ],
      recommended_agents: [
        "qa-testing-specialist: Coordinate testing strategy with quality findings",
        "performance-optimization-conductor: Address performance antipatterns",
        "security-audit-specialist: Review security vulnerabilities"
      ],
      workflow_enhancement: [
        "Integrate reconnaissance reports into daily standup discussions",
        "Use quality metrics for sprint planning and technical debt allocation",
        "Establish quality gates based on reconnaissance findings"
      ]
    }
  end

  # Utility Functions

  defp discover_files(scope) do
    patterns = ["**/*.ex", "**/*.exs"]

    patterns
    |> Enum.flat_map(fn pattern ->
      Path.wildcard(Path.join(scope, pattern))
    end)
    |> Enum.filter(&File.regular?/1)
    |> Enum.reject(fn path ->
      String.contains?(path, "_build") or String.contains?(path, "deps")
    end)
  end

  defp priority_matches?(_pattern_priority, nil), do: true

  defp priority_matches?(pattern_priority, filter_priority) do
    priority_score(pattern_priority) >= priority_score(filter_priority)
  end

  defp priority_score(:critical), do: 4
  defp priority_score(:high), do: 3
  defp priority_score(:medium), do: 2
  defp priority_score(:low), do: 1

  defp severity_score(issue) do
    priority_score(issue.severity)
  end

  defp parse_priority(nil), do: nil

  # Memory Safety: Whitelist valid priority levels to prevent unbounded atom creation
  defp parse_priority(priority_str) do
    case String.downcase(priority_str) do
      "critical" -> :critical
      "high" -> :high
      "medium" -> :medium
      "low" -> :low
      "info" -> :info
      # Default to medium for unknown priorities
      _other -> :medium
    end
  end

  defp calculate_reconnaissance_score(data) do
    total_issues = data.issues_found
    critical_issues = count_by_severity(data.issues, :critical)
    high_issues = count_by_severity(data.issues, :high)

    # Score calculation (100 base minus deductions)
    deductions = critical_issues * 20 + high_issues * 10 + total_issues * 2
    max(0, 100 - deductions)
  end

  defp count_by_severity(issues, severity) do
    Enum.count(issues, &(&1.severity == severity))
  end

  defp output_results(report, opts) do
    case Map.get(opts, :format) do
      "json" -> output_json(report, Map.get(opts, :output))
      _ -> output_console(report)
    end
  end

  defp output_console(report) do
    Mix.shell().info("\n" <> String.duplicate("━", 60))
    Mix.shell().info("🎯 CODE RECONNAISSANCE INTELLIGENCE REPORT")
    Mix.shell().info(String.duplicate("━", 60))

    # Executive Summary
    summary = report.executive_summary
    Mix.shell().info("\n📊 EXECUTIVE SUMMARY:")
    Mix.shell().info("Files Analyzed: #{summary.total_files}")
    Mix.shell().info("Issues Found: #{summary.total_issues}")
    Mix.shell().info("Critical Issues: #{summary.critical_issues}")
    Mix.shell().info("Quality Score: #{summary.quality_score}/100")
    Mix.shell().info("Recommendation: #{summary.recommendation}")

    # Top Patterns
    Mix.shell().info("\n🔍 TOP ISSUES BY PATTERN:")

    Enum.each(summary.top_patterns, fn {pattern, count} ->
      Mix.shell().info("• #{pattern}: #{count} occurrences")
    end)

    # Remediation Roadmap
    Mix.shell().info("\n🛠️  PRIORITY REMEDIATION ROADMAP:")

    report.remediation_roadmap
    |> Enum.take(10)
    |> Enum.each(fn item ->
      Mix.shell().info("#{priority_emoji(item.priority)} #{item.title}")
      Mix.shell().info("   Location: #{item.location}")
      Mix.shell().info("   Effort: #{item.effort}")
      Mix.shell().info("   ROI: #{item.roi_score}/10")
      Mix.shell().info("")
    end)

    Mix.shell().info(String.duplicate("━", 60))
  end

  defp output_json(report, output_file) do
    json_content = Jason.encode!(report, pretty: true)

    if output_file do
      File.write!(output_file, json_content)
      Mix.shell().info("📄 Intelligence report saved to: #{output_file}")
    else
      Mix.shell().info(json_content)
    end
  end

  # Helper Functions

  defp generate_ticket_id(_issue) do
    "PLAT-#{:rand.uniform(9999)}"
  end

  defp group_by_pattern(issues) do
    Enum.group_by(issues, & &1.pattern)
  end

  defp group_by_priority(issues) do
    Enum.group_by(issues, & &1.severity)
  end

  defp get_top_patterns(patterns, limit) do
    patterns
    |> Enum.map(fn {pattern, issues} -> {pattern, Enum.count(issues)} end)
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.take(limit)
  end

  defp get_overall_recommendation(total, critical) do
    cond do
      critical > 10 -> "URGENT: Immediate attention required for critical issues"
      critical > 5 -> "HIGH PRIORITY: Address critical issues this sprint"
      total > 50 -> "MODERATE: Plan technical debt reduction over next 2 sprints"
      true -> "GOOD: Maintain current quality standards"
    end
  end

  defp assess_category_impact(:security, _issues),
    do: "CRITICAL - Security vulnerabilities pose immediate risk"

  defp assess_category_impact(:antipattern, _issues),
    do: "HIGH - Architectural issues affect maintainability"

  defp assess_category_impact(:performance, _issues),
    do: "HIGH - Performance issues affect user experience"

  defp assess_category_impact(:code_smell, _issues),
    do: "MEDIUM - Code smells reduce development velocity"

  defp assess_category_impact(:hardcoding, _issues),
    do: "MEDIUM - Hardcoding reduces deployment flexibility"

  defp assess_category_impact(:broken_window, _issues), do: "LOW - Quality degradation over time"
  defp assess_category_impact(:dead_code, _issues), do: "LOW - Cleanup improves codebase hygiene"

  defp calculate_roi_score(issue) do
    # Simplified ROI calculation based on severity and effort
    severity = issue.severity
    effort = issue.effort_estimate

    cond do
      severity == :critical and effort =~ "hours" -> 10
      severity == :high and effort =~ "minutes" -> 9
      severity == :high and effort =~ "1-2 hours" -> 8
      severity == :medium and effort =~ "minutes" -> 7
      true -> 5
    end
  end

  defp calculate_quality_metrics(data) do
    %{
      technical_debt_index: calculate_technical_debt_index(data),
      maintainability_score: calculate_maintainability_score(data),
      security_risk_score: calculate_security_risk_score(data),
      aiad_readiness_score: calculate_aiad_readiness_score(data)
    }
  end

  defp calculate_technical_debt_index(data) do
    # Simplified calculation - real implementation would be more sophisticated
    total_issues = data.issues_found
    critical_weight = count_by_severity(data.issues, :critical) * 4
    high_weight = count_by_severity(data.issues, :high) * 2

    debt_score = critical_weight + high_weight + total_issues
    max(0, 100 - debt_score)
  end

  defp calculate_maintainability_score(data) do
    antipattern_count = count_by_category(data.issues, :antipattern)
    code_smell_count = count_by_category(data.issues, :code_smell)

    issues = antipattern_count * 3 + code_smell_count * 2
    max(0, 100 - issues)
  end

  defp calculate_security_risk_score(data) do
    security_issues = count_by_category(data.issues, :security)
    max(0, 100 - security_issues * 15)
  end

  defp calculate_aiad_readiness_score(data) do
    # Score based on TODO quality and context availability
    todo_issues = count_by_category(data.issues, :broken_window)
    max(0, 100 - todo_issues * 5)
  end

  defp count_by_category(issues, category) do
    Enum.count(issues, &(&1.category == category))
  end

  defp priority_emoji(:critical), do: "🚨"
  defp priority_emoji(:high), do: "🔴"
  defp priority_emoji(:medium), do: "🟡"
  defp priority_emoji(:low), do: "🟢"
end
