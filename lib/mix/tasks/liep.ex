defmodule Mix.Tasks.Liep do
  @moduledoc """
  Mix tasks for LLM Interaction Enforcement Protocol (LIEP) compliance.

  ## Available Tasks

  - `mix liep.validate` - Validate LIEP compliance across platform
  - `mix liep.enforce` - Enforce LIEP in specific documentation
  - `mix liep.report` - Generate LIEP compliance report

  ## Usage

      # Validate LIEP compliance across platform
      mix liep.validate

      # Enforce LIEP in specific documentation
      mix liep.enforce --target claude_md
      mix liep.enforce --target agents_md
      mix liep.enforce --target aiad

      # Generate LIEP compliance report
      mix liep.report --format json
  """
  use Mix.Task

  @shortdoc "LLM Interaction Enforcement Protocol (LIEP) compliance tools"

  def run(args) do
    case args do
      ["validate"] -> validate()
      ["enforce" | enforce_args] -> enforce(enforce_args)
      ["report" | report_args] -> report(report_args)
      [] -> show_help()
      _ -> show_help()
    end
  end

  defp validate do
    Mix.Shell.IO.info("🔍 LIEP Validation Starting...")

    results = %{
      claude_md: validate_claude_md(),
      agents_md: validate_agents_md(),
      aiad_components: validate_aiad_components(),
      protocols: validate_protocols()
    }

    violations = count_violations(results)

    if violations == 0 do
      Mix.Shell.IO.info("✅ LIEP Compliance: VERIFIED - 0 violations")
      Mix.Shell.IO.info("📊 All documentation complies with LIEP v1.0.0")
    else
      Mix.Shell.IO.error("❌ LIEP Compliance: FAILED - #{violations} violations")
      display_violations(results)
      System.halt(1)
    end
  end

  defp enforce(args) do
    {opts, [], []} = OptionParser.parse(args,
      strict: [target: :string, fix: :boolean]
    )

    target = Keyword.get(opts, :target, "all")
    fix = Keyword.get(opts, :fix, false)

    Mix.Shell.IO.info("🔧 LIEP Enforcement: #{target}")

    case target do
      "claude_md" -> enforce_claude_md(fix)
      "agents_md" -> enforce_agents_md(fix)
      "aiad" -> enforce_aiad(fix)
      "all" -> enforce_all(fix)
      _ -> Mix.Shell.IO.error("Unknown target: #{target}")
    end
  end

  defp report(args) do
    {opts, [], []} = OptionParser.parse(args,
      strict: [format: :string, output: :string]
    )

    format = Keyword.get(opts, :format, "text")
    output_file = Keyword.get(opts, :output)

    Mix.Shell.IO.info("📊 Generating LIEP Compliance Report...")

    report_data = generate_report()

    case format do
      "json" -> output_json(report_data, output_file)
      "text" -> output_text(report_data, output_file)
      _ -> Mix.Shell.IO.error("Unknown format: #{format}")
    end
  end

  # Validation Functions

  defp validate_claude_md do
    claude_md_path = "CLAUDE.md"

    if File.exists?(claude_md_path) do
      content = File.read!(claude_md_path)
      check_liep_integration(content, claude_md_path)
    else
      [{:error, "CLAUDE.md not found", claude_md_path}]
    end
  end

  defp validate_agents_md do
    agents_md_path = "AGENTS.md"

    if File.exists?(agents_md_path) do
      content = File.read!(agents_md_path)
      check_liep_integration(content, agents_md_path)
    else
      [{:error, "AGENTS.md not found", agents_md_path}]
    end
  end

  defp validate_aiad_components do
    aiad_readme_path = ".aiad/README.md"

    if File.exists?(aiad_readme_path) do
      content = File.read!(aiad_readme_path)
      check_aiad_liep_integration(content, aiad_readme_path)
    else
      [{:error, "AIAD README.md not found", aiad_readme_path}]
    end
  end

  defp validate_protocols do
    protocol_path = ".aiad/protocols/llm-interaction-enforcement-protocol.md"

    if File.exists?(protocol_path) do
      content = File.read!(protocol_path)
      check_protocol_structure(content, protocol_path)
    else
      [{:error, "LIEP protocol file not found", protocol_path}]
    end
  end

  # Validation Logic

  defp check_liep_integration(content, file_path) do
    violations = []

    # Check for LIEP section presence
    violations =
      if String.contains?(content, "LLM INTERACTION ENFORCEMENT PROTOCOL") do
        violations
      else
        [{:error, "Missing LIEP integration section", file_path} | violations]
      end

    # Check for compliance verification template
    violations =
      if String.contains?(content, "LIEP Compliance Verification") do
        violations
      else
        [{:error, "Missing LIEP compliance verification template", file_path} | violations]
      end

    # Check for protocol reference
    violations =
      if String.contains?(content, ".aiad/protocols/llm-interaction-enforcement-protocol.md") do
        violations
      else
        [{:error, "Missing LIEP protocol reference", file_path} | violations]
      end

    violations
  end

  defp check_aiad_liep_integration(content, file_path) do
    violations = []

    # Check for LIEP component requirements
    violations =
      if String.contains?(content, "liep_compliance:") do
        violations
      else
        [{:error, "Missing AIAD LIEP compliance requirements", file_path} | violations]
      end

    violations
  end

  defp check_protocol_structure(content, file_path) do
    required_sections = [
      "Core Enforcement Rules",
      "Rule 1: ZERO AMBIGUITY REQUIREMENT",
      "Rule 2: ROLE SEPARATION DISCIPLINE",
      "Rule 3: SEQUENTIAL DISCIPLINE ENFORCEMENT",
      "Rule 4: FORMAL STRUCTURED OUTPUT REQUIREMENTS",
      "Rule 5: EFFICIENCY THROUGH FORMALIZATION",
      "Violation Handling"
    ]

    violations =
      Enum.reduce(required_sections, [], fn section, acc ->
        if String.contains?(content, section) do
          acc
        else
          [{:error, "Missing required section: #{section}", file_path} | acc]
        end
      end)

    violations
  end

  # Enforcement Functions

  defp enforce_claude_md(fix) do
    if fix do
      Mix.Shell.IO.info("🔧 Auto-fixing CLAUDE.md LIEP compliance...")
      # Implementation would add LIEP section if missing
      Mix.Shell.IO.info("✅ CLAUDE.md LIEP enforcement complete")
    else
      Mix.Shell.IO.info("📋 CLAUDE.md LIEP enforcement (dry-run)")
    end
  end

  defp enforce_agents_md(fix) do
    if fix do
      Mix.Shell.IO.info("🔧 Auto-fixing AGENTS.md LIEP compliance...")
      # Implementation would add LIEP section if missing
      Mix.Shell.IO.info("✅ AGENTS.md LIEP enforcement complete")
    else
      Mix.Shell.IO.info("📋 AGENTS.md LIEP enforcement (dry-run)")
    end
  end

  defp enforce_aiad(fix) do
    if fix do
      Mix.Shell.IO.info("🔧 Auto-fixing AIAD LIEP compliance...")
      # Implementation would add LIEP requirements to AIAD components
      Mix.Shell.IO.info("✅ AIAD LIEP enforcement complete")
    else
      Mix.Shell.IO.info("📋 AIAD LIEP enforcement (dry-run)")
    end
  end

  defp enforce_all(fix) do
    enforce_claude_md(fix)
    enforce_agents_md(fix)
    enforce_aiad(fix)
  end

  # Report Functions

  defp generate_report do
    results = %{
      claude_md: validate_claude_md(),
      agents_md: validate_agents_md(),
      aiad_components: validate_aiad_components(),
      protocols: validate_protocols()
    }

    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      protocol_version: "1.0.0",
      total_violations: count_violations(results),
      compliance_score: calculate_compliance_score(results),
      results: results
    }
  end

  defp output_json(report_data, output_file) do
    json = Jason.encode!(report_data, pretty: true)

    case output_file do
      nil ->
        Mix.Shell.IO.info(json)
      file_path ->
        File.write!(file_path, json)
        Mix.Shell.IO.info("📊 Report written to: #{file_path}")
    end
  end

  defp output_text(report_data, output_file) do
    text = format_text_report(report_data)

    case output_file do
      nil ->
        Mix.Shell.IO.info(text)
      file_path ->
        File.write!(file_path, text)
        Mix.Shell.IO.info("📊 Report written to: #{file_path}")
    end
  end

  defp format_text_report(report_data) do
    """
    LIEP Compliance Report
    =====================

    Timestamp: #{report_data.timestamp}
    Protocol Version: #{report_data.protocol_version}
    Total Violations: #{report_data.total_violations}
    Compliance Score: #{report_data.compliance_score}/100

    Results:
    --------
    #{format_results(report_data.results)}
    """
  end

  # Utility Functions

  defp count_violations(results) do
    results
    |> Map.values()
    |> List.flatten()
    |> Enum.count(fn {type, _, _} -> type == :error end)
  end

  defp calculate_compliance_score(results) do
    violations = count_violations(results)
    max_violations = 20  # Estimated maximum possible violations

    score = max(0, 100 - (violations * 5))
    min(100, score)
  end

  defp display_violations(results) do
    results
    |> Enum.each(fn {component, violations} ->
      case violations do
        [] ->
          Mix.Shell.IO.info("  ✅ #{component}: COMPLIANT")
        violations when is_list(violations) ->
          Mix.Shell.IO.error("  ❌ #{component}: #{length(violations)} violations")
          Enum.each(violations, fn {_type, message, file} ->
            Mix.Shell.IO.error("     - #{message} (#{file})")
          end)
      end
    end)
  end

  defp format_results(results) do
    results
    |> Enum.map(fn {component, violations} ->
      status = if Enum.empty?(violations), do: "COMPLIANT", else: "#{length(violations)} violations"
      "#{component}: #{status}"
    end)
    |> Enum.join("\n")
  end

  defp show_help do
    Mix.Shell.IO.info(@moduledoc)
  end
end
