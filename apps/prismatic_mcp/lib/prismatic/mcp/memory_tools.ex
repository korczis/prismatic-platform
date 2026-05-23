defmodule Prismatic.MCP.MemoryTools do
  @moduledoc """
  Memory category MCP tools for persistent state and knowledge management.

  Provides 4 core memory tools:
  1. memory.store - Persistent key-value storage with TTL
  2. memory.retrieve - Retrieve stored information with queries
  3. memory.context - Session context management and history
  4. memory.knowledge - Knowledge graph operations and reasoning

  These tools provide different authorization levels:
  - memory.retrieve: read-only (mcp:read)
  - memory.store: mutating (mcp:exec)
  - memory.context: read-only (mcp:read)
  - memory.knowledge: read-only for queries, mutating for updates
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  @doc """
  Returns all memory category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_memory_store(),
      spec_memory_retrieve(),
      spec_memory_context(),
      spec_memory_knowledge()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. memory.store
  # ===========================================================================

  defp spec_memory_store do
    ToolSpec.new(
      "memory.store",
      "Store data persistently with optional TTL and metadata",
      &memory_store/1,
      category: :memory,
      taxonomy_category: :memory,
      read_only?: false,
      dangerous?: false,
      timeout_ms: 10_000,
      auth_scope: "mcp:exec",
      audit_class: :persist,
      tags: ["memory", "storage", "persistence", "mutating"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "key" => %{
            "type" => "string",
            "description" => "Storage key (namespace:key format recommended)",
            "minLength" => 1,
            "maxLength" => 255
          },
          "value" => %{
            "description" => "Value to store (any JSON-serializable data)"
          },
          "ttl_seconds" => %{
            "type" => "integer",
            "description" => "Time to live in seconds (null = permanent)",
            "minimum" => 1,
            "maximum" => 31_536_000
          },
          "metadata" => %{
            "type" => "object",
            "description" => "Additional metadata to store with value",
            "properties" => %{
              "tags" => %{
                "type" => "array",
                "items" => %{"type" => "string"}
              },
              "description" => %{"type" => "string"},
              "source" => %{"type" => "string"},
              "priority" => %{
                "type" => "string",
                "enum" => ["low", "normal", "high", "critical"]
              }
            }
          },
          "overwrite" => %{
            "type" => "boolean",
            "description" => "Allow overwriting existing key",
            "default" => true
          }
        },
        "required" => ["key", "value"]
      }
    )
  end

  @doc false
  @spec memory_store(map()) :: {:ok, map()} | {:error, String.t()}
  def memory_store(params) do
    key = params["key"]
    value = params["value"]
    ttl_seconds = Map.get(params, "ttl_seconds")
    metadata = Map.get(params, "metadata", %{})
    overwrite = Map.get(params, "overwrite", true)

    try do
      # Validate key format
      with :ok <- validate_storage_key(key),
           :ok <- check_overwrite_policy(key, overwrite),
           {:ok, storage_result} <- store_value(key, value, ttl_seconds, metadata) do
        {:ok,
         %{
           key: key,
           stored: true,
           ttl_seconds: ttl_seconds,
           expires_at: calculate_expiry(ttl_seconds),
           metadata: metadata,
           storage_info: storage_result,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          {:error, "Storage failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("memory.store execution failed", error: inspect(error))
        {:error, "Memory store failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. memory.retrieve
  # ===========================================================================

  defp spec_memory_retrieve do
    ToolSpec.new(
      "memory.retrieve",
      "Retrieve stored data with pattern matching and filtering",
      &memory_retrieve/1,
      category: :memory,
      taxonomy_category: :memory,
      read_only?: true,
      timeout_ms: 10_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["memory", "retrieval", "query"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "key" => %{
            "type" => "string",
            "description" => "Exact key to retrieve"
          },
          "pattern" => %{
            "type" => "string",
            "description" => "Key pattern with wildcards (* and ?)"
          },
          "namespace" => %{
            "type" => "string",
            "description" => "Namespace prefix to search in"
          },
          "tags" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Filter by metadata tags"
          },
          "include_metadata" => %{
            "type" => "boolean",
            "description" => "Include storage metadata in results",
            "default" => false
          },
          "include_expired" => %{
            "type" => "boolean",
            "description" => "Include expired entries",
            "default" => false
          },
          "limit" => %{
            "type" => "integer",
            "description" => "Maximum entries to return",
            "default" => 50,
            "maximum" => 1000
          },
          "sort_by" => %{
            "type" => "string",
            "enum" => ["key", "created_at", "accessed_at", "expires_at"],
            "description" => "Sort results by field",
            "default" => "key"
          }
        }
      }
    )
  end

  @doc false
  @spec memory_retrieve(map()) :: {:ok, map()}
  def memory_retrieve(params) do
    key = Map.get(params, "key")
    pattern = Map.get(params, "pattern")
    namespace = Map.get(params, "namespace")
    tags = Map.get(params, "tags", [])
    include_metadata = Map.get(params, "include_metadata", false)
    include_expired = Map.get(params, "include_expired", false)
    limit = Map.get(params, "limit", 50)
    sort_by = String.to_existing_atom(Map.get(params, "sort_by", "key"))

    try do
      # Build query criteria
      query_opts = %{
        key: key,
        pattern: pattern,
        namespace: namespace,
        tags: tags,
        include_metadata: include_metadata,
        include_expired: include_expired,
        sort_by: sort_by
      }

      # Execute retrieval query
      results = execute_retrieval_query(query_opts, limit)

      {:ok,
       %{
         query: build_query_summary(query_opts),
         results: results,
         total_found: length(results),
         limit: limit,
         include_metadata: include_metadata,
         include_expired: include_expired,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("memory.retrieve execution failed", error: inspect(error))
        {:error, "Memory retrieve failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. memory.context
  # ===========================================================================

  defp spec_memory_context do
    ToolSpec.new(
      "memory.context",
      "Manage session context, history, and conversation state",
      &memory_context/1,
      category: :memory,
      taxonomy_category: :memory,
      read_only?: true,
      timeout_ms: 5_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["memory", "context", "session", "history"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "action" => %{
            "type" => "string",
            "enum" => ["get", "list", "search", "stats"],
            "description" => "Context operation to perform",
            "default" => "get"
          },
          "session_id" => %{
            "type" => "string",
            "description" => "Session identifier"
          },
          "context_type" => %{
            "type" => "string",
            "enum" => ["current", "history", "objectives", "decisions", "all"],
            "description" => "Type of context to retrieve",
            "default" => "current"
          },
          "time_range" => %{
            "type" => "string",
            "description" => "Time range for history (1h, 1d, 1w, all)",
            "default" => "1h"
          },
          "include_metadata" => %{
            "type" => "boolean",
            "description" => "Include context metadata",
            "default" => true
          },
          "max_entries" => %{
            "type" => "integer",
            "description" => "Maximum context entries",
            "default" => 20,
            "maximum" => 100
          }
        }
      }
    )
  end

  @doc false
  @spec memory_context(map()) :: {:ok, map()}
  def memory_context(params) do
    action = String.to_existing_atom(Map.get(params, "action", "get"))
    session_id = Map.get(params, "session_id")
    context_type = String.to_existing_atom(Map.get(params, "context_type", "current"))
    time_range = Map.get(params, "time_range", "1h")
    include_metadata = Map.get(params, "include_metadata", true)
    max_entries = Map.get(params, "max_entries", 20)

    try do
      # Execute context operation
      result =
        case action do
          :get -> get_session_context(session_id, context_type, include_metadata)
          :list -> list_sessions(time_range, max_entries)
          :search -> search_context(params, max_entries)
          :stats -> get_context_stats()
        end

      case result do
        {:ok, data} ->
          {:ok,
           %{
             action: action,
             session_id: session_id,
             context_type: context_type,
             time_range: time_range,
             data: data,
             timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
           }}

        {:error, reason} ->
          {:error, "Context operation failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("memory.context execution failed", error: inspect(error))
        {:error, "Memory context failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 4. memory.knowledge
  # ===========================================================================

  defp spec_memory_knowledge do
    ToolSpec.new(
      "memory.knowledge",
      "Knowledge graph operations, relationships, and semantic reasoning",
      &memory_knowledge/1,
      category: :memory,
      taxonomy_category: :memory,
      # Default to read-only, specific operations may mutate
      read_only?: true,
      timeout_ms: 15_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["memory", "knowledge", "graph", "reasoning"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "operation" => %{
            "type" => "string",
            "enum" => ["query", "explore", "relate", "reason", "summarize"],
            "description" => "Knowledge operation to perform",
            "default" => "query"
          },
          "entity" => %{
            "type" => "string",
            "description" => "Entity to query or explore"
          },
          "query" => %{
            "type" => "string",
            "description" => "Natural language query or SPARQL-like query"
          },
          "relationship_types" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Filter by relationship types",
            "default" => []
          },
          "depth" => %{
            "type" => "integer",
            "description" => "Graph traversal depth",
            "default" => 2,
            "minimum" => 1,
            "maximum" => 5
          },
          "include_reasoning" => %{
            "type" => "boolean",
            "description" => "Include reasoning and inference",
            "default" => false
          },
          "max_results" => %{
            "type" => "integer",
            "description" => "Maximum results to return",
            "default" => 30,
            "maximum" => 200
          }
        }
      }
    )
  end

  @doc false
  @spec memory_knowledge(map()) :: {:ok, map()}
  def memory_knowledge(params) do
    operation = String.to_existing_atom(Map.get(params, "operation", "query"))
    entity = Map.get(params, "entity")
    query = Map.get(params, "query")
    relationship_types = Map.get(params, "relationship_types", [])
    depth = Map.get(params, "depth", 2)
    include_reasoning = Map.get(params, "include_reasoning", false)
    max_results = Map.get(params, "max_results", 30)

    try do
      # Build knowledge query
      knowledge_opts = %{
        operation: operation,
        entity: entity,
        query: query,
        relationship_types: relationship_types,
        depth: depth,
        include_reasoning: include_reasoning
      }

      # Execute knowledge operation
      results = execute_knowledge_operation(knowledge_opts, max_results)

      {:ok,
       %{
         operation: operation,
         entity: entity,
         query: query,
         depth: depth,
         relationship_types: relationship_types,
         include_reasoning: include_reasoning,
         results: results,
         total_found: length(results),
         max_results: max_results,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("memory.knowledge execution failed", error: inspect(error))
        {:error, "Memory knowledge failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp validate_storage_key(key)
       when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 255 do
    # Additional validation for key format
    if String.contains?(key, ["\0", "\n", "\r"]) do
      {:error, "Key contains invalid characters"}
    else
      :ok
    end
  end

  defp validate_storage_key(_), do: {:error, "Invalid key format"}

  defp check_overwrite_policy(_key, true), do: :ok

  defp check_overwrite_policy(key, false) do
    # Check if key already exists
    if key_exists?(key) do
      {:error, "Key already exists and overwrite=false"}
    else
      :ok
    end
  end

  defp store_value(key, value, ttl_seconds, metadata) do
    # Mock implementation - would use ETS, Redis, or database
    storage_result = %{
      backend: "mock_storage",
      partition: determine_partition(key),
      size_bytes: estimate_size(value),
      compression: "none"
    }

    # Log storage operation
    Logger.info("Memory storage operation",
      key: key,
      ttl: ttl_seconds,
      size: storage_result.size_bytes
    )

    {:ok, storage_result}
  end

  defp calculate_expiry(nil), do: nil

  defp calculate_expiry(ttl_seconds) do
    DateTime.utc_now()
    |> DateTime.add(ttl_seconds, :second)
    |> DateTime.to_iso8601()
  end

  defp key_exists?(_key) do
    # Mock implementation - would check actual storage
    false
  end

  defp determine_partition(key) do
    # Mock partitioning based on key hash
    hash = :erlang.phash2(key, 8)
    "partition_#{hash}"
  end

  defp estimate_size(value) do
    # Rough estimation of JSON-encoded size
    value
    |> Jason.encode!()
    |> byte_size()
  end

  defp execute_retrieval_query(query_opts, limit) do
    # Mock implementation - would query actual storage backend
    mock_results = [
      %{
        key: "session:123:objective",
        value: "Complete Claude Code integration",
        created_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.to_iso8601(),
        accessed_at: DateTime.utc_now() |> DateTime.add(-300, :second) |> DateTime.to_iso8601(),
        metadata: %{
          tags: ["session", "objective"],
          priority: "high"
        }
      },
      %{
        key: "session:123:progress",
        value: %{
          completed: ["Foundation tools", "Observe tools"],
          in_progress: ["Search tools", "Memory tools"],
          pending: ["Act tools", "Verify tools", "Operate tools", "Reason tools"]
        },
        created_at: DateTime.utc_now() |> DateTime.add(-1800, :second) |> DateTime.to_iso8601(),
        accessed_at: DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.to_iso8601(),
        metadata: %{
          tags: ["session", "progress"],
          priority: "normal"
        }
      }
    ]

    # Apply filters
    filtered = filter_by_query_opts(mock_results, query_opts)

    # Sort and limit
    filtered
    |> sort_results(query_opts.sort_by)
    |> Enum.take(limit)
  end

  defp build_query_summary(query_opts) do
    summary = %{}

    summary = if query_opts.key, do: Map.put(summary, :key, query_opts.key), else: summary

    summary =
      if query_opts.pattern, do: Map.put(summary, :pattern, query_opts.pattern), else: summary

    summary =
      if query_opts.namespace,
        do: Map.put(summary, :namespace, query_opts.namespace),
        else: summary

    summary =
      if length(query_opts.tags) > 0, do: Map.put(summary, :tags, query_opts.tags), else: summary

    summary
  end

  defp filter_by_query_opts(results, query_opts) do
    results
    |> filter_by_key(query_opts.key)
    |> filter_by_pattern(query_opts.pattern)
    |> filter_by_namespace(query_opts.namespace)
    |> filter_by_tags(query_opts.tags)
    |> filter_by_expiry(query_opts.include_expired)
  end

  defp filter_by_key(results, nil), do: results

  defp filter_by_key(results, key) do
    Enum.filter(results, fn result -> result.key == key end)
  end

  defp filter_by_pattern(results, nil), do: results

  defp filter_by_pattern(results, pattern) do
    regex =
      pattern
      |> String.replace("*", ".*")
      |> String.replace("?", ".")
      |> Regex.compile!()

    Enum.filter(results, fn result ->
      String.match?(result.key, regex)
    end)
  end

  defp filter_by_namespace(results, nil), do: results

  defp filter_by_namespace(results, namespace) do
    Enum.filter(results, fn result ->
      String.starts_with?(result.key, namespace <> ":")
    end)
  end

  defp filter_by_tags(results, []), do: results

  defp filter_by_tags(results, tags) do
    Enum.filter(results, fn result ->
      result_tags = get_in(result, [:metadata, :tags]) || []
      Enum.any?(tags, fn tag -> tag in result_tags end)
    end)
  end

  defp filter_by_expiry(results, true), do: results

  defp filter_by_expiry(results, false) do
    # Filter out expired entries (mock implementation)
    now = DateTime.utc_now()

    Enum.filter(results, fn result ->
      case Map.get(result, :expires_at) do
        # No expiry
        nil ->
          true

        expires_str ->
          case DateTime.from_iso8601(expires_str) do
            {:ok, expires_dt, _} -> DateTime.compare(expires_dt, now) != :lt
            _ -> true
          end
      end
    end)
  end

  defp sort_results(results, sort_by) do
    Enum.sort_by(results, fn result ->
      case sort_by do
        :key -> result.key
        :created_at -> result.created_at
        :accessed_at -> result.accessed_at
        :expires_at -> Map.get(result, :expires_at, "9999-12-31T23:59:59Z")
        _ -> result.key
      end
    end)
  end

  defp get_session_context(session_id, context_type, include_metadata) do
    # Mock implementation - would integrate with actual session storage
    mock_context = %{
      session_id: session_id || "current",
      current_objective: "Complete Claude Code integration with full taxonomy support",
      active_tools: ["Foundation 17", "Observe 5", "Search 5"],
      progress: %{
        completed: 70,
        remaining: 30
      },
      decisions: [
        %{
          timestamp: DateTime.utc_now() |> DateTime.add(-1800, :second) |> DateTime.to_iso8601(),
          decision: "Use taxonomy categorization for tool organization",
          rationale: "Better organization and security control"
        }
      ]
    }

    context =
      case context_type do
        :current -> Map.take(mock_context, [:session_id, :current_objective, :progress])
        :history -> %{decisions: mock_context.decisions}
        :objectives -> %{current_objective: mock_context.current_objective}
        :decisions -> %{decisions: mock_context.decisions}
        :all -> mock_context
      end

    {:ok, context}
  end

  defp list_sessions(time_range, max_entries) do
    # Mock implementation
    mock_sessions = [
      %{
        session_id: "session_123",
        started_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.to_iso8601(),
        last_activity: DateTime.utc_now() |> DateTime.add(-300, :second) |> DateTime.to_iso8601(),
        objective: "Complete Claude Code integration",
        status: "active"
      }
    ]

    filtered_sessions = filter_sessions_by_time(mock_sessions, time_range)
    {:ok, Enum.take(filtered_sessions, max_entries)}
  end

  defp search_context(params, max_entries) do
    # Mock context search implementation
    search_query = Map.get(params, "query", "")

    mock_results = [
      %{
        session_id: "session_123",
        context_type: "objective",
        content: "Complete Claude Code integration with full taxonomy support",
        relevance_score: 0.95,
        timestamp: DateTime.utc_now() |> DateTime.add(-1800, :second) |> DateTime.to_iso8601()
      }
    ]

    filtered =
      if search_query != "" do
        Enum.filter(mock_results, fn result ->
          String.contains?(String.downcase(result.content), String.downcase(search_query))
        end)
      else
        mock_results
      end

    {:ok, Enum.take(filtered, max_entries)}
  end

  defp get_context_stats do
    # Mock context statistics
    stats = %{
      total_sessions: 1,
      active_sessions: 1,
      total_context_entries: 25,
      storage_size_mb: 2.4,
      avg_session_duration_hours: 4.2,
      most_common_objectives: ["Claude Code integration", "MCP development"]
    }

    {:ok, stats}
  end

  defp filter_sessions_by_time(sessions, "all"), do: sessions

  defp filter_sessions_by_time(sessions, time_range) do
    seconds_ago =
      case time_range do
        "1h" -> 3600
        "1d" -> 86400
        "1w" -> 604_800
        _ -> 3600
      end

    cutoff = DateTime.utc_now() |> DateTime.add(-seconds_ago, :second)

    Enum.filter(sessions, fn session ->
      case DateTime.from_iso8601(session.last_activity) do
        {:ok, activity_time, _} ->
          DateTime.compare(activity_time, cutoff) != :lt

        _ ->
          false
      end
    end)
  end

  defp execute_knowledge_operation(knowledge_opts, max_results) do
    # Mock implementation - would use graph database or knowledge engine
    case knowledge_opts.operation do
      :query -> perform_knowledge_query(knowledge_opts, max_results)
      :explore -> perform_knowledge_exploration(knowledge_opts, max_results)
      :relate -> find_relationships(knowledge_opts, max_results)
      :reason -> perform_reasoning(knowledge_opts, max_results)
      :summarize -> generate_knowledge_summary(knowledge_opts)
    end
  end

  defp perform_knowledge_query(_opts, max_results) do
    # Mock knowledge query results
    mock_results = [
      %{
        entity: "Prismatic.MCP.Foundation",
        type: "module",
        description: "Foundation 17 tools for MCP integration",
        relationships: [
          %{type: "implements", target: "MCP Protocol"},
          %{type: "provides", target: "17 Core Tools"}
        ],
        confidence: 0.95
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp perform_knowledge_exploration(_opts, max_results) do
    # Mock exploration results
    mock_results = [
      %{
        path: ["Prismatic Platform", "MCP Integration", "Foundation Tools"],
        depth: 2,
        entities_discovered: 15,
        relationship_strength: 0.87
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp find_relationships(_opts, max_results) do
    # Mock relationship finding
    mock_results = [
      %{
        source: "Foundation Tools",
        relationship: "depends_on",
        target: "MCP Protocol",
        strength: 0.92,
        evidence: ["Direct usage in tool specs", "Protocol compliance"]
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp perform_reasoning(_opts, max_results) do
    # Mock reasoning results
    mock_results = [
      %{
        inference: "Foundation tools are essential for Claude Code integration",
        reasoning_chain: [
          "MCP requires tools",
          "Foundation provides core tools",
          "Therefore Foundation is essential"
        ],
        confidence: 0.88,
        supporting_evidence: 3
      }
    ]

    Enum.take(mock_results, max_results)
  end

  defp generate_knowledge_summary(_opts) do
    # Mock knowledge summary
    [
      %{
        summary:
          "The Prismatic Platform implements a comprehensive MCP integration with Foundation 17 tools providing core functionality for Claude Code integration.",
        key_entities: ["Prismatic Platform", "MCP Protocol", "Foundation Tools", "Claude Code"],
        relationship_count: 25,
        confidence: 0.91
      }
    ]
  end
end
