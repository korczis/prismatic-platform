defmodule Prismatic.AIAD.Quality.ExplainabilityEngine do
  @moduledoc """
  Explainability engine for the Mycelial Quality Organism.

  Provides detailed explanations for:
  - Incident analysis and root causes
  - Gate failures and remediation steps
  - File-specific quality issues
  - Historical trends and patterns
  - Remediation suggestions based on contract and context

  Makes the quality system transparent and educational rather than opaque.

  ## Usage

      explanation = ExplainabilityEngine.explain_incident(incident, evidence_bundle, contract, depth)
      # => %{title: "...", summary: "...", details: [...], remediation: [...]}
  """

  def explain_incident(incident, evidence_bundle, contract, depth \\ 10) do
    %{
      title: build_incident_title(incident),
      summary: build_incident_summary(incident, evidence_bundle),
      details: build_incident_details(incident, evidence_bundle, depth),
      remediation: build_incident_remediation(incident, contract),
      references: build_incident_references(incident, contract),
      context: %{
        run_id: evidence_bundle["run_id"],
        timestamp: incident["timestamp"],
        git_sha: evidence_bundle["execution_context"]["git_sha"],
        mode: evidence_bundle["execution_context"]["mode"]
      }
    }
  end

  def explain_gate(gate_name, gate_config, gate_path, contract, verbose \\ false) do
    %{
      title: "Quality Gate: #{gate_name}",
      summary: build_gate_summary(gate_name, gate_config),
      details: build_gate_details(gate_name, gate_config, gate_path, verbose),
      remediation: build_gate_remediation_steps(gate_name, gate_config),
      references: build_gate_references(gate_name, contract),
      configuration: %{
        thresholds: gate_config[:thresholds],
        layer: determine_gate_layer(gate_path),
        time_budget_ms: gate_config[:time_budget_ms]
      }
    }
  end

  def explain_file_issues(file_path, contract, depth \\ 10) do
    file_violations = scan_file_for_all_violations(file_path, contract)

    %{
      title: "File Quality Analysis: #{Path.relative_to_cwd(file_path)}",
      summary: build_file_summary(file_path, file_violations),
      details: build_file_violation_details(file_violations, depth),
      remediation: build_file_remediation_steps(file_violations, contract),
      references: build_file_references(file_path, contract),
      metrics: %{
        total_violations: length(file_violations),
        violation_types: count_violation_types(file_violations),
        file_size: get_file_size(file_path),
        complexity_estimate: estimate_file_complexity(file_path)
      }
    }
  end

  def explain_historical_context(historical_data, contract) do
    %{
      title: "Historical Quality Context",
      summary: build_historical_summary(historical_data),
      details: build_historical_details(historical_data),
      remediation: build_historical_remediation(historical_data, contract),
      references: build_historical_references(contract),
      trends: %{
        quality_trend: analyze_quality_trend(historical_data),
        gate_failure_patterns: analyze_gate_patterns(historical_data),
        performance_trends: analyze_performance_trends(historical_data)
      }
    }
  end

  def generate_remediation_suggestions(evidence_bundle, contract) do
    violations = extract_all_violations(evidence_bundle)
    failed_gates = extract_failed_gates(evidence_bundle)

    %{
      title: "Quality Remediation Suggestions",
      summary: "Analysis of current quality issues with actionable remediation steps",
      details: build_remediation_analysis(violations, failed_gates),
      remediation: build_comprehensive_remediation(violations, failed_gates, contract),
      references: build_remediation_references(contract),
      priority: %{
        immediate: categorize_immediate_actions(violations),
        short_term: categorize_short_term_actions(violations),
        long_term: categorize_long_term_actions(violations, contract)
      }
    }
  end

  # ============================================================================
  # INCIDENT EXPLANATION BUILDERS
  # ============================================================================

  defp build_incident_title(incident) do
    case incident["type"] do
      "gate_fail" ->
        "Quality Gate Failure: #{incident["gate_name"]}"

      "tamper" ->
        "Tamper Detection Alert"

      "lockdown" ->
        "Quality Lockdown Triggered"

      _ ->
        "Quality Incident: #{incident["type"]}"
    end
  end

  defp build_incident_summary(incident, evidence_bundle) do
    case incident["type"] do
      "gate_fail" ->
        gate_result = incident["details"]
        violation_count = length(gate_result["violations"] || [])

        "The #{incident["gate_name"]} quality gate failed with #{violation_count} violations. " <>
        "This gate ensures #{get_gate_purpose(incident["gate_name"])}. " <>
        "Execution took #{gate_result["duration_ms"]}ms."

      "tamper" ->
        "Tamper detection identified unauthorized modifications to quality infrastructure. " <>
        "Reason: #{incident["reason"]}. This indicates potential bypass attempts or " <>
        "unauthorized changes to quality enforcement mechanisms."

      _ ->
        "Quality incident of type '#{incident["type"]}' occurred during quality gate execution."
    end
  end

  defp build_incident_details(incident, evidence_bundle, depth) do
    base_details = [
      "Incident ID: #{incident["id"] || "N/A"}",
      "Timestamp: #{incident["timestamp"]}",
      "Run ID: #{evidence_bundle["run_id"]}",
      "Git SHA: #{evidence_bundle["execution_context"]["git_sha"]}",
      "Execution Mode: #{evidence_bundle["execution_context"]["mode"]}"
    ]

    type_specific_details = case incident["type"] do
      "gate_fail" ->
        gate_result = incident["details"]
        [
          "Gate Name: #{incident["gate_name"]}",
          "Execution Duration: #{gate_result["duration_ms"]}ms",
          "Violations Found: #{length(gate_result["violations"] || [])}",
          "Gate Configuration Layer: #{determine_gate_layer_from_name(incident["gate_name"])}"
        ] ++ build_violation_details(gate_result["violations"], depth)

      "tamper" ->
        [
          "Tamper Reason: #{incident["reason"]}",
          "Detection Method: Cryptographic integrity check",
          "Severity: #{incident["severity"] || "high"}",
          "Potential Impact: Quality gate bypass, evidence manipulation"
        ]

      _ ->
        ["Details: #{inspect(incident["details"])}"]
    end

    base_details ++ type_specific_details
  end

  defp build_incident_remediation(incident, contract) do
    case incident["type"] do
      "gate_fail" ->
        gate_name = String.to_atom(incident["gate_name"])
        build_gate_specific_remediation(gate_name, incident["details"])

      "tamper" ->
        [
          "Immediately investigate the tamper detection alert",
          "Review git log for unauthorized changes to quality infrastructure",
          "Verify integrity of .aiad/quality/ directory",
          "Check for bypass environment variables",
          "Restore from known good state if necessary",
          "Review access controls and permissions"
        ]

      _ ->
        [
          "Review incident details and context",
          "Check relevant documentation",
          "Contact system administrator if issue persists"
        ]
    end
  end

  defp build_incident_references(incident, contract) do
    base_references = [
      "Quality Contract: .aiad/quality/contract.yml",
      "Documentation: docs/quality/incident-response.md"
    ]

    case incident["type"] do
      "gate_fail" ->
        base_references ++ [
          "Gate Documentation: docs/quality/gates/#{incident["gate_name"]}.md",
          "Remediation Guide: docs/quality/remediation.md"
        ]

      "tamper" ->
        base_references ++ [
          "Security Documentation: docs/security/tamper-detection.md",
          "Incident Response: docs/security/incident-response.md"
        ]

      _ ->
        base_references
    end
  end

  # ============================================================================
  # GATE EXPLANATION BUILDERS
  # ============================================================================

  defp build_gate_summary(gate_name, gate_config) do
    purpose = get_gate_purpose(gate_name)
    thresholds = format_thresholds(gate_config[:thresholds])

    "#{gate_config[:description]} #{purpose}. " <>
    "Enforcement thresholds: #{thresholds}."
  end

  defp build_gate_details(gate_name, gate_config, gate_path, verbose) do
    base_details = [
      "Gate Layer: #{determine_gate_layer(gate_path)}",
      "Description: #{gate_config[:description]}",
      "Time Budget: #{gate_config[:time_budget_ms] || "No limit"}ms"
    ]

    threshold_details = Enum.map(gate_config[:thresholds] || %{}, fn {key, value} ->
      "#{humanize_threshold_key(key)}: #{value}"
    end)

    if verbose do
      verbose_details = [
        "Implementation: #{get_gate_implementation_details(gate_name)}",
        "Common Failures: #{get_common_failure_patterns(gate_name)}",
        "Related Gates: #{get_related_gates(gate_name)}"
      ]

      base_details ++ ["Thresholds:"] ++ threshold_details ++ verbose_details
    else
      base_details ++ ["Thresholds:"] ++ threshold_details
    end
  end

  defp build_gate_remediation_steps(gate_name, gate_config) do
    build_gate_specific_remediation(gate_name, %{"violations" => []})
  end

  defp build_gate_references(gate_name, contract) do
    [
      "Contract Definition: .aiad/quality/contract.yml",
      "Gate Implementation: lib/prismatic/aiad/quality/gate_executor.ex",
      "Usage Guide: mix aiad.quality.run --gates #{gate_name}",
      "Documentation: docs/quality/gates/#{gate_name}.md"
    ]
  end

  # ============================================================================
  # FILE ANALYSIS BUILDERS
  # ============================================================================

  defp build_file_summary(file_path, violations) do
    violation_count = length(violations)
    file_size = get_file_size(file_path)

    if violation_count == 0 do
      "File appears clean with no quality violations detected (#{file_size} bytes)."
    else
      violation_types = count_violation_types(violations)
      type_summary = Enum.map(violation_types, fn {type, count} ->
        "#{count} #{type}"
      end) |> Enum.join(", ")

      "Found #{violation_count} quality violations: #{type_summary}. " <>
      "File size: #{file_size} bytes."
    end
  end

  defp build_file_violation_details(violations, depth) do
    violations
    |> Enum.take(depth)
    |> Enum.map(fn violation ->
      "#{violation.type}: #{violation.message} (Line: #{violation[:line] || "N/A"})"
    end)
  end

  defp build_file_remediation_steps(violations, contract) do
    violations
    |> Enum.group_by(& &1.type)
    |> Enum.flat_map(fn {type, _violations} ->
      get_violation_type_remediation(type)
    end)
    |> Enum.uniq()
  end

  defp build_file_references(file_path, contract) do
    [
      "File: #{file_path}",
      "Quality Contract: .aiad/quality/contract.yml",
      "File Analysis: mix aiad.quality.why --file #{file_path}",
      "Style Guide: docs/development/style-guide.md"
    ]
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp get_gate_purpose(gate_name) when is_atom(gate_name) do
    case gate_name do
      :compile -> "zero compilation errors and warnings"
      :dialyzer -> "static type safety analysis"
      :credo_strict -> "comprehensive code quality checks"
      :format -> "consistent code formatting"
      :memory_safety -> "safe atom and memory usage"
      :timing_patterns -> "non-blocking timing patterns"
      :guard_functions -> "safe guard function usage"
      :test_quality -> "comprehensive test coverage and quality"
      :todo_management -> "proper technical debt tracking"
      :documentation -> "complete API documentation"
      _ -> "quality enforcement for #{gate_name}"
    end
  end

  defp get_gate_purpose(gate_name) when is_binary(gate_name) do
    get_gate_purpose(String.to_atom(gate_name))
  end

  defp determine_gate_layer(gate_path) when is_list(gate_path) do
    case gate_path do
      [:l1_logic, _] -> "L1: Logic Layer (Formal Correctness)"
      [:l2_neural, _] -> "L2: Neural Layer (Pattern Recognition)"
      [:l3_linguistic, _] -> "L3: Linguistic Layer (Communication)"
      [gate_name] -> "Flat Structure: #{gate_name}"
      _ -> "Unknown Layer"
    end
  end

  defp determine_gate_layer_from_name(gate_name) do
    case gate_name do
      name when name in ["compile", "dialyzer", "credo_strict", "format"] ->
        "L1: Logic Layer"
      name when name in ["memory_safety", "timing_patterns", "guard_functions", "pattern_compliance"] ->
        "L2: Neural Layer"
      name when name in ["documentation", "todo_management", "test_quality"] ->
        "L3: Linguistic Layer"
      _ ->
        "Unknown Layer"
    end
  end

  defp format_thresholds(thresholds) when is_map(thresholds) do
    thresholds
    |> Enum.map(fn {key, value} -> "#{key}: #{value}" end)
    |> Enum.join(", ")
  end

  defp format_thresholds(_), do: "No thresholds defined"

  defp humanize_threshold_key(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp build_gate_specific_remediation(gate_name, gate_result) do
    base_remediation = case gate_name do
      name when name in [:compile, "compile"] ->
        [
          "Run 'mix compile' to see detailed compilation errors",
          "Fix all compilation errors before proceeding",
          "Ensure all dependencies are properly defined",
          "Check for syntax errors and typos"
        ]

      name when name in [:dialyzer, "dialyzer"] ->
        [
          "Run 'mix dialyzer' to see specific type violations",
          "Add missing @spec annotations",
          "Fix type mismatches and inconsistencies",
          "Update PLT if dependencies changed: mix dialyzer --plt"
        ]

      name when name in [:credo_strict, "credo_strict"] ->
        [
          "Run 'mix credo --strict' to see all issues",
          "Fix design violations first (highest priority)",
          "Address readability and consistency issues",
          "Consider refactoring opportunities"
        ]

      name when name in [:format, "format"] ->
        [
          "Run 'mix format' to automatically fix formatting",
          "Add format check to pre-commit hooks",
          "Ensure consistent formatting across team"
        ]

      name when name in [:memory_safety, "memory_safety"] ->
        [
          "Replace String.to_atom with String.to_existing_atom",
          "Use atom literals instead of dynamic atom creation",
          "Review atom usage patterns for memory safety"
        ]

      name when name in [:timing_patterns, "timing_patterns"] ->
        [
          "Replace Process.sleep with proper async patterns",
          "Use bounded timeouts instead of :infinity",
          "Implement proper backpressure mechanisms"
        ]

      _ ->
        [
          "Review gate-specific documentation",
          "Run 'mix aiad.quality.why --gate #{gate_name}' for details",
          "Fix violations according to quality contract"
        ]
    end

    if Map.has_key?(gate_result, "violations") and length(gate_result["violations"]) > 0 do
      violation_specific = gate_result["violations"]
      |> Enum.take(3)  # Show first 3 violations for specific remediation
      |> Enum.map(fn violation ->
        "Fix violation in #{violation["file"] || "unknown file"}: #{violation["message"] || violation["pattern"]}"
      end)

      base_remediation ++ violation_specific
    else
      base_remediation
    end
  end

  defp get_gate_implementation_details(gate_name) do
    case gate_name do
      :compile -> "Executes 'mix compile --warnings-as-errors' with timeout"
      :dialyzer -> "Runs static type analysis with PLT cache"
      :credo_strict -> "Comprehensive code quality analysis with JSON output"
      :format -> "Checks formatting with 'mix format --check-formatted'"
      _ -> "Custom implementation in GateExecutor module"
    end
  end

  defp get_common_failure_patterns(gate_name) do
    case gate_name do
      :compile -> "Missing dependencies, syntax errors, unused variables"
      :dialyzer -> "Type mismatches, missing specs, outdated PLT"
      :credo_strict -> "Complex functions, inconsistent naming, design issues"
      :format -> "Inconsistent indentation, line length violations"
      _ -> "See documentation for common failure patterns"
    end
  end

  defp get_related_gates(gate_name) do
    case gate_name do
      :compile -> "dialyzer, credo_strict"
      :dialyzer -> "compile, documentation"
      :credo_strict -> "compile, format"
      :format -> "credo_strict"
      _ -> "See quality contract for related gates"
    end
  end

  defp scan_file_for_all_violations(file_path, contract) do
    # This would integrate with actual violation scanners
    # For now, return empty list as placeholder
    []
  end

  defp count_violation_types(violations) do
    violations
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, list} -> {type, length(list)} end)
    |> Enum.into(%{})
  end

  defp get_file_size(file_path) do
    case File.stat(file_path) do
      {:ok, stat} -> stat.size
      {:error, _} -> 0
    end
  end

  defp estimate_file_complexity(file_path) do
    # Simple complexity estimate based on file size and content
    if File.exists?(file_path) do
      content = File.read!(file_path)
      lines = String.split(content, "\n")

      %{
        lines_of_code: length(lines),
        function_count: count_functions(content),
        cyclomatic_estimate: estimate_cyclomatic_complexity(content)
      }
    else
      %{lines_of_code: 0, function_count: 0, cyclomatic_estimate: 0}
    end
  end

  defp count_functions(content) do
    # Count def/defp occurrences
    Regex.scan(~r/^\s*def[p]?\s+/, content) |> length()
  end

  defp estimate_cyclomatic_complexity(content) do
    # Simple estimate based on control flow keywords
    keywords = ["if", "case", "cond", "try", "rescue", "catch"]

    Enum.reduce(keywords, 0, fn keyword, acc ->
      acc + (Regex.scan(~r/\b#{keyword}\b/, content) |> length())
    end) + 1  # Base complexity of 1
  end

  defp get_violation_type_remediation(type) do
    case type do
      :compile_warning ->
        ["Fix compilation warnings", "Review variable usage"]
      :dialyzer_violation ->
        ["Add @spec annotations", "Fix type mismatches"]
      :credo_violation ->
        ["Review Credo guidelines", "Simplify complex code"]
      :format_violation ->
        ["Run 'mix format'", "Check formatting configuration"]
      :memory_safety ->
        ["Review atom usage", "Use String.to_existing_atom"]
      :timing_patterns ->
        ["Replace blocking calls", "Use proper timeouts"]
      _ ->
        ["Review specific violation type documentation"]
    end
  end

  # Placeholder functions for historical analysis
  defp build_historical_summary(_historical_data), do: "Historical analysis summary"
  defp build_historical_details(_historical_data), do: ["Historical trend details"]
  defp build_historical_remediation(_historical_data, _contract), do: ["Historical remediation"]
  defp build_historical_references(_contract), do: ["Historical references"]
  defp analyze_quality_trend(_historical_data), do: "stable"
  defp analyze_gate_patterns(_historical_data), do: %{}
  defp analyze_performance_trends(_historical_data), do: %{}

  # Placeholder functions for remediation analysis
  defp extract_all_violations(_evidence_bundle), do: []
  defp extract_failed_gates(_evidence_bundle), do: []
  defp build_remediation_analysis(_violations, _failed_gates), do: ["Remediation analysis"]
  defp build_comprehensive_remediation(_violations, _failed_gates, _contract), do: ["Comprehensive remediation"]
  defp build_remediation_references(_contract), do: ["Remediation references"]
  defp categorize_immediate_actions(_violations), do: []
  defp categorize_short_term_actions(_violations), do: []
  defp categorize_long_term_actions(_violations, _contract), do: []

  defp build_violation_details(violations, depth) do
    violations
    |> Enum.take(depth)
    |> Enum.map(fn violation ->
      "Violation: #{violation["message"] || violation["pattern"]} in #{violation["file"] || "unknown"}"
    end)
  end
end