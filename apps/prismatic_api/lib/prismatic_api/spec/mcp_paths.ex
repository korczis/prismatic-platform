defmodule PrismaticApi.Spec.McpPaths do
  @moduledoc """
  OpenAPI 3.0 PathItem definitions for the MCP HTTP surface served by
  `PrismaticApi.Controllers.McpController`.

  These routes are NOT auto-discovered by `PrismaticApi.Discovery.Registry`
  because they are explicit Phoenix routes (not facade-module dispatch).
  This module produces them in the shape `PrismaticApi.Spec.ApiSpec` expects
  to merge into its top-level `paths:` map.
  """

  alias OpenApiSpex.MediaType
  alias OpenApiSpex.Operation
  alias OpenApiSpex.Parameter
  alias OpenApiSpex.PathItem
  alias OpenApiSpex.RequestBody
  alias OpenApiSpex.Response
  alias OpenApiSpex.Schema

  @tag "mcp"

  @doc """
  Return the full `path => %PathItem{}` map for every MCP HTTP route.
  """
  @spec paths() :: %{String.t() => PathItem.t()}
  def paths do
    %{
      "/api/mcp/describe" => %PathItem{get: describe_op()},
      "/api/mcp/health" => %PathItem{get: health_op()},
      "/api/mcp/tools" => %PathItem{get: tools_op()},
      "/api/mcp/exec" => %PathItem{post: execute_op()},
      "/api/mcp/jsonrpc" => %PathItem{post: jsonrpc_op()},
      "/api/mcp/events" => %PathItem{get: events_op()},
      "/.well-known/mcp" => %PathItem{get: well_known_op()},
      "/mcp.json" => %PathItem{get: mcp_json_op()}
    }
  end

  @doc """
  Return MCP-specific component schemas to merge into `components.schemas`.
  """
  @spec schemas() :: %{String.t() => Schema.t()}
  def schemas do
    %{
      "McpDescribeResponse" => %Schema{
        type: :object,
        properties: %{
          "ok" => %Schema{type: :boolean},
          "data" => %Schema{
            type: :object,
            properties: %{
              "server" => %Schema{
                type: :object,
                properties: %{
                  "name" => %Schema{type: :string, example: "prismatic-mcp"},
                  "version" => %Schema{type: :string, example: "0.1.0"}
                }
              },
              "protocol_version" => %Schema{type: :string, example: "2024-11-05"},
              "capabilities" => %Schema{type: :object, additionalProperties: true},
              "endpoints" => %Schema{type: :object, additionalProperties: %Schema{type: :string}},
              "auth" => %Schema{type: :object, additionalProperties: true}
            },
            required: ["server", "protocol_version", "endpoints"]
          }
        },
        required: ["ok", "data"]
      },
      "McpExecRequest" => %Schema{
        type: :object,
        properties: %{
          "tool" => %Schema{type: :string, example: "platform.describe"},
          "arguments" => %Schema{type: :object, additionalProperties: true}
        },
        required: ["tool"]
      },
      "McpExecResponse" => %Schema{
        type: :object,
        properties: %{
          "ok" => %Schema{type: :boolean},
          "data" => %Schema{
            type: :object,
            properties: %{
              "success" => %Schema{type: :boolean},
              "tool" => %Schema{type: :string},
              "data" => %Schema{type: :object, additionalProperties: true, nullable: true},
              "errors" => %Schema{type: :array, items: %Schema{type: :object}},
              "warnings" => %Schema{type: :array, items: %Schema{type: :object}},
              "audit_id" => %Schema{type: :string},
              "duration_ms" => %Schema{type: :integer, minimum: 0},
              "timestamp" => %Schema{type: :string, format: "date-time"}
            },
            required: ["success", "tool", "audit_id", "duration_ms"]
          }
        }
      },
      "McpJsonRpcRequest" => %Schema{
        type: :object,
        properties: %{
          "jsonrpc" => %Schema{type: :string, enum: ["2.0"]},
          "id" => %Schema{
            oneOf: [%Schema{type: :integer}, %Schema{type: :string}],
            nullable: true
          },
          "method" => %Schema{type: :string, example: "tools/list"},
          "params" => %Schema{type: :object, additionalProperties: true}
        },
        required: ["jsonrpc", "method"]
      },
      "McpJsonRpcResponse" => %Schema{
        type: :object,
        properties: %{
          "jsonrpc" => %Schema{type: :string, enum: ["2.0"]},
          "id" => %Schema{
            oneOf: [%Schema{type: :integer}, %Schema{type: :string}],
            nullable: true
          },
          "result" => %Schema{type: :object, additionalProperties: true, nullable: true},
          "error" => %Schema{type: :object, additionalProperties: true, nullable: true}
        }
      },
      "McpHealthResponse" => %Schema{
        type: :object,
        properties: %{
          "ok" => %Schema{type: :boolean},
          "data" => %Schema{
            type: :object,
            properties: %{
              "status" => %Schema{type: :string, enum: ["healthy", "degraded", "unhealthy"]},
              "daemon" => %Schema{type: :object, additionalProperties: true},
              "mcp" => %Schema{type: :object, additionalProperties: true},
              "timestamp" => %Schema{type: :string, format: "date-time"}
            }
          }
        }
      },
      "McpToolsResponse" => %Schema{
        type: :object,
        properties: %{
          "ok" => %Schema{type: :boolean},
          "data" => %Schema{
            type: :object,
            properties: %{
              "count" => %Schema{type: :integer, minimum: 0},
              "tools" => %Schema{
                type: :array,
                items: %Schema{
                  type: :object,
                  properties: %{
                    "name" => %Schema{type: :string},
                    "description" => %Schema{type: :string},
                    "inputSchema" => %Schema{type: :object, additionalProperties: true}
                  }
                }
              }
            }
          }
        }
      },
      "McpWellKnown" => %Schema{
        type: :object,
        properties: %{
          "server" => %Schema{type: :object, additionalProperties: true},
          "protocol_version" => %Schema{type: :string},
          "transport" => %Schema{type: :object, additionalProperties: true},
          "documentation" => %Schema{type: :object, additionalProperties: true},
          "auth" => %Schema{type: :object, additionalProperties: true}
        }
      },
      "McpClientConfig" => %Schema{
        type: :object,
        properties: %{
          "mcpServers" => %Schema{type: :object, additionalProperties: true}
        }
      }
    }
  end

  ## ─── operation builders ───────────────────────────────────────────────

  defp describe_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpDescribe",
      summary: "Describe the MCP server",
      description:
        "Return server name/version, MCP protocol version, capability map, " <>
          "endpoint catalog, and current auth/profile mode.",
      responses: %{
        200 => ok_response("McpDescribeResponse", "MCP server description")
      },
      security: []
    }
  end

  defp health_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpHealth",
      summary: "MCP subsystem health",
      description: "Daemon liveness, executor readiness, audit-log status, tool count.",
      responses: %{
        200 => ok_response("McpHealthResponse", "MCP healthy"),
        206 => ok_response("McpHealthResponse", "MCP degraded"),
        503 => ok_response("McpHealthResponse", "MCP unhealthy")
      },
      security: []
    }
  end

  defp tools_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpListTools",
      summary: "List MCP tools",
      description: "Return the registered tool catalog. Optional filters: category, read_only.",
      parameters: [
        %Parameter{name: :category, in: :query, required: false, schema: %Schema{type: :string}},
        %Parameter{name: :read_only, in: :query, required: false, schema: %Schema{type: :boolean}}
      ],
      responses: %{
        200 => ok_response("McpToolsResponse", "Tool catalog")
      },
      security: []
    }
  end

  defp execute_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpExecute",
      summary: "Execute a single MCP tool",
      description: "Run a tool by name with arguments. Returns the canonical execution envelope.",
      requestBody: %RequestBody{
        required: true,
        content: %{
          "application/json" => %MediaType{schema: schema_ref("McpExecRequest")}
        }
      },
      responses: %{
        200 => ok_response("McpExecResponse", "Tool executed"),
        400 => error_response("Missing required 'tool' field"),
        403 => error_response("Tool execution denied (dangerous or insufficient scope)"),
        404 => error_response("Tool not found"),
        422 => error_response("Invalid input or execution failure"),
        504 => error_response("Tool execution timeout")
      }
    }
  end

  defp jsonrpc_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpJsonRpc",
      summary: "JSON-RPC 2.0 passthrough",
      description: "Forward a JSON-RPC request to Prismatic.MCP.Server.handle_request/1.",
      requestBody: %RequestBody{
        required: true,
        content: %{
          "application/json" => %MediaType{schema: schema_ref("McpJsonRpcRequest")}
        }
      },
      responses: %{
        200 => ok_response("McpJsonRpcResponse", "JSON-RPC response")
      }
    }
  end

  defp events_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpEvents",
      summary: "SSE event stream (not yet implemented)",
      description: "Returns 501 with canonical alternatives.",
      responses: %{
        501 => error_response("SSE transport not yet wired")
      },
      security: []
    }
  end

  defp well_known_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpWellKnown",
      summary: "Endpoint discovery manifest",
      description: "Capability/endpoint manifest at /.well-known/mcp for MCP client discovery.",
      responses: %{
        200 => ok_response("McpWellKnown", "Discovery manifest")
      },
      security: []
    }
  end

  defp mcp_json_op do
    %Operation{
      tags: [@tag],
      operationId: "mcpClientConfig",
      summary: "Generated MCP client config",
      description: "Ready-to-use mcp.json fragment for Claude Code and compatible MCP clients.",
      responses: %{
        200 => ok_response("McpClientConfig", "Client config")
      },
      security: []
    }
  end

  ## ─── shared helpers ───────────────────────────────────────────────────

  defp ok_response(schema_name, description) do
    %Response{
      description: description,
      content: %{
        "application/json" => %MediaType{schema: schema_ref(schema_name)}
      }
    }
  end

  defp error_response(description) do
    %Response{
      description: description,
      content: %{
        "application/json" => %MediaType{schema: schema_ref("ErrorResponse")}
      }
    }
  end

  defp schema_ref(name), do: %OpenApiSpex.Reference{"$ref": "#/components/schemas/#{name}"}
end
