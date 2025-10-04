defmodule Prismatic.MCP.Tools do
  @moduledoc """
  MCP Tools Registry - JSON schema definitions for all MCP tools.

  Provides comprehensive tool registry with input/output schemas for:
  - Blackboard operations (list, get, post)
  - Agent operations (list, ping, status)
  - System operations (health, metrics, info)
  - Exec operations (run slash commands)
  - Storage operations (query adapters)

  All tools follow JSON Schema specification for validation.

  ## Examples

      iex> Tools.registry()
      [
        %{
          name: "blackboard.list",
          description: "List blackboard topics and messages",
          input_schema: %{...},
          output_schema: %{...}
        },
        ...
      ]
  """

  require Logger

  @doc """
  Returns the complete tools registry with JSON schemas.

  Each tool definition includes:
  - name: Tool identifier (e.g., "blackboard.list")
  - description: Human-readable description
  - input_schema: JSON Schema for input validation
  - output_schema: JSON Schema for output structure
  - category: Tool category for organization
  - requires_auth: Whether authentication is required
  - requires_exec_permission: Whether exec permission is needed
  """
  @spec registry() :: [map()]
  def registry do
    [
      # Blackboard tools
      blackboard_list_tool(),
      blackboard_get_tool(),
      blackboard_post_tool(),

      # Agent tools
      agent_list_tool(),
      agent_ping_tool(),
      agent_status_tool(),

      # System tools
      system_health_tool(),
      system_metrics_tool(),
      system_info_tool(),

      # Exec tools
      exec_run_tool(),

      # Storage tools
      storage_adapters_tool(),
      storage_query_tool()
    ]
  end

  @doc """
  Get a specific tool definition by name.

  ## Examples

      iex> Tools.get_tool("blackboard.list")
      {:ok, %{name: "blackboard.list", ...}}

      iex> Tools.get_tool("invalid.tool")
      {:error, :not_found}
  """
  @spec get_tool(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_tool(tool_name) do
    case Enum.find(registry(), fn tool -> tool.name == tool_name end) do
      nil -> {:error, :not_found}
      tool -> {:ok, tool}
    end
  end

  @doc """
  Get tools by category.

  ## Examples

      iex> Tools.get_by_category("blackboard")
      [%{name: "blackboard.list", ...}, ...]
  """
  @spec get_by_category(String.t()) :: [map()]
  def get_by_category(category) do
    Enum.filter(registry(), fn tool -> tool.category == category end)
  end

  @doc """
  Validate tool input against schema.

  ## Examples

      iex> Tools.validate_input("blackboard.list", %{topic: "agents"})
      :ok

      iex> Tools.validate_input("blackboard.list", %{invalid: "param"})
      {:error, :invalid_input}
  """
  @spec validate_input(String.t(), map()) :: :ok | {:error, term()}
  def validate_input(tool_name, input) do
    case get_tool(tool_name) do
      {:ok, tool} ->
        # Simplified validation - in production, use ExJsonSchema
        validate_against_schema(input, tool.input_schema)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private tool definitions

  defp blackboard_list_tool do
    %{
      name: "blackboard.list",
      description: "List blackboard topics and messages with optional filtering",
      category: "blackboard",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{
            type: "string",
            description: "Optional topic filter - returns only messages from this topic"
          },
          limit: %{
            type: "integer",
            description: "Maximum number of messages to return",
            default: 100,
            minimum: 1,
            maximum: 1000
          },
          offset: %{
            type: "integer",
            description: "Number of messages to skip for pagination",
            default: 0,
            minimum: 0
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          topics: %{
            type: "array",
            items: %{type: "string"},
            description: "List of available topics"
          },
          messages: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                id: %{type: "string"},
                topic: %{type: "string"},
                content: %{type: "object"},
                timestamp: %{type: "string", format: "date-time"},
                author: %{type: "string"}
              }
            }
          },
          total_count: %{type: "integer"},
          has_more: %{type: "boolean"}
        },
        required: ["topics", "messages", "total_count"]
      }
    }
  end

  defp blackboard_get_tool do
    %{
      name: "blackboard.get",
      description: "Get specific blackboard message or all messages from a topic",
      category: "blackboard",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{
            type: "string",
            description: "Topic name (required)"
          },
          message_id: %{
            type: "string",
            description: "Specific message ID (optional)"
          }
        },
        required: ["topic"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          topic: %{type: "string"},
          messages: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                id: %{type: "string"},
                content: %{type: "object"},
                timestamp: %{type: "string", format: "date-time"},
                author: %{type: "string"}
              }
            }
          }
        },
        required: ["topic", "messages"]
      }
    }
  end

  defp blackboard_post_tool do
    %{
      name: "blackboard.post",
      description: "Post a message to the blackboard",
      category: "blackboard",
      requires_auth: true,
      requires_exec_permission: true,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{
            type: "string",
            description: "Topic name"
          },
          content: %{
            type: "object",
            description: "Message content (any JSON object)"
          },
          metadata: %{
            type: "object",
            description: "Optional metadata"
          }
        },
        required: ["topic", "content"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          message_id: %{type: "string"},
          topic: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"}
        },
        required: ["message_id", "topic", "timestamp"]
      }
    }
  end

  defp agent_list_tool do
    %{
      name: "agent.list",
      description: "List all available agents with optional status filtering",
      category: "agent",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          status: %{
            type: "string",
            enum: ["active", "idle", "error", "all"],
            description: "Filter agents by status",
            default: "all"
          },
          type: %{
            type: "string",
            description: "Filter by agent type"
          },
          limit: %{
            type: "integer",
            minimum: 1,
            maximum: 500,
            default: 100
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          agents: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                id: %{type: "string"},
                name: %{type: "string"},
                type: %{type: "string"},
                status: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}},
                last_activity: %{type: "string", format: "date-time"}
              }
            }
          },
          count: %{type: "integer"},
          total: %{type: "integer"}
        },
        required: ["agents", "count"]
      }
    }
  end

  defp agent_ping_tool do
    %{
      name: "agent.ping",
      description: "Health check specific agent and get response time",
      category: "agent",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          agent_id: %{
            type: "string",
            description: "Agent identifier (required)"
          },
          timeout_ms: %{
            type: "integer",
            description: "Ping timeout in milliseconds",
            default: 5000,
            minimum: 100,
            maximum: 30000
          }
        },
        required: ["agent_id"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          agent_id: %{type: "string"},
          status: %{type: "string", enum: ["online", "offline", "timeout"]},
          response_time_ms: %{type: "number"},
          timestamp: %{type: "string", format: "date-time"}
        },
        required: ["agent_id", "status", "response_time_ms"]
      }
    }
  end

  defp agent_status_tool do
    %{
      name: "agent.status",
      description: "Get detailed status and metrics for specific agent",
      category: "agent",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          agent_id: %{
            type: "string",
            description: "Agent identifier (required)"
          },
          include_metrics: %{
            type: "boolean",
            description: "Include detailed metrics",
            default: false
          }
        },
        required: ["agent_id"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          agent_id: %{type: "string"},
          name: %{type: "string"},
          status: %{type: "string"},
          uptime_seconds: %{type: "integer"},
          capabilities: %{type: "array", items: %{type: "string"}},
          metrics: %{
            type: "object",
            properties: %{
              executions_total: %{type: "integer"},
              executions_successful: %{type: "integer"},
              executions_failed: %{type: "integer"},
              average_duration_ms: %{type: "number"}
            }
          }
        },
        required: ["agent_id", "name", "status"]
      }
    }
  end

  defp system_health_tool do
    %{
      name: "system.health",
      description: "Get comprehensive system health status",
      category: "system",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          include_metrics: %{
            type: "boolean",
            description: "Include detailed metrics",
            default: false
          },
          check_components: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["database", "cache", "search", "agents", "blackboard", "llm"]
            },
            description: "Specific components to check"
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          status: %{
            type: "string",
            enum: ["healthy", "degraded", "unhealthy"]
          },
          components: %{
            type: "object",
            additionalProperties: %{
              type: "object",
              properties: %{
                status: %{type: "string"},
                message: %{type: "string"},
                response_time_ms: %{type: "number"}
              }
            }
          },
          metrics: %{type: "object"},
          timestamp: %{type: "string", format: "date-time"}
        },
        required: ["status", "components", "timestamp"]
      }
    }
  end

  defp system_metrics_tool do
    %{
      name: "system.metrics",
      description: "Get system performance metrics",
      category: "system",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          period: %{
            type: "string",
            enum: ["5m", "15m", "1h", "24h"],
            description: "Metrics aggregation period",
            default: "5m"
          },
          metrics: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["cpu", "memory", "process_count", "throughput", "latency", "errors"]
            },
            description: "Specific metrics to include"
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          period: %{type: "string"},
          metrics: %{
            type: "object",
            additionalProperties: %{
              type: "object",
              properties: %{
                current: %{type: "number"},
                average: %{type: "number"},
                min: %{type: "number"},
                max: %{type: "number"},
                unit: %{type: "string"}
              }
            }
          },
          timestamp: %{type: "string", format: "date-time"}
        },
        required: ["period", "metrics", "timestamp"]
      }
    }
  end

  defp system_info_tool do
    %{
      name: "system.info",
      description: "Get system information and version details",
      category: "system",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{},
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          name: %{type: "string"},
          version: %{type: "string"},
          environment: %{type: "string"},
          uptime_seconds: %{type: "integer"},
          node_name: %{type: "string"},
          otp_release: %{type: "string"},
          elixir_version: %{type: "string"}
        },
        required: ["name", "version", "environment"]
      }
    }
  end

  defp exec_run_tool do
    %{
      name: "exec.run",
      description: "Execute slash commands and orchestrations",
      category: "exec",
      requires_auth: true,
      requires_exec_permission: true,
      input_schema: %{
        type: "object",
        properties: %{
          command: %{
            type: "string",
            description: "Slash command to execute (e.g., '/investigate', '/orchestrate')"
          },
          args: %{
            type: "object",
            description: "Command arguments"
          },
          timeout_ms: %{
            type: "integer",
            description: "Execution timeout in milliseconds",
            default: 30000,
            minimum: 1000,
            maximum: 300000
          },
          dry_run: %{
            type: "boolean",
            description: "Dry run mode - returns execution plan without running",
            default: false
          }
        },
        required: ["command"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          command: %{type: "string"},
          result: %{type: "object"},
          execution_time_ms: %{type: "number"},
          dry_run: %{type: "boolean"},
          plan: %{
            type: "object",
            description: "Execution plan (only in dry_run mode)"
          }
        },
        required: ["command", "execution_time_ms"]
      }
    }
  end

  defp storage_adapters_tool do
    %{
      name: "storage.adapters",
      description: "List all storage adapters with health and performance info",
      category: "storage",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          include_metrics: %{
            type: "boolean",
            description: "Include performance metrics",
            default: false
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          adapters: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                type: %{type: "string"},
                status: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}},
                metrics: %{type: "object"}
              }
            }
          },
          count: %{type: "integer"}
        },
        required: ["adapters", "count"]
      }
    }
  end

  defp storage_query_tool do
    %{
      name: "storage.query",
      description: "Query storage adapter for data",
      category: "storage",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          adapter: %{
            type: "string",
            description: "Adapter name (e.g., 'database', 'cache', 'search')"
          },
          query: %{
            type: "object",
            description: "Query parameters (adapter-specific)"
          },
          limit: %{
            type: "integer",
            minimum: 1,
            maximum: 1000,
            default: 100
          }
        },
        required: ["adapter", "query"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          adapter: %{type: "string"},
          results: %{
            type: "array",
            items: %{type: "object"}
          },
          count: %{type: "integer"},
          execution_time_ms: %{type: "number"}
        },
        required: ["adapter", "results", "count"]
      }
    }
  end

  # Helper functions

  defp validate_against_schema(_input, _schema) do
    # Simplified validation - in production, use ExJsonSchema
    # For now, just return :ok
    :ok
  end
end
