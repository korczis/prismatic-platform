defmodule Prismatic.LlmPvm.MacroRegistry do
  @moduledoc """
  Registry of LLM-PVM macros with metadata, validation, and search capabilities.

  Provides centralized access to macro definitions, usage patterns, and
  documentation for the REPL interface.
  """

  require Logger

  @type macro_info :: %{
          name: String.t(),
          description: String.t(),
          category: String.t(),
          parameters: [String.t()],
          example: String.t(),
          sha256: String.t()
        }

  # Macro categories
  @categories [
    "workflow",
    "validation",
    "communication",
    "monitoring",
    "security",
    "integration"
  ]

  @doc """
  Get all available macros with metadata.
  """
  @spec get_all_macros() :: [macro_info()]
  def get_all_macros do
    [
      %{
        name: "HYGIENE_CHECK",
        description: "Automated code quality and style verification",
        category: "validation",
        parameters: ["target", "ruleset"],
        example: "HYGIENE_CHECK(src/**, strict)",
        sha256: "***REMOVED***"
      },
      %{
        name: "COMPILE",
        description: "Compile source code with error handling",
        category: "workflow",
        parameters: ["source", "target", "options"],
        example: "COMPILE(src/, build/, --warnings-as-errors)",
        sha256: "b2c3d4e5f6789a1..."
      },
      %{
        name: "VALIDATE",
        description: "Validate output against specifications",
        category: "validation",
        parameters: ["target", "schema"],
        example: "VALIDATE(output.json, schema.json)",
        sha256: "c3d4e5f6789a1b2..."
      },
      %{
        name: "REPORT",
        description: "Generate comprehensive status report",
        category: "communication",
        parameters: ["format", "destination"],
        example: "REPORT(markdown, reports/)",
        sha256: "d4e5f6789a1b2c3..."
      },
      %{
        name: "EMERGENCY_DETECTED",
        description: "Trigger emergency response protocols",
        category: "monitoring",
        parameters: ["severity", "source"],
        example: "EMERGENCY_DETECTED(critical, system_monitor)",
        sha256: "e5f6789a1b2c3d4..."
      },
      %{
        name: "ALERT_TEAM",
        description: "Send notifications to response team",
        category: "communication",
        parameters: ["channels", "message"],
        example: "ALERT_TEAM([slack, email], emergency_msg)",
        sha256: "f6789a1b2c3d4e5..."
      },
      %{
        name: "ASSESS_SCOPE",
        description: "Evaluate impact and required resources",
        category: "workflow",
        parameters: ["incident", "criteria"],
        example: "ASSESS_SCOPE(incident_id, impact_matrix)",
        sha256: "789a1b2c3d4e5f6..."
      },
      %{
        name: "COORDINATE_RESPONSE",
        description: "Orchestrate multi-team response efforts",
        category: "workflow",
        parameters: ["teams", "coordination_plan"],
        example: "COORDINATE_RESPONSE([ops, dev], response_plan)",
        sha256: "89a1b2c3d4e5f67..."
      },
      %{
        name: "MONITOR_PROGRESS",
        description: "Track resolution progress and metrics",
        category: "monitoring",
        parameters: ["metrics", "thresholds"],
        example: "MONITOR_PROGRESS([recovery_time, error_rate], sla_limits)",
        sha256: "9a1b2c3d4e5f678..."
      },
      %{
        name: "CLOSE_INCIDENT",
        description: "Finalize incident resolution and documentation",
        category: "workflow",
        parameters: ["incident_id", "post_mortem"],
        example: "CLOSE_INCIDENT(INC-2024-001, post_mortem.md)",
        sha256: "***REMOVED***"
      },
      %{
        name: "FEATURE_REQUEST",
        description: "Initialize new feature development workflow",
        category: "workflow",
        parameters: ["requirements", "priority"],
        example: "FEATURE_REQUEST(req_doc.md, high)",
        sha256: "1b2c3d4e5f6789a..."
      },
      %{
        name: "ANALYZE_REQUIREMENTS",
        description: "Break down and validate feature requirements",
        category: "validation",
        parameters: ["requirements", "stakeholders"],
        example: "ANALYZE_REQUIREMENTS(requirements.md, [pm, eng, qa])",
        sha256: "b2c3d4e5f6789a1..."
      }
    ]
  end

  @doc """
  Get macros by category.
  """
  @spec get_macros_by_category(String.t()) :: [macro_info()]
  def get_macros_by_category(category) when category in @categories do
    get_all_macros()
    |> Enum.filter(&(&1.category == category))
  end

  def get_macros_by_category(_invalid_category), do: []

  @doc """
  Get available categories.
  """
  @spec get_categories() :: [String.t()]
  def get_categories, do: @categories

  @doc """
  Search macros by name or description.
  """
  @spec search_macros(String.t()) :: [macro_info()]
  def search_macros(query) when is_binary(query) do
    normalized_query = String.downcase(String.trim(query))

    if String.length(normalized_query) < 2 do
      []
    else
      get_all_macros()
      |> Enum.filter(fn macro ->
        String.contains?(String.downcase(macro.name), normalized_query) or
          String.contains?(String.downcase(macro.description), normalized_query)
      end)
    end
  end

  @doc """
  Get macro by exact name.
  """
  @spec get_macro(String.t()) :: macro_info() | nil
  def get_macro(name) when is_binary(name) do
    get_all_macros()
    |> Enum.find(&(&1.name == name))
  end

  @doc """
  Validate macro names in PVM code.
  """
  @spec validate_macro_usage(String.t()) :: {:ok, [String.t()]} | {:error, [String.t()]}
  def validate_macro_usage(pvm_code) when is_binary(pvm_code) do
    used_macros = extract_macros_from_code(pvm_code)
    known_macro_names = get_all_macros() |> Enum.map(& &1.name) |> MapSet.new()

    unknown_macros =
      used_macros
      |> MapSet.new()
      |> MapSet.difference(known_macro_names)
      |> MapSet.to_list()

    if Enum.empty?(unknown_macros) do
      {:ok, MapSet.to_list(MapSet.new(used_macros))}
    else
      {:error, unknown_macros}
    end
  end

  @doc """
  Get macro suggestions based on partial input.
  """
  @spec get_suggestions(String.t()) :: [String.t()]
  def get_suggestions(partial) when is_binary(partial) do
    normalized_partial = String.upcase(String.trim(partial))

    case normalized_partial do
      "" ->
        []

      _ ->
        get_all_macros()
        |> Enum.filter(fn macro ->
          String.starts_with?(macro.name, normalized_partial)
        end)
        |> Enum.map(& &1.name)
        |> Enum.sort()
    end
  end

  @doc """
  Get usage statistics for macros (mock data for demo).
  """
  @spec get_usage_stats() :: %{String.t() => integer()}
  def get_usage_stats do
    %{
      "HYGIENE_CHECK" => 145,
      "COMPILE" => 89,
      "VALIDATE" => 67,
      "REPORT" => 34,
      "EMERGENCY_DETECTED" => 12,
      "ALERT_TEAM" => 8,
      "FEATURE_REQUEST" => 23,
      "ANALYZE_REQUIREMENTS" => 19
    }
  end

  @doc """
  Get macro relationships and common patterns.
  """
  @spec get_macro_patterns() :: [%{pattern: String.t(), frequency: integer()}]
  def get_macro_patterns do
    [
      %{pattern: "HYGIENE_CHECK → COMPILE → VALIDATE", frequency: 45},
      %{pattern: "EMERGENCY_DETECTED → ALERT_TEAM → ASSESS_SCOPE", frequency: 8},
      %{pattern: "FEATURE_REQUEST → ANALYZE_REQUIREMENTS", frequency: 23},
      %{pattern: "COMPILE → VALIDATE → REPORT", frequency: 34},
      %{pattern: "MONITOR_PROGRESS → CLOSE_INCIDENT", frequency: 12}
    ]
  end

  # Private Functions

  defp extract_macros_from_code(pvm_code) do
    # Extract potential macro names (uppercase identifiers)
    Regex.scan(~r/\b[A-Z][A-Z0-9_]*\b/, pvm_code)
    |> Enum.map(&hd/1)
    |> Enum.uniq()
    |> Enum.reject(fn word ->
      # Filter out operators and keywords
      word in ["→", "AND", "OR", "NOT", "IF", "THEN", "ELSE", "TRUE", "FALSE"]
    end)
  end
end
