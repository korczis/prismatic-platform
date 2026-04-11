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
      agent_deploy_tool(),

      # System tools
      system_health_tool(),
      system_metrics_tool(),
      system_info_tool(),

      # Exec tools
      exec_run_tool(),

      # Storage tools
      storage_adapters_tool(),
      storage_query_tool(),

      # .claude integration tools
      claude_commands_list_tool(),
      claude_commands_get_tool(),
      claude_agents_list_tool(),
      claude_agents_get_tool(),
      claude_agents_discover_tool(),

      # Introspection tools (Elixir/Erlang runtime)
      introspect_modules_tool(),
      introspect_module_analyze_tool(),
      introspect_supervision_tree_tool(),
      introspect_processes_tool(),
      introspect_dependencies_tool(),
      introspect_code_path_tool(),

      # Routes diagnostics tools (Phoenix Router introspection)
      routes_snapshot_tool(),
      routes_coverage_tool(),
      routes_scaffold_tool(),

      # MCP Inter-Instance Communication tools
      mcp_blackboard_put_tool(),
      mcp_blackboard_get_tool(),
      mcp_blackboard_query_tool(),
      mcp_pubsub_pub_tool(),
      mcp_pubsub_sub_tool(),
      mcp_pubsub_unsub_tool(),
      mcp_agent_invoke_tool(),
      mcp_chat_post_tool(),

      # Society tools - Due Diligence Investigation Management
      society_create_tool(),
      society_status_tool(),
      society_agents_list_tool(),
      society_agents_add_tool(),
      society_agents_remove_tool(),

      # Investigation tools - Case Management and Execution
      investigation_create_tool(),
      investigation_plan_tool(),
      investigation_step_tool(),
      investigation_autorun_tool(),
      investigation_snapshot_tool()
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
            maximum: 30_000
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

  defp agent_deploy_tool do
    %{
      name: "agent.deploy",
      description: """
      Register agent deployment with MCP coordination system.

      CRITICAL: This tool MUST be called before any agent deployment to ensure:
      - Complete visibility in MCP Dashboard
      - Real-time coordination with other Claude instances
      - Automatic artifact sharing via MCP Blackboard
      - Full audit trail of agent operations

      This is the PRIMARY enforcement point for mandatory MCP integration.
      """,
      category: "agent",
      requires_auth: true,
      requires_exec_permission: true,
      input_schema: %{
        type: "object",
        properties: %{
          agent_name: %{
            type: "string",
            description: "Agent identifier (e.g., 'phoenix-liveview-specialist')"
          },
          task: %{
            type: "string",
            description: "Task description for the agent"
          },
          coordinator: %{
            type: "string",
            description: "Coordinator Claude instance ID (optional)"
          },
          estimated_duration: %{
            type: "string",
            description: "Estimated task duration (e.g., '15m', '2h')"
          },
          dependencies: %{
            type: "array",
            items: %{type: "string"},
            description: "List of dependent agents",
            default: []
          },
          priority: %{
            type: "string",
            enum: ["critical", "high", "normal", "low"],
            description: "Deployment priority level",
            default: "normal"
          }
        },
        required: ["agent_name", "task"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          deployment_id: %{
            type: "string",
            description: "Unique deployment ID for tracking"
          },
          agent_name: %{type: "string"},
          task: %{type: "string"},
          started_at: %{
            type: "string",
            format: "date-time",
            description: "Deployment start timestamp"
          },
          status: %{
            type: "string",
            enum: ["starting", "running", "completed", "failed"]
          },
          mcp_registered: %{
            type: "boolean",
            description: "Whether deployment registered with MCP"
          },
          broadcast_topics: %{
            type: "array",
            items: %{type: "string"},
            description: "PubSub topics receiving broadcasts"
          }
        },
        required: ["success", "deployment_id", "agent_name", "status", "mcp_registered"]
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
            default: 30_000,
            minimum: 1000,
            maximum: 300_000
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

  # .claude integration tools

  defp claude_commands_list_tool do
    %{
      name: "claude.commands.list",
      description: "List all .claude slash commands with optional filtering",
      category: "claude",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          category: %{
            type: "string",
            enum: ["intelligence", "development", "integration", "strategic", "agent-discovery"],
            description: "Filter by command category"
          },
          search: %{
            type: "string",
            description: "Search in command names/descriptions"
          },
          limit: %{
            type: "integer",
            minimum: 1,
            maximum: 100,
            default: 50
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          commands: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                title: %{type: "string"},
                category: %{type: "string"},
                description: %{type: "string"},
                file_path: %{type: "string"}
              }
            }
          },
          total: %{type: "integer"}
        },
        required: ["commands", "total"]
      }
    }
  end

  defp claude_commands_get_tool do
    %{
      name: "claude.commands.get",
      description: "Get detailed specification for a specific .claude command",
      category: "claude",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          command: %{
            type: "string",
            description: "Command name (with or without leading /)"
          }
        },
        required: ["command"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          name: %{type: "string"},
          title: %{type: "string"},
          description: %{type: "string"},
          category: %{type: "string"},
          usage: %{type: "string"},
          examples: %{type: "array", items: %{type: "string"}},
          features: %{type: "array", items: %{type: "string"}},
          parameters: %{type: "array"},
          file_path: %{type: "string"}
        }
      }
    }
  end

  defp claude_agents_list_tool do
    %{
      name: "claude.agents.list",
      description: "List all .claude agents with optional filtering",
      category: "claude",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          classification: %{
            type: "string",
            enum: ["supreme", "strategic", "tactical", "specialist", "domain", "czech-intel"],
            description: "Filter by agent classification"
          },
          domain: %{
            type: "string",
            enum: ["osint", "llm", "storage", "web", "analytics", "security"],
            description: "Filter by agent domain"
          },
          authority_level: %{
            type: "string",
            enum: ["supreme", "high", "medium", "standard"],
            description: "Filter by minimum authority level"
          },
          status: %{
            type: "string",
            enum: ["active", "idle", "standby"],
            description: "Filter by agent status"
          },
          limit: %{
            type: "integer",
            minimum: 1,
            maximum: 100,
            default: 50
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
                classification: %{type: "string"},
                domain: %{type: "string"},
                authority_level: %{type: "string"},
                status: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}},
                file_path: %{type: "string"}
              }
            }
          },
          total: %{type: "integer"}
        },
        required: ["agents", "total"]
      }
    }
  end

  defp claude_agents_get_tool do
    %{
      name: "claude.agents.get",
      description: "Get detailed specification for a specific .claude agent",
      category: "claude",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          agent_id: %{
            type: "string",
            description: "Agent identifier"
          }
        },
        required: ["agent_id"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          id: %{type: "string"},
          name: %{type: "string"},
          description: %{type: "string"},
          classification: %{type: "string"},
          domain: %{type: "string"},
          authority_level: %{type: "string"},
          capabilities: %{type: "array", items: %{type: "string"}},
          tools: %{type: "array", items: %{type: "string"}},
          usage_examples: %{type: "array", items: %{type: "string"}},
          coordination: %{type: "string"},
          file_path: %{type: "string"}
        }
      }
    }
  end

  defp claude_agents_discover_tool do
    %{
      name: "claude.agents.discover",
      description: "AI-powered agent discovery for specific tasks",
      category: "claude",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          task_description: %{
            type: "string",
            description: "Natural language task description"
          },
          max_agents: %{
            type: "integer",
            minimum: 1,
            maximum: 20,
            default: 8,
            description: "Maximum agents to return"
          },
          domain_hint: %{
            type: "string",
            description: "Optional domain hint to narrow search"
          },
          min_authority: %{
            type: "string",
            enum: ["supreme", "high", "medium", "standard"],
            description: "Minimum authority level filter"
          }
        },
        required: ["task_description"],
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
                match_score: %{type: "number"},
                classification: %{type: "string"},
                domain: %{type: "string"},
                authority_level: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}}
              }
            }
          },
          match_scores: %{type: "array", items: %{type: "number"}},
          reasoning: %{type: "string"},
          total_candidates: %{type: "integer"}
        },
        required: ["agents", "reasoning"]
      }
    }
  end

  # ============================================================================
  # Introspection Tools (Elixir/Erlang Runtime)
  # ============================================================================

  defp introspect_modules_tool do
    %{
      name: "introspect.modules",
      description: "List all loaded Elixir/Erlang modules with optional filtering",
      category: "introspection",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          pattern: %{type: "string", description: "Regex pattern to filter module names"},
          application: %{type: "string", description: "Filter by application name"},
          behaviours: %{
            type: "array",
            items: %{type: "string"},
            description: "Filter by implemented behaviours"
          }
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          modules: %{type: "array", items: %{type: "string"}},
          count: %{type: "integer"}
        },
        required: ["modules", "count"]
      }
    }
  end

  defp introspect_module_analyze_tool do
    %{
      name: "introspect.module.analyze",
      description: "Deep analysis of a specific module (functions, types, behaviours, docs)",
      category: "introspection",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          module: %{
            type: "string",
            description: "Module name to analyze (e.g., 'Prismatic.MCP.Introspection')"
          }
        },
        required: ["module"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          module: %{type: "string"},
          path: %{type: "string"},
          functions: %{type: "array", items: %{type: "object"}},
          types: %{type: "array"},
          behaviours: %{type: "array", items: %{type: "string"}},
          attributes: %{type: "object"},
          docs: %{type: "string"},
          compilation_info: %{type: "object"},
          version: %{type: "string"},
          size: %{type: "integer"}
        },
        required: ["module"]
      }
    }
  end

  defp introspect_supervision_tree_tool do
    %{
      name: "introspect.supervision_tree",
      description: "Get hierarchical supervision tree for a supervisor",
      category: "introspection",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          supervisor: %{type: "string", description: "Supervisor module name or PID"}
        },
        required: ["supervisor"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          supervisor: %{type: "string"},
          pid: %{type: "string"},
          children: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                pid: %{type: "string"},
                type: %{type: "string", enum: ["worker", "supervisor"]},
                modules: %{type: "array", items: %{type: "string"}},
                children: %{type: "array"}
              }
            }
          }
        },
        required: ["supervisor", "children"]
      }
    }
  end

  defp introspect_processes_tool do
    %{
      name: "introspect.processes",
      description: "List all GenServer processes with state summaries and memory usage",
      category: "introspection",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          filter: %{type: "string", description: "Optional filter for process names"}
        },
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          processes: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                pid: %{type: "string"},
                memory: %{type: "integer"},
                message_queue_len: %{type: "integer"}
              }
            }
          },
          count: %{type: "integer"}
        },
        required: ["processes", "count"]
      }
    }
  end

  defp introspect_dependencies_tool do
    %{
      name: "introspect.dependencies",
      description: "Get module dependencies (forward and reverse)",
      category: "introspection",
      requires_auth: false,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          module: %{type: "string", description: "Module name to analyze"},
          direction: %{
            type: "string",
            enum: ["forward", "reverse", "both"],
            description: "Dependency direction"
          }
        },
        required: ["module"],
        additionalProperties: false
      },
      output_schema: %{
        type: "object",
        properties: %{
          module: %{type: "string"},
          forward_dependencies: %{type: "array", items: %{type: "string"}},
          reverse_dependencies: %{type: "array", items: %{type: "string"}}
        },
        required: ["module"]
      }
    }
  end

  defp introspect_code_path_tool do
    %{
      name: "introspect.code_path",
      description: "Get Erlang code paths, loaded applications, and module statistics",
      category: "introspection",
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
          code_paths: %{type: "array", items: %{type: "string"}},
          applications: %{type: "array", items: %{type: "string"}},
          loaded_modules: %{type: "integer"},
          root_dir: %{type: "string"},
          lib_dir: %{type: "string"}
        },
        required: ["code_paths", "applications", "loaded_modules"]
      }
    }
  end

  defp routes_snapshot_tool do
    %{
      name: "routes.snapshot",
      description:
        "Generate JSON snapshot of all Phoenix routes using direct BEAM introspection (Phoenix.Router.routes/1)",
      category: "routes_diagnostics",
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
          generated_at: %{
            type: "string",
            format: "date-time",
            description: "Timestamp when snapshot was generated"
          },
          total_routes: %{type: "integer", description: "Total number of routes"},
          routes: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                verb: %{type: "string", description: "HTTP verb (GET, POST, etc.)"},
                path: %{type: "string", description: "Route path pattern"},
                controller: %{type: "string", description: "Controller module name"},
                action: %{type: "string", description: "Controller action"},
                helper: %{type: "string", description: "Route helper name"}
              },
              required: ["verb", "path", "controller", "action"]
            }
          }
        },
        required: ["generated_at", "total_routes", "routes"]
      }
    }
  end

  defp routes_coverage_tool do
    %{
      name: "routes.coverage",
      description:
        "Analyze test coverage for Phoenix routes - identify which routes have tests and which don't",
      category: "routes_diagnostics",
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
          total_routes: %{type: "integer", description: "Total number of routes analyzed"},
          covered_routes: %{type: "integer", description: "Number of routes with tests"},
          uncovered_routes: %{type: "integer", description: "Number of routes without tests"},
          coverage_percentage: %{
            type: "number",
            description: "Percentage of routes with test coverage"
          },
          routes: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                verb: %{type: "string"},
                path: %{type: "string"},
                controller: %{type: "string"},
                action: %{type: "string"},
                has_test: %{type: "boolean", description: "Whether this route has test coverage"}
              }
            }
          },
          missing_tests: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                verb: %{type: "string"},
                path: %{type: "string"},
                controller: %{type: "string"},
                action: %{type: "string"}
              }
            },
            description: "Routes that need test coverage"
          },
          generated_at: %{type: "string", format: "date-time"}
        },
        required: ["total_routes", "covered_routes", "uncovered_routes", "coverage_percentage"]
      }
    }
  end

  defp routes_scaffold_tool do
    %{
      name: "routes.scaffold",
      description:
        "Get information about routes without test coverage - use CLI 'mix routes.scaffold' to generate actual test files",
      category: "routes_diagnostics",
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
          message: %{type: "string", description: "Guidance message about using CLI"},
          uncovered_routes: %{type: "integer", description: "Number of routes that need tests"},
          missing_tests: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                verb: %{type: "string"},
                path: %{type: "string"},
                controller: %{type: "string"},
                action: %{type: "string"}
              }
            },
            description: "Routes that would have scaffolds generated"
          },
          note: %{type: "string", description: "Additional guidance"}
        },
        required: ["message", "uncovered_routes", "note"]
      }
    }
  end

  # MCP Inter-Instance Communication Tool Definitions

  defp mcp_blackboard_put_tool do
    %{
      name: "blackboard.put",
      description:
        "Put message on Blackboard frame - enables Claude instances to share data via the Blackboard pattern",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          frame: %{
            type: "string",
            description: "Blackboard frame name (e.g., 'agents', 'tasks', 'coordination')"
          },
          key: %{type: "string", description: "Message key/identifier"},
          value: %{type: "object", description: "Message payload (any JSON object)"},
          metadata: %{
            type: "object",
            description: "Optional metadata",
            properties: %{
              ttl: %{type: "integer", description: "Time-to-live in seconds"},
              priority: %{type: "string", enum: ["low", "normal", "high", "critical"]},
              tags: %{type: "array", items: %{type: "string"}}
            }
          }
        },
        required: ["frame", "key", "value"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          frame: %{type: "string"},
          key: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"}
        }
      }
    }
  end

  defp mcp_blackboard_get_tool do
    %{
      name: "blackboard.get",
      description:
        "Get message from Blackboard frame - retrieve shared data posted by other Claude instances",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          frame: %{type: "string", description: "Blackboard frame name"},
          key: %{type: "string", description: "Message key to retrieve"}
        },
        required: ["frame", "key"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          found: %{type: "boolean"},
          frame: %{type: "string"},
          key: %{type: "string"},
          value: %{type: "object", description: "Message payload"},
          metadata: %{type: "object"},
          timestamp: %{type: "string", format: "date-time"}
        }
      }
    }
  end

  defp mcp_blackboard_query_tool do
    %{
      name: "blackboard.query",
      description:
        "Query Blackboard frame for messages - search and filter shared data with advanced criteria",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          frame: %{type: "string", description: "Blackboard frame name"},
          filters: %{
            type: "object",
            description: "Query filters",
            properties: %{
              tags: %{type: "array", items: %{type: "string"}, description: "Filter by tags"},
              priority: %{type: "string", description: "Filter by priority"},
              since: %{
                type: "string",
                format: "date-time",
                description: "Messages since timestamp"
              }
            }
          },
          limit: %{type: "integer", default: 100, description: "Maximum results to return"}
        },
        required: ["frame"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          frame: %{type: "string"},
          results: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                key: %{type: "string"},
                value: %{type: "object"},
                metadata: %{type: "object"},
                timestamp: %{type: "string", format: "date-time"}
              }
            }
          },
          total: %{type: "integer"},
          query_time_ms: %{type: "number"}
        }
      }
    }
  end

  defp mcp_pubsub_pub_tool do
    %{
      name: "pubsub.pub",
      description:
        "Publish event to PubSub topic - broadcast messages to all subscribed Claude instances in real-time",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{type: "string", description: "PubSub topic (must start with 'mcp:')"},
          event_type: %{type: "string", description: "Event type identifier"},
          data: %{type: "object", description: "Event payload"},
          correlation_id: %{
            type: "string",
            description: "Optional correlation ID for request tracking"
          },
          reply_to: %{type: "string", description: "Optional reply-to topic for response routing"}
        },
        required: ["topic", "event_type", "data"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          topic: %{type: "string"},
          event_type: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"},
          subscribers_notified: %{type: "integer", description: "Number of instances notified"}
        }
      }
    }
  end

  defp mcp_pubsub_sub_tool do
    %{
      name: "pubsub.sub",
      description:
        "Subscribe to PubSub topic - receive real-time events from other Claude instances",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{type: "string", description: "PubSub topic to subscribe to"},
          instance_id: %{type: "string", description: "Your MCP instance ID from handshake"}
        },
        required: ["topic", "instance_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          topic: %{type: "string"},
          instance_id: %{type: "string"},
          subscription_id: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"}
        }
      }
    }
  end

  defp mcp_pubsub_unsub_tool do
    %{
      name: "pubsub.unsub",
      description: "Unsubscribe from PubSub topic - stop receiving events from specific topic",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          topic: %{type: "string", description: "PubSub topic to unsubscribe from"},
          instance_id: %{type: "string", description: "Your MCP instance ID"}
        },
        required: ["topic", "instance_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          topic: %{type: "string"},
          instance_id: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"}
        }
      }
    }
  end

  defp mcp_agent_invoke_tool do
    %{
      name: "agent.invoke",
      description:
        "Invoke specialized agent for task execution - delegate work to 550+ domain experts with automatic agent selection",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: true,
      input_schema: %{
        type: "object",
        properties: %{
          agent_name: %{
            type: "string",
            description: "Agent identifier or 'auto' for automatic selection"
          },
          task: %{type: "string", description: "Task description for the agent"},
          args: %{type: "object", description: "Task-specific arguments"},
          timeout_ms: %{
            type: "integer",
            default: 300_000,
            description: "Execution timeout in milliseconds"
          },
          correlation_id: %{type: "string", description: "Optional correlation ID for tracking"}
        },
        required: ["task"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          agent_used: %{type: "string", description: "Agent that executed the task"},
          result: %{type: "object", description: "Task execution result"},
          execution_time_ms: %{type: "number"},
          correlation_id: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"}
        }
      }
    }
  end

  defp mcp_chat_post_tool do
    %{
      name: "chat.post",
      description:
        "Post message to chat channel - send visible messages to UI chat that users can see, creating transparency in multi-instance coordination",
      category: "mcp_communication",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          channel: %{
            type: "string",
            description: "Chat channel identifier (e.g., 'general', 'coordination', 'debug')"
          },
          text: %{type: "string", description: "Message text content"},
          metadata: %{
            type: "object",
            description: "Optional metadata",
            properties: %{
              instance_id: %{type: "string", description: "Sender instance ID"},
              message_type: %{
                type: "string",
                enum: ["info", "status", "warning", "success", "error"]
              },
              attachments: %{type: "array", items: %{type: "object"}}
            }
          }
        },
        required: ["channel", "text"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          message_id: %{type: "string"},
          channel: %{type: "string"},
          timestamp: %{type: "string", format: "date-time"},
          visible_to_users: %{type: "boolean", description: "Whether message is visible in UI"}
        }
      }
    }
  end

  # Society Tools - Due Diligence Investigation Management

  defp society_create_tool do
    %{
      name: "society.create",
      description: "Create a new investigation society with agents and configuration",
      category: "society",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          case_id: %{type: "string", description: "Unique case identifier"},
          name: %{type: "string", description: "Human-readable society name"},
          type: %{type: "string", enum: ["osint", "compliance", "research"], default: "osint"},
          agents: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                agent_name: %{type: "string"},
                role: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}}
              },
              required: ["agent_name", "role"]
            }
          },
          configuration: %{type: "object", description: "Society-specific config"}
        },
        required: ["case_id", "name"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string"},
          case_id: %{type: "string"},
          room_url: %{type: "string"},
          status: %{type: "string"}
        }
      }
    }
  end

  defp society_status_tool do
    %{
      name: "society.status",
      description: "Get society status, agents, and metrics",
      category: "society",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"}
        },
        required: ["society_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string"},
          name: %{type: "string"},
          status: %{type: "string"},
          agents: %{type: "array", items: %{type: "object"}},
          metrics: %{type: "object"},
          health: %{type: "string"}
        }
      }
    }
  end

  defp society_agents_list_tool do
    %{
      name: "society.agents.list",
      description: "List all agents in a society",
      category: "society",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"}
        },
        required: ["society_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          agents: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                agent_name: %{type: "string"},
                role: %{type: "string"},
                status: %{type: "string"},
                capabilities: %{type: "array", items: %{type: "string"}},
                health: %{type: "string"}
              }
            }
          }
        }
      }
    }
  end

  defp society_agents_add_tool do
    %{
      name: "society.agents.add",
      description: "Add an agent to a society",
      category: "society",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"},
          agent_spec: %{
            type: "object",
            properties: %{
              agent_name: %{type: "string"},
              role: %{type: "string"},
              capabilities: %{type: "array", items: %{type: "string"}}
            },
            required: ["agent_name", "role"]
          }
        },
        required: ["society_id", "agent_spec"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          agent_id: %{type: "string"},
          message: %{type: "string"}
        }
      }
    }
  end

  defp society_agents_remove_tool do
    %{
      name: "society.agents.remove",
      description: "Remove an agent from a society",
      category: "society",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"},
          agent_name: %{type: "string", description: "Agent to remove"}
        },
        required: ["society_id", "agent_name"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          success: %{type: "boolean"},
          message: %{type: "string"}
        }
      }
    }
  end

  # Investigation Tools - Case Management and Execution

  defp investigation_create_tool do
    %{
      name: "investigation.create",
      description: "Create new investigation case with society",
      category: "investigation",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          subject: %{type: "string", description: "Investigation subject (company, person, etc.)"},
          scope: %{type: "string", description: "Investigation scope and objectives"},
          providers: %{
            type: "array",
            items: %{type: "string"},
            description: "OSINT providers to use (ares, isir, justice, cuzk)"
          }
        },
        required: ["subject", "scope"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          case_id: %{type: "string"},
          society_id: %{type: "string"},
          room_url: %{type: "string"}
        }
      }
    }
  end

  defp investigation_plan_tool do
    %{
      name: "investigation.plan",
      description: "Generate or refine investigation plan (LLM-IR)",
      category: "investigation",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"},
          user_input: %{type: "string", description: "Optional refinement instructions"}
        },
        required: ["society_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          ir_version: %{type: "string"},
          plan: %{type: "object"},
          steps: %{type: "array", items: %{type: "object"}},
          validation: %{type: "object"}
        }
      }
    }
  end

  defp investigation_step_tool do
    %{
      name: "investigation.step",
      description: "Execute single investigation step",
      category: "investigation",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"},
          step_id: %{type: "string", description: "Step to execute"}
        },
        required: ["society_id", "step_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          step_id: %{type: "string"},
          status: %{type: "string"},
          result: %{type: "object"},
          findings: %{type: "array", items: %{type: "object"}},
          next_steps: %{type: "array", items: %{type: "string"}}
        }
      }
    }
  end

  defp investigation_autorun_tool do
    %{
      name: "investigation.autorun",
      description: "Execute investigation plan with DAG executor",
      category: "investigation",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"},
          from_step: %{type: "string", description: "Optional starting step"}
        },
        required: ["society_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          run_id: %{type: "string"},
          status: %{type: "string"},
          progress: %{type: "object"},
          estimated_completion: %{type: "string"}
        }
      }
    }
  end

  defp investigation_snapshot_tool do
    %{
      name: "investigation.snapshot",
      description: "Create atomic snapshot of investigation state",
      category: "investigation",
      requires_auth: true,
      requires_exec_permission: false,
      input_schema: %{
        type: "object",
        properties: %{
          society_id: %{type: "string", description: "Society identifier"}
        },
        required: ["society_id"]
      },
      output_schema: %{
        type: "object",
        properties: %{
          snapshot_id: %{type: "string"},
          hash: %{type: "string"},
          timestamp: %{type: "string"},
          components: %{
            type: "object",
            properties: %{
              ir: %{type: "boolean"},
              chat: %{type: "boolean"},
              findings: %{type: "boolean"},
              graph_state: %{type: "boolean"}
            }
          }
        }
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
