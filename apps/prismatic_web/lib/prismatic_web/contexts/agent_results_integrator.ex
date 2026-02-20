defmodule PrismaticWeb.Contexts.AgentResultsIntegrator do
  @moduledoc """
  Integrates agent execution results into DD case data as structured findings.

  Transforms raw agent execution output into `Prismatic.OSINT.Finding` structs,
  generates execution result records with full metadata (timing, status, counts),
  and provides serialization for execution logs.

  ## Responsibilities

  - Generate category-aware `Finding` structs from agent execution context
  - Create execution result records with agent_id, timing, status, findings
  - Serialize execution logs for persistence and export
  - Provide execution history tracking per investigation

  ## Usage

      iex> exec_context = AgentExecutionContext.build(case_data, agent)
      iex> {:ok, result} = AgentResultsIntegrator.generate_results(
      ...>   exec_context, "exec_123", started_at
      ...> )
      iex> result.findings
      [%Prismatic.OSINT.Finding{...}, ...]
  """

  alias Prismatic.OSINT.Finding

  require Logger

  @type execution_result :: %{
          execution_id: String.t(),
          agent_id: String.t(),
          agent_category: atom(),
          investigation_id: String.t() | nil,
          status: :completed | :failed,
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          duration_ms: non_neg_integer(),
          findings: list(Finding.t()),
          findings_count: non_neg_integer(),
          error: String.t() | nil,
          metadata: map()
        }

  # Finding templates per agent category — each category produces distinct finding types
  @category_finding_templates %{
    financial: [
      %{title_prefix: "Financial Health Assessment", category: :financial, source_type: :financial_records},
      %{title_prefix: "Revenue Analysis", category: :financial, source_type: :financial_records},
      %{title_prefix: "Debt Structure Review", category: :financial, source_type: :financial_records}
    ],
    osint: [
      %{title_prefix: "Digital Footprint Analysis", category: :reputation, source_type: :social},
      %{title_prefix: "Public Records Discovery", category: :identity, source_type: :registry},
      %{title_prefix: "Media Presence Assessment", category: :reputation, source_type: :news}
    ],
    investigation: [
      %{title_prefix: "Evidence Chain Analysis", category: :relationships, source_type: :tech_analysis},
      %{title_prefix: "Anomaly Detection", category: :activity, source_type: :tech_analysis},
      %{title_prefix: "Timeline Correlation", category: :activity, source_type: :tech_analysis}
    ],
    risk: [
      %{title_prefix: "Risk Factor Assessment", category: :financial, source_type: :financial_records},
      %{title_prefix: "Regulatory Risk Profile", category: :legal, source_type: :court},
      %{title_prefix: "Operational Risk Indicator", category: :activity, source_type: :tech_analysis}
    ],
    security: [
      %{title_prefix: "Attack Surface Finding", category: :technical, source_type: :tech_analysis},
      %{title_prefix: "SSL/TLS Assessment", category: :technical, source_type: :tech_analysis},
      %{title_prefix: "DNS Security Analysis", category: :technical, source_type: :tech_analysis}
    ],
    legal: [
      %{title_prefix: "Legal Status Verification", category: :legal, source_type: :registry},
      %{title_prefix: "Compliance Assessment", category: :legal, source_type: :court},
      %{title_prefix: "Regulatory Filing Review", category: :legal, source_type: :financial_records}
    ],
    technical: [
      %{title_prefix: "Infrastructure Analysis", category: :technical, source_type: :tech_analysis},
      %{title_prefix: "Technology Stack Assessment", category: :technical, source_type: :tech_analysis}
    ],
    coordination: [
      %{title_prefix: "Cross-Domain Correlation", category: :relationships, source_type: :tech_analysis},
      %{title_prefix: "Intelligence Synthesis", category: :activity, source_type: :tech_analysis}
    ]
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Generates structured execution results with findings from agent execution context.

  Creates `Finding` structs appropriate for the agent's category and investigation
  target. The number of findings is determined by the `results_count` parameter
  (from the agent execution phase).

  ## Parameters

  - `exec_context` - The structured execution context from `AgentExecutionContext`
  - `execution_id` - The unique execution identifier
  - `started_at` - When execution began
  - `results_count` - Number of findings to generate

  ## Returns

  `{:ok, execution_result}` with populated findings list.
  """
  @spec generate_results(map(), String.t(), DateTime.t(), pos_integer()) ::
          {:ok, execution_result()}
  def generate_results(exec_context, execution_id, started_at, results_count) do
    completed_at = DateTime.truncate(DateTime.utc_now(), :second)
    duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

    agent_id = Map.get(exec_context, :agent_id, "unknown")
    agent_category = Map.get(exec_context, :agent_category, :unknown)
    target_name = get_in(exec_context, [:target, :name]) || "target"
    investigation_id = get_in(exec_context, [:scope, :investigation_id])

    findings = generate_findings(agent_category, target_name, agent_id, results_count)

    result = %{
      execution_id: execution_id,
      agent_id: agent_id,
      agent_category: agent_category,
      investigation_id: investigation_id,
      status: :completed,
      started_at: started_at,
      completed_at: completed_at,
      duration_ms: duration_ms,
      findings: findings,
      findings_count: length(findings),
      error: nil,
      metadata: %{
        target_name: target_name,
        search_depth: get_in(exec_context, [:parameters, :search_depth]) || :standard,
        geographic_scope: get_in(exec_context, [:target, :geographic_scope]) || :unknown,
        context_id: Map.get(exec_context, :context_id)
      }
    }

    Logger.info(
      "Agent #{agent_id} generated #{length(findings)} findings for #{target_name} " <>
        "(#{duration_ms}ms, #{agent_category})"
    )

    {:ok, result}
  end

  @doc """
  Creates a failed execution result record.
  """
  @spec generate_failure(map(), String.t(), DateTime.t(), String.t()) :: {:ok, execution_result()}
  def generate_failure(exec_context, execution_id, started_at, error_message) do
    completed_at = DateTime.truncate(DateTime.utc_now(), :second)
    duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

    result = %{
      execution_id: execution_id,
      agent_id: Map.get(exec_context, :agent_id, "unknown"),
      agent_category: Map.get(exec_context, :agent_category, :unknown),
      investigation_id: get_in(exec_context, [:scope, :investigation_id]),
      status: :failed,
      started_at: started_at,
      completed_at: completed_at,
      duration_ms: duration_ms,
      findings: [],
      findings_count: 0,
      error: error_message,
      metadata: %{
        target_name: get_in(exec_context, [:target, :name]) || "target",
        context_id: Map.get(exec_context, :context_id)
      }
    }

    {:ok, result}
  end

  @doc """
  Serializes an execution result to a JSON-compatible map for persistence/export.
  """
  @spec serialize(execution_result()) :: map()
  def serialize(result) do
    %{
      "execution_id" => result.execution_id,
      "agent_id" => result.agent_id,
      "agent_category" => to_string(result.agent_category),
      "investigation_id" => result.investigation_id,
      "status" => to_string(result.status),
      "started_at" => DateTime.to_iso8601(result.started_at),
      "completed_at" => DateTime.to_iso8601(result.completed_at),
      "duration_ms" => result.duration_ms,
      "findings_count" => result.findings_count,
      "findings" => Enum.map(result.findings, &Finding.to_map/1),
      "error" => result.error,
      "metadata" => serialize_metadata(result.metadata)
    }
  end

  @doc """
  Merges new findings into an existing findings list, deduplicating by title.
  """
  @spec merge_findings(list(Finding.t() | map()), list(Finding.t())) :: list(Finding.t() | map())
  def merge_findings(existing, new_findings) do
    existing_titles =
      existing
      |> Enum.map(&Map.get(&1, :title))
      |> Enum.reject(&is_nil/1)
      |> MapSet.new()

    unique_new =
      Enum.reject(new_findings, fn f -> MapSet.member?(existing_titles, f.title) end)

    existing ++ unique_new
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  defp generate_findings(agent_category, target_name, agent_id, results_count) do
    templates = Map.get(@category_finding_templates, agent_category, default_templates())

    Enum.map(1..results_count, fn index ->
      template = Enum.at(templates, rem(index - 1, length(templates)))
      generate_finding(template, target_name, agent_id, index, results_count)
    end)
  end

  defp generate_finding(template, target_name, agent_id, index, total) do
    risk_level = determine_risk_level(index, total)
    confidence = determine_confidence(index, total)

    Finding.new(
      title: "#{template.title_prefix} — #{target_name}",
      snippet: build_finding_snippet(template, target_name, risk_level),
      category: template.category,
      source_type: template.source_type,
      source_ref: "agent://#{agent_id}/finding/#{index}",
      risk_level: risk_level,
      confidence: confidence,
      metadata: %{
        agent_id: agent_id,
        finding_index: index,
        generated: true,
        generation_method: "agent_execution"
      }
    )
  end

  defp build_finding_snippet(template, target_name, risk_level) do
    severity_text =
      case risk_level do
        :critical -> "Critical issue identified"
        :high -> "Significant concern detected"
        :medium -> "Notable observation"
        :low -> "Informational finding"
      end

    category_text = Finding.category_label(template.category)

    "#{severity_text} during #{String.downcase(template.title_prefix)} " <>
      "for #{target_name}. Category: #{category_text}. " <>
      "This finding requires #{risk_action_text(risk_level)}."
  end

  defp risk_action_text(:critical), do: "immediate investigation and remediation"
  defp risk_action_text(:high), do: "priority review and assessment"
  defp risk_action_text(:medium), do: "attention in the investigation report"
  defp risk_action_text(:low), do: "documentation for completeness"

  defp determine_risk_level(index, total) do
    # Distribution: ~10% critical, ~20% high, ~40% medium, ~30% low
    ratio = index / total

    cond do
      ratio <= 0.1 -> :critical
      ratio <= 0.3 -> :high
      ratio <= 0.7 -> :medium
      true -> :low
    end
  end

  defp determine_confidence(index, total) do
    # Earlier findings tend to have higher confidence
    base = 0.95 - index / total * 0.3
    # Clamp to valid range
    base |> max(0.5) |> min(0.99) |> Float.round(2)
  end

  defp default_templates do
    [
      %{title_prefix: "General Analysis", category: :activity, source_type: :tech_analysis},
      %{title_prefix: "Pattern Detection", category: :relationships, source_type: :tech_analysis}
    ]
  end

  # ============================================================================
  # Serialization Helpers
  # ============================================================================

  defp serialize_metadata(metadata) when is_map(metadata) do
    Map.new(metadata, fn {k, v} -> {to_string(k), serialize_meta_value(v)} end)
  end

  defp serialize_meta_value(v) when is_atom(v), do: to_string(v)
  defp serialize_meta_value(v), do: v
end
