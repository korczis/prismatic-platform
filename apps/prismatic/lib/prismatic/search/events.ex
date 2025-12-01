defmodule Prismatic.Search.Events do
  @moduledoc """
  Event definitions and PubSub topics for vector memory integration.

  Defines structured events for MCP, Societies, and LLM operations that trigger
  automatic document indexing into vector memory.

  ## PubSub Topics

  - `search:mcp:blackboard` - MCP Blackboard frame updates
  - `search:mcp:tools` - MCP tool registrations and updates
  - `search:mcp:executions` - MCP tool execution completions
  - `search:societies` - Society workflow completions
  - `search:llm:memory` - LLM conversation turns

  ## Event Structure

  All events follow the same structure:
  ```elixir
  %{
    event_type: :document_created | :document_updated | :document_deleted,
    index: "mcp_blackboard" | "mcp_tools" | ...,
    document_id: "unique-id",
    payload: %{...},  # Domain-specific data
    metadata: %{
      timestamp: DateTime.t(),
      user_id: String.t(),
      org_id: String.t(),
      correlation_id: String.t()
    }
  }
  ```

  ## Usage

      # Publish MCP Blackboard event
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "agent-001",
        value: %{status: "active", task: "data-analysis"},
        priority: :high,
        tags: ["execution", "critical"],
        metadata: %{agent_id: "agent-001", user_id: "user-123"}
      })

      # Publish Society completion
      Events.publish_society_completion(%{
        id: "society-456",
        name: "Legal Compliance Analysis",
        status: "completed",
        artifacts: [...],
        decisions: [...]
      })

      # Publish LLM turn
      Events.publish_llm_turn(%{
        conversation_id: "conv-789",
        role: "assistant",
        content: "Here's my response...",
        model: "gpt-4",
        tokens: 150
      })
  """

  require Logger

  @pubsub Prismatic.PubSub

  # PubSub topics
  @topic_mcp_blackboard "search:mcp:blackboard"
  @topic_mcp_tools "search:mcp:tools"
  @topic_mcp_executions "search:mcp:executions"
  @topic_societies "search:societies"
  @topic_llm_memory "search:llm:memory"

  @type event_type :: :document_created | :document_updated | :document_deleted
  @type index_name :: String.t()

  @type event :: %{
          event_type: event_type(),
          index: index_name(),
          document_id: String.t(),
          payload: map(),
          metadata: map()
        }

  ## MCP Blackboard Events

  @doc """
  Publishes MCP Blackboard frame update for indexing.

  ## Example

      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "agent-001",
        value: %{status: "executing", task: "data analysis"},
        priority: :high,
        tags: ["execution"],
        metadata: %{agent_id: "agent-001"}
      })
  """
  @spec publish_mcp_blackboard_update(map()) :: :ok
  def publish_mcp_blackboard_update(message) do
    event = %{
      event_type: :document_created,
      index: "mcp_blackboard",
      document_id: generate_blackboard_id(message),
      payload: message,
      metadata: build_metadata(message)
    }

    broadcast(@topic_mcp_blackboard, event)
  end

  @doc """
  Publishes MCP Blackboard frame deletion.
  """
  @spec publish_mcp_blackboard_delete(String.t(), String.t()) :: :ok
  def publish_mcp_blackboard_delete(frame, key) do
    event = %{
      event_type: :document_deleted,
      index: "mcp_blackboard",
      document_id: "#{frame}:#{key}",
      payload: %{frame: frame, key: key},
      metadata: %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    broadcast(@topic_mcp_blackboard, event)
  end

  ## MCP Tools Events

  @doc """
  Publishes MCP tool registration or update.

  ## Example

      Events.publish_mcp_tool_update(%{
        name: "database_optimizer",
        description: "Optimizes database queries",
        category: "performance",
        examples: ["Optimize slow query", "Add missing indexes"]
      })
  """
  @spec publish_mcp_tool_update(map()) :: :ok
  def publish_mcp_tool_update(tool) do
    event = %{
      event_type: determine_event_type(tool),
      index: "mcp_tools",
      document_id: "tool:#{tool.name}",
      payload: tool,
      metadata: build_metadata(tool)
    }

    broadcast(@topic_mcp_tools, event)
  end

  @doc """
  Publishes MCP tool deletion.
  """
  @spec publish_mcp_tool_delete(String.t()) :: :ok
  def publish_mcp_tool_delete(tool_name) do
    event = %{
      event_type: :document_deleted,
      index: "mcp_tools",
      document_id: "tool:#{tool_name}",
      payload: %{name: tool_name},
      metadata: %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    broadcast(@topic_mcp_tools, event)
  end

  ## MCP Executions Events

  @doc """
  Publishes MCP tool execution completion for indexing.

  ## Example

      Events.publish_mcp_execution_complete(%{
        id: "exec-123",
        tool_name: "database_optimizer",
        request: %{query: "SELECT ..."},
        response: %{optimized_query: "SELECT ..."},
        status: "success",
        duration_ms: 250,
        user_id: "user-456"
      })
  """
  @spec publish_mcp_execution_complete(map()) :: :ok
  def publish_mcp_execution_complete(execution) do
    event = %{
      event_type: :document_created,
      index: "mcp_executions",
      document_id: "exec:#{execution.id}",
      payload: execution,
      metadata: build_metadata(execution)
    }

    broadcast(@topic_mcp_executions, event)
  end

  ## Societies Events

  @doc """
  Publishes Society workflow completion for indexing.

  ## Example

      Events.publish_society_completion(%{
        id: "society-789",
        name: "Legal Compliance Review",
        description: "Multi-agent legal compliance analysis",
        status: "completed",
        tasks: [...],
        artifacts: [...],
        decisions: [...],
        created_by: "user-123",
        org_id: "org-456"
      })
  """
  @spec publish_society_completion(map()) :: :ok
  def publish_society_completion(society) do
    event = %{
      event_type: determine_event_type(society),
      index: "societies",
      document_id: "society:#{society.id}",
      payload: society,
      metadata: build_metadata(society)
    }

    broadcast(@topic_societies, event)
  end

  @doc """
  Publishes Society update (status change, task completion, etc.).
  """
  @spec publish_society_update(map()) :: :ok
  def publish_society_update(society) do
    event = %{
      event_type: :document_updated,
      index: "societies",
      document_id: "society:#{society.id}",
      payload: society,
      metadata: build_metadata(society)
    }

    broadcast(@topic_societies, event)
  end

  @doc """
  Publishes Society deletion.
  """
  @spec publish_society_delete(String.t()) :: :ok
  def publish_society_delete(society_id) do
    event = %{
      event_type: :document_deleted,
      index: "societies",
      document_id: "society:#{society_id}",
      payload: %{id: society_id},
      metadata: %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    broadcast(@topic_societies, event)
  end

  ## LLM Memory Events

  @doc """
  Publishes LLM conversation turn for memory indexing.

  ## Example

      Events.publish_llm_turn(%{
        id: "turn-001",
        conversation_id: "conv-456",
        user_id: "user-789",
        role: "assistant",
        content: "Here's my analysis of your data...",
        provider: "openai",
        model: "gpt-4",
        temperature: 0.7,
        tokens: 250,
        metadata: %{...}
      })
  """
  @spec publish_llm_turn(map()) :: :ok
  def publish_llm_turn(turn) do
    event = %{
      event_type: :document_created,
      index: "llm_memory",
      document_id: "llm_memory:#{turn.id}",
      payload: turn,
      metadata: build_metadata(turn)
    }

    broadcast(@topic_llm_memory, event)
  end

  @doc """
  Publishes LLM memory tier promotion (short-term -> long-term).
  """
  @spec publish_llm_memory_promotion(map()) :: :ok
  def publish_llm_memory_promotion(memory) do
    event = %{
      event_type: :document_updated,
      index: "llm_memory",
      document_id: "llm_memory:#{memory.id}",
      payload: memory,
      metadata: Map.put(build_metadata(memory), :promotion, true)
    }

    broadcast(@topic_llm_memory, event)
  end

  @doc """
  Publishes LLM memory deletion (e.g., privacy request).
  """
  @spec publish_llm_memory_delete(String.t()) :: :ok
  def publish_llm_memory_delete(memory_id) do
    event = %{
      event_type: :document_deleted,
      index: "llm_memory",
      document_id: "llm_memory:#{memory_id}",
      payload: %{id: memory_id},
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        reason: "user_request"
      }
    }

    broadcast(@topic_llm_memory, event)
  end

  ## Bulk Operations

  @doc """
  Publishes batch indexing event for multiple documents.

  Useful for backfill operations or bulk updates.

  ## Example

      Events.publish_batch_index("societies", [
        %{id: "society-1", ...},
        %{id: "society-2", ...}
      ])
  """
  @spec publish_batch_index(String.t(), [map()]) :: :ok
  def publish_batch_index(index_name, documents) do
    event = %{
      event_type: :batch_index,
      index: index_name,
      document_count: length(documents),
      payload: documents,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        batch_size: length(documents)
      }
    }

    topic = get_topic_for_index(index_name)
    broadcast(topic, event)
  end

  ## Utility Functions

  @doc """
  Returns the PubSub topic for a given index.
  """
  @spec get_topic_for_index(String.t()) :: String.t()
  def get_topic_for_index("mcp_blackboard"), do: @topic_mcp_blackboard
  def get_topic_for_index("mcp_tools"), do: @topic_mcp_tools
  def get_topic_for_index("mcp_executions"), do: @topic_mcp_executions
  def get_topic_for_index("societies"), do: @topic_societies
  def get_topic_for_index("llm_memory"), do: @topic_llm_memory

  @doc """
  Subscribes to all search indexing events.
  """
  @spec subscribe_all() :: :ok
  def subscribe_all do
    Phoenix.PubSub.subscribe(@pubsub, @topic_mcp_blackboard)
    Phoenix.PubSub.subscribe(@pubsub, @topic_mcp_tools)
    Phoenix.PubSub.subscribe(@pubsub, @topic_mcp_executions)
    Phoenix.PubSub.subscribe(@pubsub, @topic_societies)
    Phoenix.PubSub.subscribe(@pubsub, @topic_llm_memory)
    :ok
  end

  @doc """
  Subscribes to specific index events.
  """
  @spec subscribe(String.t()) :: :ok
  def subscribe(index_name) do
    topic = get_topic_for_index(index_name)
    Phoenix.PubSub.subscribe(@pubsub, topic)
  end

  @doc """
  Unsubscribes from all search indexing events.
  """
  @spec unsubscribe_all() :: :ok
  def unsubscribe_all do
    Phoenix.PubSub.unsubscribe(@pubsub, @topic_mcp_blackboard)
    Phoenix.PubSub.unsubscribe(@pubsub, @topic_mcp_tools)
    Phoenix.PubSub.unsubscribe(@pubsub, @topic_mcp_executions)
    Phoenix.PubSub.unsubscribe(@pubsub, @topic_societies)
    Phoenix.PubSub.unsubscribe(@pubsub, @topic_llm_memory)
    :ok
  end

  # Private Functions

  defp broadcast(topic, event) do
    Phoenix.PubSub.broadcast(@pubsub, topic, {:search_event, event})

    Logger.debug("[Search.Events] Published event",
      topic: topic,
      event_type: event.event_type,
      index: event.index,
      document_id: event.document_id
    )

    :ok
  end

  defp generate_blackboard_id(message) do
    timestamp =
      DateTime.to_unix(message.timestamp || DateTime.utc_now() |> DateTime.truncate(:second))

    "#{message.frame}:#{message.key}:#{timestamp}"
  end

  defp determine_event_type(%{id: id}) when not is_nil(id), do: :document_updated
  defp determine_event_type(_), do: :document_created

  defp build_metadata(payload) do
    metadata = Map.get(payload, :metadata, %{})

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      user_id: Map.get(payload, :user_id) || Map.get(metadata, :user_id),
      org_id: Map.get(payload, :org_id) || Map.get(metadata, :org_id),
      correlation_id: Map.get(metadata, :correlation_id) || generate_correlation_id()
    }
  end

  defp generate_correlation_id do
    "corr-#{:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)}"
  end
end
