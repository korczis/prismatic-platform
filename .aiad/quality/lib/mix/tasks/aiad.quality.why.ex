defmodule Mix.Tasks.Aiad.Quality.Why do
  @moduledoc """
  Mycelial Quality Organism - Explainability Engine

  Provides detailed explanations for quality gate failures, incidents,
  and historical context to help developers understand and remediate issues.

  ## Usage

      # Explain specific incident
      mix aiad.quality.why --incident abc123def456

      # Explain why a gate exists and what it checks
      mix aiad.quality.why --gate memory_safety

      # Explain quality issues for specific file
      mix aiad.quality.why --file lib/my_module.ex

      # Get historical context for current failures
      mix aiad.quality.why --history

      # Generate remediation suggestions
      mix aiad.quality.why --suggest

  ## Output Formats

      # Human-readable explanations
      mix aiad.quality.why --incident abc123 --format text

      # Machine-readable JSON
      mix aiad.quality.why --incident abc123 --format json

      # Markdown for documentation
      mix aiad.quality.why --incident abc123 --format markdown

  ## Authority

  AIAD Six Sigma PSYCHO MODE - Educational and Diagnostic Tool
  """

  use Mix.Task

  alias Prismatic.AIAD.Quality.{ContractLoader, ExplainabilityEngine, HistoricalAnalyzer}

  @switches [
    incident: :string,
    gate: :string,
    file: :string,
    history: :boolean,
    suggest: :boolean,
    format: :string,
    verbose: :boolean,
    depth: :integer
  ]

  @aliases [
    i: :incident,
    g: :gate,
    f: :file,
    h: :history,
    s: :suggest,
    v: :verbose,
    d: :depth
  ]

  def run(args) do
    {options, _argv, _errors} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    incident_id = Keyword.get(options, :incident)
    gate_name = Keyword.get(options, :gate)
    file_path = Keyword.get(options, :file)
    show_history = Keyword.get(options, :history, false)
    suggest_remediation = Keyword.get(options, :suggest, false)
    format = parse_safe_format_atom(Keyword.get(options, :format, "text"))
    verbose = Keyword.get(options, :verbose, false)
    depth = Keyword.get(options, :depth, 10)

    # Load contract for context
    contract = load_contract_safely()

    cond do
      incident_id ->
        explain_incident(incident_id, contract, format, depth)

      gate_name ->
        explain_gate(gate_name, contract, format, verbose)

      file_path ->
        explain_file_issues(file_path, contract, format, depth)

      show_history ->
        show_historical_context(contract, format, depth)

      suggest_remediation ->
        suggest_remediation_actions(contract, format)

      true ->
        show_usage_help()
    end
  end

  # ============================================================================
  # INCIDENT EXPLANATION
  # ============================================================================

  defp explain_incident(incident_id, contract, format, depth) do
    case find_incident(incident_id) do
      {:ok, incident, evidence_bundle} ->
        explanation = ExplainabilityEngine.explain_incident(incident, evidence_bundle, contract, depth)
        output_explanation(explanation, format)

      {:error, :not_found} ->
        Mix.shell().error("❌ Incident not found: #{incident_id}")
        suggest_available_incidents()
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Error loading incident: #{reason}")
        System.halt(1)
    end
  end

  defp find_incident(incident_id) do
    # Search in latest evidence first
    latest_path = ".aiad/quality/evidence/latest"

    if File.exists?(latest_path) do
      case search_incident_in_bundle(incident_id, latest_path) do
        {:ok, incident} ->
          evidence_bundle = load_evidence_bundle(latest_path)
          {:ok, incident, evidence_bundle}

        {:error, :not_found} ->
          # Search in historical evidence
          search_incident_in_history(incident_id)
      end
    else
      {:error, :no_evidence}
    end
  end

  defp search_incident_in_bundle(incident_id, bundle_path) do
    incidents_dir = Path.join(bundle_path, "incidents")

    if File.exists?(incidents_dir) do
      incidents_dir
      |> File.ls!()
      |> Enum.find_value(fn filename ->
        if String.starts_with?(filename, incident_id) do
          incident_path = Path.join(incidents_dir, filename)
          incident_content = File.read!(incident_path)
          {:ok, Jason.decode!(incident_content)}
        end
      end) || {:error, :not_found}
    else
      {:error, :not_found}
    end
  end

  defp search_incident_in_history(incident_id) do
    history_dir = ".aiad/quality/evidence/history"

    if File.exists?(history_dir) do
      history_dir
      |> File.ls!()
      |> Enum.sort(:desc)  # Most recent first
      |> Enum.find_value(fn bundle_name ->
        bundle_path = Path.join(history_dir, bundle_name)

        case search_incident_in_bundle(incident_id, bundle_path) do
          {:ok, incident} ->
            evidence_bundle = load_evidence_bundle(bundle_path)
            {:ok, incident, evidence_bundle}

          {:error, :not_found} ->
            nil
        end
      end) || {:error, :not_found}
    else
      {:error, :not_found}
    end
  end

  defp suggest_available_incidents do
    Mix.shell().info("💡 Available recent incidents:")

    latest_path = ".aiad/quality/evidence/latest"

    if File.exists?(latest_path) do
      incidents_dir = Path.join(latest_path, "incidents")

      if File.exists?(incidents_dir) do
        incidents_dir
        |> File.ls!()
        |> Enum.take(5)
        |> Enum.each(fn filename ->
          incident_id = String.replace(filename, ".json", "")
          Mix.shell().info("  - #{incident_id}")
        end)
      else
        Mix.shell().info("  (No incidents in latest evidence)")
      end
    else
      Mix.shell().info("  (No evidence bundles found)")
    end
  end

  # ============================================================================
  # GATE EXPLANATION
  # ============================================================================

  defp explain_gate(gate_name_str, contract, format, verbose) do
    gate_name = parse_safe_gate_atom(gate_name_str)

    case find_gate_config(gate_name, contract) do
      {:ok, gate_config, gate_path} ->
        explanation = ExplainabilityEngine.explain_gate(gate_name, gate_config, gate_path, contract, verbose)
        output_explanation(explanation, format)

      {:error, :not_found} ->
        Mix.shell().error("❌ Gate not found: #{gate_name}")
        suggest_available_gates(contract)
        System.halt(1)
    end
  end

  defp find_gate_config(gate_name, contract) do
    # Check L1 logic gates
    if gate_config = contract.gates[:l1_logic][gate_name] do
      {:ok, gate_config, [:l1_logic, gate_name]}
    # Check L2 neural gates
    elsif gate_config = contract.gates[:l2_neural][gate_name] do
      {:ok, gate_config, [:l2_neural, gate_name]}
    # Check L3 linguistic gates
    elsif gate_config = contract.gates[:l3_linguistic][gate_name] do
      {:ok, gate_config, [:l3_linguistic, gate_name]}
    # Check flat structure
    elsif gate_config = contract.gates[gate_name] do
      {:ok, gate_config, [gate_name]}
    else
      {:error, :not_found}
    end
  end

  defp suggest_available_gates(contract) do
    Mix.shell().info("💡 Available quality gates:")

    contract.gates
    |> Enum.each(fn {layer, gates} when is_map(gates) ->
      Mix.shell().info("  #{layer}:")

      Enum.each(gates, fn {gate_name, _config} ->
        Mix.shell().info("    - #{gate_name}")
      end)
    end)
  end

  # ============================================================================
  # FILE EXPLANATION
  # ============================================================================

  defp explain_file_issues(file_path, contract, format, depth) do
    if File.exists?(file_path) do
      explanation = ExplainabilityEngine.explain_file_issues(file_path, contract, depth)
      output_explanation(explanation, format)
    else
      Mix.shell().error("❌ File not found: #{file_path}")
      System.halt(1)
    end
  end

  # ============================================================================
  # HISTORICAL CONTEXT
  # ============================================================================

  defp show_historical_context(contract, format, depth) do
    historical_data = HistoricalAnalyzer.analyze_recent_runs(depth)
    explanation = ExplainabilityEngine.explain_historical_context(historical_data, contract)
    output_explanation(explanation, format)
  end

  # ============================================================================
  # REMEDIATION SUGGESTIONS
  # ============================================================================

  defp suggest_remediation_actions(contract, format) do
    # Get latest evidence to analyze current issues
    latest_path = ".aiad/quality/evidence/latest"

    if File.exists?(latest_path) do
      evidence_bundle = load_evidence_bundle(latest_path)
      suggestions = ExplainabilityEngine.generate_remediation_suggestions(evidence_bundle, contract)
      output_explanation(suggestions, format)
    else
      Mix.shell().info("ℹ️  No recent quality runs found. Run 'mix aiad.quality.run' first.")
    end
  end

  # ============================================================================
  # OUTPUT FORMATTING
  # ============================================================================

  defp output_explanation(explanation, format) do
    case format do
      :text ->
        output_text_explanation(explanation)

      :json ->
        output_json_explanation(explanation)

      :markdown ->
        output_markdown_explanation(explanation)

      _ ->
        Mix.shell().error("❌ Unknown format: #{format}")
        System.halt(1)
    end
  end

  defp output_text_explanation(explanation) do
    Mix.shell().info(explanation.title)
    Mix.shell().info(String.duplicate("=", String.length(explanation.title)))
    Mix.shell().info("")

    if explanation.summary do
      Mix.shell().info("📋 Summary:")
      Mix.shell().info(explanation.summary)
      Mix.shell().info("")
    end

    if explanation.details && length(explanation.details) > 0 do
      Mix.shell().info("🔍 Details:")

      Enum.each(explanation.details, fn detail ->
        Mix.shell().info("  • #{detail}")
      end)

      Mix.shell().info("")
    end

    if explanation.remediation && length(explanation.remediation) > 0 do
      Mix.shell().info("🔧 Remediation:")

      Enum.each(explanation.remediation, fn action ->
        Mix.shell().info("  → #{action}")
      end)

      Mix.shell().info("")
    end

    if explanation.references && length(explanation.references) > 0 do
      Mix.shell().info("📚 References:")

      Enum.each(explanation.references, fn reference ->
        Mix.shell().info("  - #{reference}")
      end)
    end
  end

  defp output_json_explanation(explanation) do
    json_output = Jason.encode!(explanation, pretty: true)
    Mix.shell().info(json_output)
  end

  defp output_markdown_explanation(explanation) do
    markdown = """
    # #{explanation.title}

    #{explanation.summary || ""}

    #{if explanation.details && length(explanation.details) > 0 do
      "## Details\n\n" <> Enum.map_join(explanation.details, "\n", &"- #{&1}")
    else
      ""
    end}

    #{if explanation.remediation && length(explanation.remediation) > 0 do
      "## Remediation\n\n" <> Enum.map_join(explanation.remediation, "\n", &"1. #{&1}")
    else
      ""
    end}

    #{if explanation.references && length(explanation.references) > 0 do
      "## References\n\n" <> Enum.map_join(explanation.references, "\n", &"- #{&1}")
    else
      ""
    end}
    """

    Mix.shell().info(markdown)
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp load_contract_safely do
    contract_path = ".aiad/quality/contract.yml"

    if File.exists?(contract_path) do
      case ContractLoader.load_contract(contract_path) do
        {:ok, contract} -> contract
        {:error, reason} ->
          Mix.shell().error("⚠️  Warning: Could not load contract: #{reason}")
          %{}
      end
    else
      Mix.shell().error("⚠️  Warning: No quality contract found")
      %{}
    end
  end

  defp load_evidence_bundle(bundle_path) do
    report_path = Path.join(bundle_path, "report.json")

    if File.exists?(report_path) do
      report_content = File.read!(report_path)
      Jason.decode!(report_content)
    else
      %{}
    end
  end

  defp show_usage_help do
    Mix.shell().info("""
    🧬 Mycelial Quality Organism - Explainability Engine

    Usage:
      mix aiad.quality.why [OPTIONS]

    Options:
      --incident ID     Explain specific incident by ID
      --gate NAME       Explain why a quality gate exists and what it checks
      --file PATH       Explain quality issues for a specific file
      --history         Show historical context and trends
      --suggest         Generate remediation suggestions for current issues
      --format FORMAT   Output format: text (default), json, markdown
      --verbose         Include detailed technical information
      --depth N         Historical analysis depth (default: 10)

    Examples:
      mix aiad.quality.why --incident abc123def456
      mix aiad.quality.why --gate memory_safety --verbose
      mix aiad.quality.why --file lib/my_module.ex
      mix aiad.quality.why --history --format markdown
      mix aiad.quality.why --suggest

    For more information, see: docs/AIAD_QUALITY_OPERATIONS.md
    """)
  end
end
  # ============================================================================
  # MEMORY SAFETY HELPERS
  # ============================================================================

  defp parse_safe_format_atom(format_str) do
    case format_str do
      "text" -> :text
      "json" -> :json  
      "markdown" -> :markdown
      _ ->
        Mix.shell().error("❌ Invalid format: #{format_str}. Use: text, json, markdown")
        System.halt(1)
    end
  end

  defp parse_safe_gate_atom(gate_name_str) do
    # Safe gate name validation - only allow known gate patterns
    valid_gates = [
      "compile", "format", "memory_safety", "credo", "dialyzer", "test",
      "l1_logic_compile", "l1_logic_format", "l1_logic_memory_safety", 
      "l2_neural_memory_safety", "l2_neural_coverage",
      "l3_linguistic_complexity"
    ]

    if gate_name_str in valid_gates do
      String.to_existing_atom(gate_name_str)
    else
      Mix.shell().error("❌ Unknown gate: #{gate_name_str}")
      Mix.shell().info("Valid gates: #{Enum.join(valid_gates, ", ")}")
      System.halt(1)
    end
  rescue
    ArgumentError ->
      Mix.shell().error("❌ Invalid gate name: #{gate_name_str}")
      System.halt(1)
  end
