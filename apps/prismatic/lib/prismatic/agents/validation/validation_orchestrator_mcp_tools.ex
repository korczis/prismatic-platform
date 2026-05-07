defmodule Prismatic.Agents.Validation.ValidationOrchestratorMCPTools do
  @moduledoc """
  Model Context Protocol (MCP) tools for Validation Pipeline Orchestration.

  This module exposes validation orchestration capabilities through MCP tools,
  allowing external systems and LLMs to coordinate tri-modal validation workflows
  across Prolog, Lean 4, and Nabla Infinity agents.

  ## Available MCP Tools

  - `validation.orchestrate` - Start complete validation workflow
  - `validation.get_session` - Retrieve validation session status and results
  - `validation.cancel_session` - Cancel running validation session
  - `validation.retry_failed` - Retry failed validation tasks
  - `validation.get_metrics` - Get orchestration performance metrics
  - `validation.update_workflow` - Update workflow definitions
  - `validation.list_workflows` - List available validation workflows

  ## Usage

  These tools are automatically registered with the MCP server when the
  ValidationOrchestrator is started and can be called by external MCP clients.

  ## Tool Schemas

  Each tool has a defined JSON schema for input validation and documentation
  generation for LLM consumption.
  """

  require Logger

  @doc """
  Registers all validation orchestration MCP tools with the MCP server.

  ## Parameters

  - `mcp_server` - MCP server process
  - `orchestrator_agent` - ValidationOrchestrator process for handling requests

  ## Examples

      :ok = ValidationOrchestratorMCPTools.register_tools(mcp_server, orchestrator_agent)
  """
  @spec register_tools(pid(), pid()) :: :ok | {:error, term()}
  def register_tools(mcp_server, orchestrator_agent) do
    tools = [
      orchestrate_validation_tool(),
      get_session_tool(),
      cancel_session_tool(),
      retry_failed_tool(),
      get_metrics_tool(),
      update_workflow_tool(),
      list_workflows_tool()
    ]

    Enum.each(tools, fn tool ->
      case register_tool(mcp_server, tool, orchestrator_agent) do
        :ok ->
          Logger.info("Registered validation orchestration MCP tool: #{tool.name}")

        {:error, reason} ->
          Logger.error("Failed to register tool #{tool.name}: #{inspect(reason)}")
      end
    end)

    :ok
  end

  ## Tool Definitions

  defp orchestrate_validation_tool do
    %{
      name: "validation.orchestrate",
      description:
        "Orchestrate comprehensive tri-modal validation workflow across Prolog, Lean 4, and Nabla agents",
      input_schema: %{
        type: "object",
        properties: %{
          investigation_id: %{
            type: "string",
            description: "Investigation ID for validation context"
          },
          validation_type: %{
            type: "string",
            description: "Type of validation to perform",
            enum: [
              "logical_consistency",
              "formal_proof",
              "epistemic_analysis",
              "comprehensive",
              "custom"
            ],
            default: "comprehensive"
          },
          findings: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                type: %{
                  type: "string",
                  description: "Finding type (person, transaction, connection, etc.)"
                },
                name: %{type: "string", description: "Finding identifier or name"},
                evidence: %{
                  type: "array",
                  items: %{type: "string"},
                  description: "List of evidence sources"
                },
                confidence: %{
                  type: "number",
                  minimum: 0.0,
                  maximum: 1.0,
                  description: "Initial confidence score"
                },
                attributes: %{type: "object", description: "Additional finding attributes"}
              },
              required: ["type"]
            },
            description: "Investigation findings to validate"
          },
          validation_requirements: %{
            type: "object",
            properties: %{
              prolog_validation: %{
                type: "boolean",
                description: "Enable Prolog logical validation",
                default: true
              },
              lean4_proofs: %{
                type: "boolean",
                description: "Enable Lean 4 formal proofs",
                default: true
              },
              nabla_confidence: %{
                type: "boolean",
                description: "Enable Nabla confidence scoring",
                default: true
              },
              min_confidence: %{
                type: "number",
                minimum: 0.0,
                maximum: 1.0,
                description: "Minimum required confidence",
                default: 0.8
              },
              execution_strategy: %{
                type: "string",
                enum: ["parallel", "sequential", "adaptive"],
                description: "Execution strategy",
                default: "parallel"
              },
              timeout_ms: %{
                type: "integer",
                minimum: 30_000,
                maximum: 3_600_000,
                description: "Validation timeout in milliseconds",
                default: 900_000
              },
              consciousness_level: %{
                type: "string",
                enum: [
                  "l1_reaction",
                  "l2_pattern",
                  "l3_prediction",
                  "l4_reflection",
                  "l5_meta_reflection",
                  "l6_abstraction",
                  "l7_transposition",
                  "l8_epistemic_resonance",
                  "l9_self_recursive",
                  "l10_trans_ontological",
                  "l11_annihilation",
                  "l12_singularity"
                ],
                default: "l6_abstraction"
              }
            },
            description: "Validation requirements and configuration"
          },
          priority: %{
            type: "integer",
            description: "Validation priority (1-10, higher is more urgent)",
            minimum: 1,
            maximum: 10,
            default: 5
          }
        },
        required: ["investigation_id", "findings"]
      },
      handler: &handle_orchestrate_validation/2
    }
  end

  defp get_session_tool do
    %{
      name: "validation.get_session",
      description: "Retrieve validation session status, progress, and results",
      input_schema: %{
        type: "object",
        properties: %{
          session_id: %{
            type: "string",
            description: "Validation session ID to retrieve"
          },
          include_results: %{
            type: "boolean",
            description: "Include detailed validation results",
            default: true
          },
          include_metrics: %{
            type: "boolean",
            description: "Include performance metrics",
            default: false
          }
        },
        required: ["session_id"]
      },
      handler: &handle_get_session/2
    }
  end

  defp cancel_session_tool do
    %{
      name: "validation.cancel_session",
      description: "Cancel a running validation session and cleanup resources",
      input_schema: %{
        type: "object",
        properties: %{
          session_id: %{
            type: "string",
            description: "Validation session ID to cancel"
          },
          reason: %{
            type: "string",
            description: "Reason for cancellation",
            default: "user_requested"
          },
          force: %{
            type: "boolean",
            description: "Force cancellation even if agents are busy",
            default: false
          }
        },
        required: ["session_id"]
      },
      handler: &handle_cancel_session/2
    }
  end

  defp retry_failed_tool do
    %{
      name: "validation.retry_failed",
      description: "Retry failed validation tasks within a session",
      input_schema: %{
        type: "object",
        properties: %{
          session_id: %{
            type: "string",
            description: "Validation session ID containing failed tasks"
          },
          failed_agent_types: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["prolog", "lean4", "nabla"]
            },
            description: "Specific agent types to retry (empty = retry all failed)",
            default: []
          },
          retry_strategy: %{
            type: "string",
            description: "Retry strategy to use",
            enum: ["immediate", "backoff", "alternative_agent"],
            default: "backoff"
          },
          max_retries: %{
            type: "integer",
            description: "Maximum number of retry attempts",
            minimum: 1,
            maximum: 5,
            default: 3
          }
        },
        required: ["session_id"]
      },
      handler: &handle_retry_failed/2
    }
  end

  defp get_metrics_tool do
    %{
      name: "validation.get_metrics",
      description: "Get validation orchestration performance metrics and statistics",
      input_schema: %{
        type: "object",
        properties: %{
          metrics_type: %{
            type: "string",
            description: "Type of metrics to retrieve",
            enum: ["comprehensive", "performance", "agent_health", "workflow_stats"],
            default: "comprehensive"
          },
          time_range: %{
            type: "string",
            description: "Time range for metrics",
            enum: ["1h", "24h", "7d", "30d", "all"],
            default: "24h"
          },
          include_agent_breakdown: %{
            type: "boolean",
            description: "Include per-agent performance breakdown",
            default: true
          }
        },
        required: []
      },
      handler: &handle_get_metrics/2
    }
  end

  defp update_workflow_tool do
    %{
      name: "validation.update_workflow",
      description: "Update or create validation workflow definitions",
      input_schema: %{
        type: "object",
        properties: %{
          workflow_name: %{
            type: "string",
            description: "Name of the workflow to update or create"
          },
          workflow_definition: %{
            type: "object",
            properties: %{
              name: %{type: "string", description: "Workflow display name"},
              description: %{type: "string", description: "Workflow description"},
              execution_strategy: %{
                type: "string",
                enum: ["parallel", "sequential", "adaptive"],
                description: "Execution strategy"
              },
              steps: %{
                type: "array",
                items: %{
                  type: "object",
                  properties: %{
                    agent: %{
                      type: "string",
                      enum: ["prolog", "lean4", "nabla"],
                      description: "Agent type"
                    },
                    task_type: %{type: "string", description: "Task type for the agent"},
                    priority: %{
                      type: "string",
                      enum: ["low", "normal", "high", "critical"],
                      description: "Task priority"
                    },
                    required: %{type: "boolean", description: "Whether this step is required"},
                    timeout_ms: %{type: "integer", description: "Step-specific timeout"}
                  },
                  required: ["agent", "task_type", "priority", "required"]
                },
                description: "Workflow steps definition"
              },
              timeout_ms: %{type: "integer", description: "Overall workflow timeout"},
              min_confidence: %{
                type: "number",
                minimum: 0.0,
                maximum: 1.0,
                description: "Minimum confidence threshold"
              }
            },
            required: ["name", "description", "execution_strategy", "steps"]
          }
        },
        required: ["workflow_name", "workflow_definition"]
      },
      handler: &handle_update_workflow/2
    }
  end

  defp list_workflows_tool do
    %{
      name: "validation.list_workflows",
      description: "List available validation workflows and their configurations",
      input_schema: %{
        type: "object",
        properties: %{
          include_details: %{
            type: "boolean",
            description: "Include detailed workflow configurations",
            default: false
          },
          filter_by_consciousness: %{
            type: "string",
            description: "Filter workflows by consciousness level",
            enum: [
              "l1_reaction",
              "l2_pattern",
              "l3_prediction",
              "l4_reflection",
              "l5_meta_reflection",
              "l6_abstraction",
              "l7_transposition",
              "l8_epistemic_resonance",
              "l9_self_recursive",
              "l10_trans_ontological",
              "l11_annihilation",
              "l12_singularity"
            ]
          }
        },
        required: []
      },
      handler: &handle_list_workflows/2
    }
  end

  ## Tool Handlers

  defp handle_orchestrate_validation(params, orchestrator_agent) do
    investigation_id = Map.get(params, "investigation_id")
    validation_type = Map.get(params, "validation_type", "comprehensive")
    findings = Map.get(params, "findings", [])
    validation_requirements = Map.get(params, "validation_requirements", %{})
    priority = Map.get(params, "priority", 5)

    task = %{
      type: "orchestrate_validation",
      investigation_id: investigation_id,
      validation_type: validation_type,
      findings: findings,
      validation_requirements: validation_requirements,
      priority: priority
    }

    timeout = Map.get(validation_requirements, "timeout_ms", 900_000)

    case GenServer.call(orchestrator_agent, {:execute_task, task}, timeout + 10_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           investigation_id: result.investigation_id,
           session_id: result.session_id,
           validation_type: result.validation_type,
           workflow_name: result.workflow_name,
           overall_status: result.overall_status,
           combined_confidence: result.combined_confidence,
           validation_summary: result.validation_summary,
           agent_results: result.agent_results,
           execution_time_ms: result.execution_time_ms,
           findings_validated: result.findings_validated,
           orchestrated_at: result.orchestrated_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Validation orchestration failed",
           investigation_id: investigation_id
         }}
    end
  end

  defp handle_get_session(params, orchestrator_agent) do
    session_id = Map.get(params, "session_id")
    include_results = Map.get(params, "include_results", true)
    include_metrics = Map.get(params, "include_metrics", false)

    task = %{
      type: "get_session_status",
      session_id: session_id,
      include_results: include_results,
      include_metrics: include_metrics
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 30_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           session_id: result.session_id,
           status: result.status,
           progress: result.progress,
           active_validations: result.active_validations,
           completed_validations: result.completed_validations,
           failed_validations: result.failed_validations,
           estimated_completion: result.estimated_completion,
           retrieved_at: result.retrieved_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to retrieve session status",
           session_id: session_id
         }}
    end
  end

  defp handle_cancel_session(params, orchestrator_agent) do
    session_id = Map.get(params, "session_id")
    reason = Map.get(params, "reason", "user_requested")
    force = Map.get(params, "force", false)

    task = %{
      type: "cancel_session",
      session_id: session_id,
      reason: reason,
      force: force
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 30_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           session_id: result.session_id,
           status: result.status,
           reason: result.reason,
           cancelled_at: result.cancelled_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to cancel session",
           session_id: session_id
         }}
    end
  end

  defp handle_retry_failed(params, orchestrator_agent) do
    session_id = Map.get(params, "session_id")
    failed_agent_types = Map.get(params, "failed_agent_types", [])
    retry_strategy = Map.get(params, "retry_strategy", "backoff")
    max_retries = Map.get(params, "max_retries", 3)

    task = %{
      type: "retry_failed_validation",
      session_id: session_id,
      failed_agent_types: failed_agent_types,
      retry_strategy: retry_strategy,
      max_retries: max_retries
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 60_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           session_id: result.session_id,
           retried_agents: result.retried_agents,
           retry_results: result.retry_results,
           updated_aggregation: result.updated_aggregation,
           retried_at: result.retried_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to retry validation",
           session_id: session_id
         }}
    end
  end

  defp handle_get_metrics(params, orchestrator_agent) do
    metrics_type = Map.get(params, "metrics_type", "comprehensive")
    time_range = Map.get(params, "time_range", "24h")
    include_agent_breakdown = Map.get(params, "include_agent_breakdown", true)

    task = %{
      type: "get_orchestration_metrics",
      metrics_type: metrics_type,
      time_range: time_range,
      include_agent_breakdown: include_agent_breakdown
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 30_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           metrics_type: metrics_type,
           time_range: time_range,
           metrics: result
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to retrieve metrics"
         }}
    end
  end

  defp handle_update_workflow(params, orchestrator_agent) do
    workflow_name = Map.get(params, "workflow_name")
    workflow_definition = Map.get(params, "workflow_definition")

    task = %{
      type: "update_workflow_definition",
      workflow_name: workflow_name,
      workflow_definition: workflow_definition
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 30_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           workflow_name: result.workflow_name,
           status: result.status,
           validation_steps: result.validation_steps,
           updated_at: result.updated_at
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to update workflow",
           workflow_name: workflow_name
         }}
    end
  end

  defp handle_list_workflows(params, orchestrator_agent) do
    include_details = Map.get(params, "include_details", false)
    filter_by_consciousness = Map.get(params, "filter_by_consciousness")

    task = %{
      type: "list_workflows",
      include_details: include_details,
      filter_by_consciousness: filter_by_consciousness
    }

    case GenServer.call(orchestrator_agent, {:execute_task, task}, 30_000) do
      {:ok, result} ->
        {:ok,
         %{
           success: true,
           workflows: result.workflows,
           total_count: result.total_count,
           filter_applied: result.filter_applied
         }}

      {:error, reason} ->
        {:error,
         %{
           success: false,
           error: inspect(reason),
           message: "Failed to list workflows"
         }}
    end
  end

  ## Private Helper Functions

  defp register_tool(mcp_server, tool, orchestrator_agent) do
    # Register tool with MCP server
    # This would integrate with the actual MCP server implementation
    case GenServer.call(
           mcp_server,
           {:register_tool, tool.name, tool.description, tool.input_schema},
           5_000
         ) do
      :ok ->
        # Register handler
        GenServer.call(
          mcp_server,
          {:register_handler, tool.name,
           fn params ->
             tool.handler.(params, orchestrator_agent)
           end},
          5_000
        )

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("Failed to register MCP tool #{tool.name}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Validates MCP tool input parameters against the schema.
  """
  @spec validate_params(String.t(), map()) :: :ok | {:error, term()}
  def validate_params(tool_name, params) do
    case get_tool_schema(tool_name) do
      {:ok, schema} ->
        validate_against_schema(params, schema)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_tool_schema("validation.orchestrate"),
    do: {:ok, orchestrate_validation_tool().input_schema}

  defp get_tool_schema("validation.get_session"), do: {:ok, get_session_tool().input_schema}
  defp get_tool_schema("validation.cancel_session"), do: {:ok, cancel_session_tool().input_schema}
  defp get_tool_schema("validation.retry_failed"), do: {:ok, retry_failed_tool().input_schema}
  defp get_tool_schema("validation.get_metrics"), do: {:ok, get_metrics_tool().input_schema}

  defp get_tool_schema("validation.update_workflow"),
    do: {:ok, update_workflow_tool().input_schema}

  defp get_tool_schema("validation.list_workflows"), do: {:ok, list_workflows_tool().input_schema}
  defp get_tool_schema(_), do: {:error, :unknown_tool}

  defp validate_against_schema(params, schema) do
    required_fields = Map.get(schema, :required, [])

    # Check required fields
    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(params, field)
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:missing_required_fields, missing_fields}}
    end
  end

  @doc """
  Example usage patterns for validation orchestration MCP tools.
  """
  def example_usage, do: :ok

  @doc """
  Advanced orchestration scenarios for complex validation workflows.
  """
  def advanced_usage_examples, do: :ok

  @doc """
  Integration patterns for validation orchestration with Due Diligence investigations.
  """
  def integration_patterns, do: :ok
end
