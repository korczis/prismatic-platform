defmodule Prismatic.Search.Indexes.Societies do
  @moduledoc """
  Societies vector memory index configuration.

  Indexes multi-agent society workflows and collaboration outputs.

  ## Use Cases
  - "Find societies for legal compliance analysis"
  - "Show societies with pending financial analysis tasks"
  - "Find all company profile reports generated last week"
  - "Retrieve societies that made high-confidence approval decisions"
  """

  @index_name "societies"

  def index_name, do: @index_name

  @spec settings() :: term()
  def settings do
    %{
      primaryKey: "id",
      searchableAttributes: [
        "name",
        "description",
        "task_descriptions",
        "artifact_titles",
        "decision_rationales",
        "tags"
      ],
      filterableAttributes: [
        "tags",
        "created_by",
        "org_id",
        "status",
        "task_status",
        "created_at",
        "updated_at"
      ],
      sortableAttributes: [
        "created_at",
        "updated_at",
        "task_count",
        "success_rate"
      ],
      rankingRules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ],
      typoTolerance: %{enabled: true},
      faceting: %{maxValuesPerFacet: 100},
      pagination: %{maxTotalHits: 10_000}
    }
  end

  @spec rbac_permissions() :: term()
  def rbac_permissions do
    %{
      read: "societies:read",
      write: "societies:write",
      admin: "societies:admin"
    }
  end

  @spec rbac_filter(term()) :: term()
  def rbac_filter(user_context) do
    case user_context.role do
      role when role in [:super_admin, :system_admin] ->
        nil

      _ ->
        "org_id = '#{user_context.org_id}' OR created_by = '#{user_context.user_id}'"
    end
  end

  @spec to_document(term(), term()) :: term()
  def to_document(society, embedding) do
    %{
      id: "society:#{society.id}",
      name: society.name,
      description: society.description,
      agents: society.agents || [],
      task_descriptions: extract_task_descriptions(society.tasks),
      artifact_titles: extract_artifact_titles(society.artifacts),
      decision_rationales: extract_decision_rationales(society.decisions),
      tags: society.tags || [],
      status: society.status,
      task_status: extract_task_status(society.tasks),
      task_count: length(society.tasks || []),
      success_rate: calculate_success_rate(society.run_history),
      created_by: society.created_by,
      org_id: society.org_id,
      created_at: society.created_at,
      updated_at: society.updated_at,
      embedding: embedding,
      metadata: society.metadata || %{}
    }
  end

  defp extract_task_descriptions(nil), do: []

  defp extract_task_descriptions(tasks) do
    Enum.map(tasks, &(&1.title || &1.description))
  end

  defp extract_artifact_titles(nil), do: []

  defp extract_artifact_titles(artifacts) do
    Enum.map(artifacts, & &1.title)
  end

  defp extract_decision_rationales(nil), do: []

  defp extract_decision_rationales(decisions) do
    Enum.map(decisions, & &1.rationale)
  end

  defp extract_task_status(nil), do: []

  defp extract_task_status(tasks) do
    Enum.map(tasks, & &1.status) |> Enum.uniq()
  end

  defp calculate_success_rate(nil), do: 0.0
  defp calculate_success_rate([]), do: 0.0

  defp calculate_success_rate(run_history) do
    successful = Enum.count(run_history, &(&1.status == "success"))
    (successful / length(run_history)) |> Float.round(2)
  end
end
