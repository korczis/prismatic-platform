defmodule Prismatic.Search.Indexes.MCPBlackboard do
  @moduledoc """
  MCP Blackboard vector memory index configuration.

  Indexes agent coordination messages across 6 blackboard frames for semantic search.

  ## Frames
  - `agents` - Agent status and capabilities
  - `tasks` - Task assignments and progress
  - `coordination` - Multi-agent coordination messages
  - `shared_knowledge` - Learnings and insights
  - `artifacts` - Generated code and results
  - `chat` - Agent-to-agent communication

  ## Use Cases
  - "Find agents working on data analysis"
  - "Show high-priority coordination messages from last hour"
  - "What did agent-001 learn about customer segmentation?"
  """

  @index_name "mcp_blackboard"

  @doc """
  Returns the index name.
  """
  def index_name, do: @index_name

  @doc """
  Returns Meilisearch index settings configuration.
  """
  @spec settings() :: term()
  def settings do
    %{
      primaryKey: "id",
      searchableAttributes: [
        # Priority 1: Main searchable text
        "content",
        # Priority 2: Frame type
        "frame",
        # Priority 3: Message type
        "type",
        # Priority 4: Tags
        "tags"
      ],
      filterableAttributes: [
        "frame",
        "priority",
        "created_by",
        "timestamp",
        "expires_at",
        "agent_id",
        "task_id",
        "society_id",
        "org_id"
      ],
      sortableAttributes: [
        "priority",
        "timestamp",
        "expires_at"
      ],
      rankingRules: [
        # Match query words
        "words",
        # Typo tolerance
        "typo",
        # Word proximity
        "proximity",
        # Attribute priority
        "attribute",
        # Custom sorting
        "sort",
        # Exact matches
        "exactness"
      ],
      typoTolerance: %{
        enabled: true,
        minWordSizeForTypos: %{
          oneTypo: 5,
          twoTypos: 9
        }
      },
      faceting: %{
        maxValuesPerFacet: 100
      },
      pagination: %{
        maxTotalHits: 10_000
      },
      displayedAttributes: ["*"],
      distinctAttribute: nil
    }
  end

  @doc """
  Returns RBAC permissions required for this index.
  """
  @spec rbac_permissions() :: term()
  def rbac_permissions do
    %{
      read: "mcp:read",
      write: "mcp:write",
      admin: "mcp:admin"
    }
  end

  @doc """
  Builds RBAC filter for user context.

  Enforces multi-tenant isolation and permission-based access.
  """
  @spec rbac_filter(term()) :: term()
  def rbac_filter(user_context) do
    cond do
      # Super admin and MCP admin see all
      user_context.role in [:super_admin, :mcp_admin] ->
        nil

      # Organization-based filtering
      user_context.org_id ->
        "org_id = '#{user_context.org_id}'"

      # User sees only their own messages
      true ->
        "created_by = '#{user_context.user_id}'"
    end
  end

  @doc """
  Transforms blackboard message to index document format.

  ## Example

      message = %{
        frame: "agents",
        key: "agent-001",
        value: %{status: "executing", task: "data analysis"},
        priority: :high,
        tags: ["execution", "critical"],
        metadata: %{agent_id: "agent-001", task_id: "task-456"}
      }

      doc = MCPBlackboard.to_document(message, embedding)
  """
  @spec to_document(term(), term()) :: term()
  def to_document(message, embedding) do
    %{
      id: generate_id(message),
      frame: message.frame,
      key: message.key,
      type: Map.get(message.value, :type),
      content: extract_content(message),
      priority: Atom.to_string(message.priority),
      tags: message.tags,
      agent_id: get_in(message, [:metadata, :agent_id]),
      task_id: get_in(message, [:metadata, :task_id]),
      society_id: get_in(message, [:metadata, :society_id]),
      org_id: get_in(message, [:metadata, :org_id]),
      created_by: get_in(message, [:metadata, :created_by]),
      timestamp: message.timestamp || DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: message.expires_at,
      embedding: embedding,
      metadata: message.metadata
    }
  end

  # Private Functions

  defp generate_id(message) do
    "#{message.frame}:#{message.key}:#{DateTime.to_unix(message.timestamp || DateTime.utc_now() |> DateTime.truncate(:second))}"
  end

  defp extract_content(message) do
    case message.value do
      %{content: content} when is_binary(content) -> content
      value when is_map(value) -> Jason.encode!(value)
      value -> inspect(value)
    end
  end
end
