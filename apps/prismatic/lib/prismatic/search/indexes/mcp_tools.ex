defmodule Prismatic.Search.Indexes.MCPTools do
  @moduledoc """
  MCP Tools vector memory index configuration.

  Indexes MCP tool descriptions and usage patterns for semantic tool discovery.

  ## Use Cases
  - "Find tools for database optimization"
  - "Which tool can handle real-time analytics?"
  - "Show fastest tools for data transformation"
  """

  @index_name "mcp_tools"

  def index_name, do: @index_name

  @spec settings() :: term()
  def settings do
    %{
      primaryKey: "id",
      searchableAttributes: [
        "name",
        "description",
        "category",
        "examples",
        "capabilities"
      ],
      filterableAttributes: [
        "category",
        "usage_count",
        "success_rate",
        "avg_duration_ms",
        "enabled",
        "deprecated"
      ],
      sortableAttributes: [
        "usage_count",
        "avg_duration_ms",
        "success_rate",
        "last_used"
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
      faceting: %{maxValuesPerFacet: 50},
      pagination: %{maxTotalHits: 1_000}
    }
  end

  @spec rbac_permissions() :: term()
  def rbac_permissions do
    %{
      read: "mcp:tools:read",
      write: "mcp:tools:write",
      admin: "mcp:admin"
    }
  end

  @spec rbac_filter(term()) :: term()
  def rbac_filter(_user_context) do
    # Tools are generally accessible to all MCP users
    # Filter deprecated tools
    "deprecated = false"
  end

  @spec to_document(term(), term()) :: term()
  def to_document(tool, embedding) do
    %{
      id: "tool:#{tool.name}",
      name: tool.name,
      description: tool.description,
      category: tool.category,
      examples: tool.examples || [],
      capabilities: tool.capabilities || [],
      parameters: tool.parameters,
      usage_count: tool.usage_count || 0,
      success_rate: tool.success_rate || 1.0,
      avg_duration_ms: tool.avg_duration_ms || 0,
      last_used: tool.last_used,
      enabled: tool.enabled != false,
      deprecated: tool.deprecated || false,
      embedding: embedding,
      metadata: tool.metadata || %{}
    }
  end
end
