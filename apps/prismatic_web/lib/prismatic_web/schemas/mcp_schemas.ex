defmodule PrismaticWeb.Schemas.MCPSchemas do
  @moduledoc """
  OpenAPI schemas for Model Context Protocol (MCP) endpoints.

  Defines comprehensive request/response schemas for all MCP operations including
  system introspection, state management, tool execution, and event streaming.
  """

  alias OpenApiSpex.Reference
  alias OpenApiSpex.Schema

  require OpenApiSpex

  defmodule MCPManifest do
    @moduledoc "System manifest containing capabilities and metadata"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP System Manifest",
      description: """
      Complete system manifest including capabilities, agents, tools, and communication channels.
      This provides Claude Code with comprehensive system introspection data.
      """,
      type: :object,
      properties: %{
        system: %Schema{
          type: :object,
          properties: %{
            name: %Schema{type: :string, example: "Prismatic Platform"},
            version: %Schema{type: :string, example: "0.1.0"},
            environment: %Schema{type: :string, enum: ["dev", "test", "prod"], example: "dev"},
            uptime_seconds: %Schema{type: :integer, example: 86_400},
            node_name: %Schema{type: :string, example: "prismatic@localhost"},
            otp_release: %Schema{type: :string, example: "27.1.2"}
          },
          required: [:name, :version, :environment]
        },
        capabilities: %Schema{
          type: :object,
          properties: %{
            agents: %Schema{
              type: :object,
              properties: %{
                total_count: %Schema{type: :integer, example: 180},
                active_count: %Schema{type: :integer, example: 42},
                categories: %Schema{
                  type: :array,
                  items: %Schema{type: :string},
                  example: ["osint", "legal", "financial", "technical"]
                }
              }
            },
            storage: %Schema{
              type: :object,
              properties: %{
                adapters: %Schema{
                  type: :array,
                  items: %Schema{type: :string},
                  example: ["ets", "postgresql", "meilisearch"]
                },
                total_capacity_gb: %Schema{type: :number, example: 500.0}
              }
            },
            osint: %Schema{
              type: :object,
              properties: %{
                sources_count: %Schema{type: :integer, example: 27_000},
                providers: %Schema{
                  type: :array,
                  items: %Schema{type: :string},
                  example: ["eu_legal", "business_registries", "social_media"]
                }
              }
            }
          }
        },
        communication: %Schema{
          type: :object,
          properties: %{
            pubsub_topics: %Schema{
              type: :array,
              items: %Schema{type: :string},
              example: ["agent:coordination", "osint:reports", "system:health"]
            },
            blackboard_frames: %Schema{type: :integer, example: 1247},
            active_subscriptions: %Schema{type: :integer, example: 18}
          }
        },
        tools: %Schema{
          type: :object,
          properties: %{
            count: %Schema{type: :integer, example: 24},
            categories: %Schema{
              type: :array,
              items: %Schema{type: :string},
              example: ["system", "osint", "agents", "storage"]
            }
          }
        }
      },
      required: [:system, :capabilities],
      example: %{
        "system" => %{
          "name" => "Prismatic Platform",
          "version" => "0.1.0",
          "environment" => "dev",
          "uptime_seconds" => 86_400,
          "node_name" => "prismatic@localhost",
          "otp_release" => "27.1.2"
        },
        "capabilities" => %{
          "agents" => %{
            "total_count" => 180,
            "active_count" => 42,
            "categories" => ["osint", "legal", "financial", "technical"]
          },
          "storage" => %{
            "adapters" => ["ets", "postgresql", "meilisearch"],
            "total_capacity_gb" => 500.0
          }
        },
        "communication" => %{
          "pubsub_topics" => ["agent:coordination", "osint:reports"],
          "blackboard_frames" => 1247
        }
      }
    })
  end

  defmodule MCPState do
    @moduledoc "Runtime state snapshot with metrics and status"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Runtime State",
      description: """
      Comprehensive runtime state including system metrics, agent status,
      storage health, and blackboard activity. Supports scope filtering
      for targeted introspection.
      """,
      type: :object,
      properties: %{
        timestamp: %Schema{type: :string, format: :"date-time"},
        scope: %Schema{type: :string, enum: ["all", "system", "agents", "storage", "blackboard"]},
        detail: %Schema{type: :string, enum: ["minimal", "normal", "detailed"]},
        system_metrics: %Schema{
          type: :object,
          properties: %{
            cpu_usage_percent: %Schema{type: :number, example: 15.3},
            memory_usage_mb: %Schema{type: :number, example: 512.7},
            process_count: %Schema{type: :integer, example: 847},
            message_queue_len: %Schema{type: :integer, example: 0}
          }
        },
        agent_status: %Schema{
          type: :object,
          properties: %{
            active_agents: %Schema{type: :integer, example: 42},
            idle_agents: %Schema{type: :integer, example: 138},
            executing_tasks: %Schema{type: :integer, example: 7},
            recent_completions: %Schema{type: :integer, example: 234}
          }
        },
        storage_health: %Schema{
          type: :object,
          additionalProperties: %Schema{
            type: :object,
            properties: %{
              status: %Schema{type: :string, enum: ["healthy", "degraded", "error"]},
              latency_ms: %Schema{type: :number, example: 2.5},
              operations_per_sec: %Schema{type: :number, example: 450.0}
            }
          }
        },
        blackboard: %Schema{
          type: :object,
          properties: %{
            total_frames: %Schema{type: :integer, example: 1247},
            active_subscriptions: %Schema{type: :integer, example: 18},
            recent_activity: %Schema{type: :integer, example: 15}
          }
        }
      },
      required: [:timestamp, :scope, :detail],
      example: %{
        "timestamp" => "2025-01-10T14:30:00Z",
        "scope" => "all",
        "detail" => "normal",
        "system_metrics" => %{
          "cpu_usage_percent" => 15.3,
          "memory_usage_mb" => 512.7,
          "process_count" => 847
        },
        "agent_status" => %{
          "active_agents" => 42,
          "executing_tasks" => 7
        }
      }
    })
  end

  defmodule MCPTool do
    @moduledoc "Tool definition with input/output schemas"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Tool Definition",
      description: "Complete tool specification including schemas and metadata",
      type: :object,
      properties: %{
        name: %Schema{type: :string, example: "system.health"},
        description: %Schema{type: :string, example: "Get comprehensive system health status"},
        category: %Schema{type: :string, example: "system"},
        input_schema: %Schema{
          type: :object,
          description: "JSON Schema for tool input validation"
        },
        output_schema: %Schema{
          type: :object,
          description: "JSON Schema for tool output validation"
        },
        examples: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              name: %Schema{type: :string},
              input: %Schema{type: :object},
              output: %Schema{type: :object}
            }
          }
        },
        permissions: %Schema{
          type: :array,
          items: %Schema{type: :string},
          example: ["mcp.read"]
        }
      },
      required: [:name, :description, :input_schema, :output_schema],
      example: %{
        "name" => "system.health",
        "description" => "Get comprehensive system health status",
        "category" => "system",
        "input_schema" => %{
          "type" => "object",
          "properties" => %{
            "scope" => %{
              "type" => "string",
              "enum" => ["summary", "detailed"]
            }
          }
        },
        "output_schema" => %{
          "type" => "object",
          "properties" => %{
            "status" => %{"type" => "string"},
            "details" => %{"type" => "object"}
          }
        }
      }
    })
  end

  defmodule MCPToolsRegistry do
    @moduledoc "Complete tools registry response"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Tools Registry",
      description: "Registry of all available tools with their specifications",
      type: :object,
      properties: %{
        tools: %Schema{
          type: :array,
          items: %Reference{"$ref": "#/components/schemas/MCPTool"},
          description: "Array of available tools"
        },
        count: %Schema{
          type: :integer,
          example: 24,
          description: "Total number of tools"
        }
      },
      required: [:tools, :count]
    })
  end

  defmodule MCPExecRequest do
    @moduledoc "Tool execution request"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Execution Request",
      description: """
      Request to execute a tool with specified arguments. Supports dry-run mode
      for execution planning and custom timeout configuration.
      """,
      type: :object,
      properties: %{
        tool: %Schema{
          type: :string,
          description: "Tool name to execute",
          example: "system.health"
        },
        args: %Schema{
          type: :object,
          description: "Tool arguments (validated against tool's input schema)",
          additionalProperties: true,
          example: %{"scope" => "detailed"}
        },
        dry_run: %Schema{
          type: :boolean,
          description: "If true, returns execution plan without running",
          example: false,
          default: false
        },
        timeout_ms: %Schema{
          type: :integer,
          description: "Execution timeout in milliseconds",
          example: 30_000,
          default: 30_000,
          minimum: 1000,
          maximum: 300_000
        }
      },
      required: [:tool],
      example: %{
        "tool" => "system.health",
        "args" => %{"scope" => "detailed"},
        "dry_run" => false,
        "timeout_ms" => 30_000
      }
    })
  end

  defmodule MCPExecResponse do
    @moduledoc "Tool execution response"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Execution Response",
      description: "Result of tool execution or execution plan if dry_run=true",
      type: :object,
      properties: %{
        execution_id: %Schema{
          type: :string,
          description: "Unique execution identifier for tracking",
          example: "exec_a1b2c3d4e5f6g7h8"
        },
        dry_run: %Schema{
          type: :boolean,
          description: "Whether this was a dry run execution"
        },
        tool: %Schema{
          type: :string,
          description: "Tool that was executed"
        },
        result: %Schema{
          type: :object,
          description: "Actual execution result (only if dry_run=false)",
          additionalProperties: true
        },
        plan: %Schema{
          type: :object,
          description: "Execution plan (only if dry_run=true)",
          properties: %{
            steps: %Schema{
              type: :array,
              items: %Schema{type: :string}
            },
            estimated_duration_ms: %Schema{type: :integer},
            required_permissions: %Schema{
              type: :array,
              items: %Schema{type: :string}
            }
          }
        }
      },
      required: [:execution_id, :dry_run, :tool],
      example: %{
        "execution_id" => "exec_a1b2c3d4e5f6g7h8",
        "dry_run" => false,
        "tool" => "system.health",
        "result" => %{
          "status" => "healthy",
          "details" => %{
            "cpu" => "15.3%",
            "memory" => "512MB"
          }
        }
      }
    })
  end

  defmodule MCPResponse do
    @moduledoc "Standard MCP API response wrapper"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP API Response",
      description: "Standard response wrapper for all MCP endpoints",
      type: :object,
      properties: %{
        ok: %Schema{
          type: :boolean,
          description: "Success indicator"
        },
        data: %Schema{
          oneOf: [
            %Reference{"$ref": "#/components/schemas/MCPManifest"},
            %Reference{"$ref": "#/components/schemas/MCPState"},
            %Reference{"$ref": "#/components/schemas/MCPToolsRegistry"}
          ],
          description: "Response data (varies by endpoint)"
        },
        generated_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Response generation timestamp"
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "Data snapshot timestamp (for state endpoint)"
        }
      },
      required: [:ok],
      example: %{
        "ok" => true,
        "data" => %{},
        "generated_at" => "2025-01-10T14:30:00Z"
      }
    })
  end

  defmodule MCPError do
    @moduledoc "MCP-specific error response"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Error Response",
      description: "Error response with MCP-specific error codes and context",
      type: :object,
      properties: %{
        error: %Schema{
          type: :object,
          properties: %{
            type: %Schema{
              type: :string,
              enum: [
                "not_found",
                "unauthorized",
                "forbidden",
                "rate_limit_exceeded",
                "invalid_tool",
                "invalid_arguments",
                "concurrency_limit",
                "timeout",
                "internal_error"
              ],
              description: "Error type for programmatic handling"
            },
            message: %Schema{
              type: :string,
              description: "Human-readable error message"
            },
            execution_id: %Schema{
              type: :string,
              description: "Execution ID (for exec endpoint errors)"
            },
            retry_after_ms: %Schema{
              type: :integer,
              description: "Retry delay for rate limit errors"
            }
          },
          required: [:type, :message]
        }
      },
      required: [:error],
      example: %{
        "error" => %{
          "type" => "rate_limit_exceeded",
          "message" => "Rate limit exceeded. Please retry after 60 seconds.",
          "retry_after_ms" => 60_000
        }
      }
    })
  end

  defmodule MCPStateParams do
    @moduledoc "Query parameters for state endpoint"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP State Query Parameters",
      description: "Optional parameters for filtering state snapshot scope and detail level",
      type: :object,
      properties: %{
        scope: %Schema{
          type: :string,
          enum: ["all", "system", "agents", "storage", "blackboard"],
          description: "Scope of state to include in snapshot",
          example: "all",
          default: "all"
        },
        detail: %Schema{
          type: :string,
          enum: ["minimal", "normal", "detailed"],
          description: "Level of detail to include",
          example: "normal",
          default: "normal"
        }
      }
    })
  end

  defmodule MCPToolMetadata do
    @moduledoc "Extended tool metadata from canonical Executor registry"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Tool Metadata",
      description: """
      Extended metadata for a tool from the canonical Executor registry.
      Includes safety classification, authorization, and audit policy.
      """,
      type: :object,
      properties: %{
        name: %Schema{type: :string, example: "platform.describe"},
        summary: %Schema{type: :string, example: "Return platform identity and capabilities"},
        category: %Schema{
          type: :string,
          enum: ["platform", "runtime", "development", "session", "agent"],
          example: "platform"
        },
        read_only: %Schema{type: :boolean, example: true, description: "Whether the tool mutates state"},
        dangerous: %Schema{type: :boolean, example: false, description: "Whether the tool can cause data loss"},
        timeout_ms: %Schema{type: :integer, example: 30_000},
        auth_scope: %Schema{
          type: :string,
          enum: ["mcp:read", "mcp:exec", "mcp:admin"],
          example: "mcp:read"
        },
        audit_class: %Schema{
          type: :string,
          enum: ["silent", "log", "persist"],
          example: "log"
        },
        tags: %Schema{
          type: :array,
          items: %Schema{type: :string},
          example: ["introspection", "identity"]
        },
        input_schema: %Schema{type: :object, description: "JSON Schema for input validation"},
        output_schema: %Schema{type: :object, description: "JSON Schema for output shape"}
      },
      required: [:name, :summary, :category, :read_only, :auth_scope]
    })
  end

  defmodule MCPExecutorEnvelope do
    @moduledoc "Canonical execution result envelope from MCP Executor"

    @spec schema() :: Schema.t()
    OpenApiSpex.schema(%{
      title: "MCP Executor Envelope",
      description: """
      Structured result envelope from the canonical MCP Executor.
      Every tool execution returns this shape regardless of transport.
      """,
      type: :object,
      properties: %{
        success: %Schema{type: :boolean, description: "Whether execution succeeded"},
        tool: %Schema{type: :string, description: "Tool that was executed"},
        data: %Schema{type: :object, description: "Execution result data (null on failure)", nullable: true},
        errors: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              code: %Schema{type: :string, example: "TIMEOUT"},
              message: %Schema{type: :string, example: "Execution exceeded 30000ms"}
            }
          }
        },
        warnings: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              code: %Schema{type: :string},
              message: %Schema{type: :string}
            }
          }
        },
        audit_id: %Schema{type: :string, example: "exec_1a2b3c4d5e6f7g8h"},
        duration_ms: %Schema{type: :integer, example: 12},
        timestamp: %Schema{type: :string, format: :"date-time"}
      },
      required: [:success, :tool, :audit_id, :duration_ms, :timestamp]
    })
  end
end
