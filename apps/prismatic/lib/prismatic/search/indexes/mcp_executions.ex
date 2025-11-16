defmodule Prismatic.Search.Indexes.MCPExecutions do
  @moduledoc """
  MCP Executions vector memory index configuration.

  Indexes tool execution history for pattern analysis and debugging.

  ## Use Cases
  - "Show my agent deployments from yesterday"
  - "Find similar task executions that succeeded"
  - "Find failed executions for database optimization tasks"
  """

  @index_name "mcp_executions"

  def index_name, do: @index_name

  @spec settings() :: term()
  def settings do
    %{
      primaryKey: "id",
      searchableAttributes: [
        "tool_name",
        "request_summary",
        "response_summary",
        "error_details"
      ],
      filterableAttributes: [
        "tool_name",
        "user_id",
        "org_id",
        "society_id",
        "status",
        "timestamp",
        "duration_ms"
      ],
      sortableAttributes: [
        "timestamp",
        "duration_ms"
      ],
      rankingRules: [
        "words",
        "typo",
        "sort",
        "exactness"
      ],
      typoTolerance: %{enabled: true},
      pagination: %{maxTotalHits: 50_000}
    }
  end

  @spec rbac_permissions() :: term()
  def rbac_permissions do
    %{
      read: "mcp:executions:read",
      write: "mcp:exec",
      admin: "mcp:admin"
    }
  end

  @spec rbac_filter(term()) :: term()
  def rbac_filter(user_context) do
    cond do
      user_context.role in [:super_admin, :mcp_admin] ->
        nil

      user_context.org_id ->
        "org_id = '#{user_context.org_id}'"

      true ->
        "user_id = '#{user_context.user_id}'"
    end
  end

  @spec to_document(term(), term()) :: term()
  def to_document(execution, embedding) do
    %{
      id: "exec:#{execution.id}",
      tool_name: execution.tool_name,
      request_summary: summarize_request(execution.request),
      response_summary: summarize_response(execution.response),
      error_details: execution.error,
      status: execution.status,
      duration_ms: execution.duration_ms,
      user_id: execution.user_id,
      org_id: execution.org_id,
      society_id: execution.society_id,
      timestamp: execution.timestamp,
      embedding: embedding,
      metadata: execution.metadata || %{}
    }
  end

  defp summarize_request(request) when is_map(request) do
    Jason.encode!(request) |> String.slice(0, 500)
  end

  defp summarize_request(_), do: nil

  defp summarize_response(response) when is_map(response) do
    Jason.encode!(response) |> String.slice(0, 500)
  end

  defp summarize_response(_), do: nil
end
