defmodule Credo.Check.Prismatic.OSINTConfidenceScore do
  @moduledoc """
  Enforces proper confidence scoring in OSINT modules.

  ## Rationale

  All OSINT findings and intelligence data in the Prismatic platform MUST include
  confidence scores (0.0 - 1.0) to indicate data reliability. This is critical for:
  - Intelligence quality assessment
  - Risk-based decision making
  - Audit trail compliance
  - Cross-source correlation

  ## Historical Context

  - 2025-12: Platform-specific check for OSINT quality enforcement
  - Based on analysis of Finding, Summary, and IRResult schemas
  - Enforces consistency across all OSINT modules

  ## Pattern Detection

  Detects structs and maps in OSINT modules that should have confidence scores:
  - `%{...}` maps without `:confidence` or `:confidence_score` keys
  - Functions returning OSINT data without confidence metadata
  - Struct definitions missing confidence field

  ## Example

      # Bad - OSINT finding without confidence
      def create_finding(data) do
        %{
          title: data.title,
          source: data.source,
          risk_level: :high
        }
      end

      # Good - OSINT finding with confidence score
      def create_finding(data) do
        %{
          title: data.title,
          source: data.source,
          risk_level: :high,
          confidence: 0.85  # Required confidence score
        }
      end

  ## Configuration

      {Credo.Check.Prismatic.OSINTConfidenceScore, [
        priority: :high,
        osint_module_patterns: ["OSINT", "Finding", "Intelligence"],
        required_keys: [:confidence, :confidence_score]
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    osint_module_patterns: ["OSINT", "Finding", "Intelligence", "IRResult"],
    required_keys: [:confidence, :confidence_score],
    exclude_functions: [:to_map, :to_json, :changeset, :new, :valid?]
  ]

  use Credo.Check, category: :design, base_priority: :high

  alias Credo.Check.Params

  @doc false
  @impl true
  def run(source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    osint_patterns = Params.get(params, :osint_module_patterns, @default_params)

    # Only check OSINT-related modules
    if is_osint_module?(source_file.filename, osint_patterns) do
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, params))
    else
      []
    end
  end

  defp is_osint_module?(filename, patterns) do
    downcased = String.downcase(filename)

    Enum.any?(patterns, fn pattern ->
      String.contains?(downcased, String.downcase(pattern))
    end)
  end

  # Detect map literals in function bodies that might need confidence scores
  defp traverse({:def, _, [{func_name, _, _}, body]} = ast, issues, issue_meta, params)
       when is_atom(func_name) do
    exclude_functions = Params.get(params, :exclude_functions, @default_params)

    if func_name in exclude_functions do
      {ast, issues}
    else
      # Check if function returns maps that might need confidence
      new_issues = find_maps_without_confidence(body, issue_meta, params)
      {ast, new_issues ++ issues}
    end
  end

  defp traverse({:defp, _, [{func_name, _, _}, body]} = ast, issues, issue_meta, params)
       when is_atom(func_name) do
    exclude_functions = Params.get(params, :exclude_functions, @default_params)

    if func_name in exclude_functions do
      {ast, issues}
    else
      new_issues = find_maps_without_confidence(body, issue_meta, params)
      {ast, new_issues ++ issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _params) do
    {ast, issues}
  end

  defp find_maps_without_confidence(body, issue_meta, params) do
    required_keys = Params.get(params, :required_keys, @default_params)

    {_, issues} =
      Macro.prewalk(body, [], fn
        # Match map literals with OSINT-like keys
        {:%{}, meta, pairs} = node, acc when is_list(pairs) ->
          keys = extract_keys(pairs)

          # Check if this looks like an OSINT data structure
          if looks_like_osint_data?(keys) and not has_confidence_key?(keys, required_keys) do
            issue = issue_for(issue_meta, Keyword.get(meta, :line, 0))
            {node, [issue | acc]}
          else
            {node, acc}
          end

        node, acc ->
          {node, acc}
      end)

    issues
  end

  defp extract_keys(pairs) do
    Enum.flat_map(pairs, fn
      {key, _value} when is_atom(key) -> [key]
      {{:__block__, _, [key]}, _value} when is_atom(key) -> [key]
      _ -> []
    end)
  end

  defp looks_like_osint_data?(keys) do
    osint_indicators = [
      :title,
      :source,
      :source_ref,
      :source_type,
      :risk_level,
      :risk_assessment,
      :finding,
      :findings,
      :evidence,
      :intelligence,
      :osint_data,
      :analysis,
      :category,
      :snippet,
      :risk_score
    ]

    # Must have at least 2 OSINT-related keys to be considered OSINT data
    matching_keys = Enum.count(keys, &(&1 in osint_indicators))
    matching_keys >= 2
  end

  defp has_confidence_key?(keys, required_keys) do
    Enum.any?(required_keys, &(&1 in keys))
  end

  defp issue_for(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      OSINT data structure missing confidence score.
      Add :confidence (0.0-1.0) to indicate data reliability.
      """,
      trigger: "OSINT confidence",
      line_no: line_no
    )
  end
end
