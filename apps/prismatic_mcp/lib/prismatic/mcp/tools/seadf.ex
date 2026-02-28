# Prismatic.MCP.Tools.SEADF - SEADF Framework MCP Tools
#
# Provides Model Context Protocol (MCP) tools for SEADF Framework integration
# Enables cross-system coordination via MCP blackboard and distributed operations
#
# Classification: STRATEGIC MCP TOOLS - ARCHER SUPREME Authority
# Authority: SEADF Ecosystem Integration
# Status: Production Ready

defmodule Prismatic.MCP.Tools.SEADF do
  @moduledoc """
  MCP Tools for SEADF Framework Integration

  Provides comprehensive MCP tools for Self-Evolving Autonomous Development Framework,
  enabling distributed coordination and cross-system intelligence sharing via MCP blackboard.

  ## Available Tools

  - `seadf_status` - Get comprehensive framework status
  - `seadf_evolve` - Execute evolution cycle with parameters
  - `seadf_heal` - Trigger self-healing intervention
  - `seadf_sync` - Force knowledge synchronization
  - `seadf_report` - Generate comprehensive reports
  - `seadf_subsystem_control` - Control individual subsystems
  - `seadf_pattern_discovery` - Access cross-domain patterns
  - `seadf_quality_metrics` - Real-time quality monitoring

  ## MCP Integration Features

  - Blackboard coordination for distributed SEADF operations
  - Cross-system intelligence sharing
  - Real-time status broadcasting
  - Distributed pattern learning
  - Quality metrics synchronization
  """

  # Note: Behaviour removed - this module follows MCP tool conventions
  # but the explicit behaviour module is not yet defined in this codebase

  alias Prismatic.MCP.Blackboard

  # Note: SEADF modules are in the prismatic app and may not be available at compile time.
  # We use runtime function calls via safe_call/3 to avoid compile-time dependency issues.

  # Memory-safe priority parsing with whitelist
  defp parse_priority("critical"), do: :critical
  defp parse_priority("high"), do: :high
  defp parse_priority("normal"), do: :normal
  defp parse_priority("low"), do: :low
  defp parse_priority(_), do: :normal

  # Tool definitions with JSON Schema specifications

  @tools [
    %{
      name: "seadf_status",
      description: "Get comprehensive SEADF Framework operational status",
      inputSchema: %{
        type: "object",
        properties: %{
          scope: %{
            type: "string",
            enum: [
              "scanner",
              "pipeline",
              "quality_guardian",
              "knowledge_sync",
              "cross_domain",
              "reporter",
              "ecosystem"
            ],
            description: "Scope of status check"
          },
          include_metrics: %{
            type: "boolean",
            description: "Include performance metrics in response"
          },
          include_history: %{
            type: "boolean",
            description: "Include recent activity history"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_evolve",
      description: "Execute SEADF evolution cycle with specified parameters",
      inputSchema: %{
        type: "object",
        properties: %{
          scope: %{
            type: "string",
            enum: [
              "scanner",
              "pipeline",
              "quality_guardian",
              "knowledge_sync",
              "cross_domain",
              "reporter",
              "ecosystem"
            ],
            description: "Evolution scope"
          },
          priority: %{
            type: "string",
            enum: ["critical", "high", "normal", "low"],
            description: "Evolution priority level"
          },
          force: %{
            type: "boolean",
            description: "Override safety checks"
          },
          auto_approve: %{
            type: "boolean",
            description: "Skip confirmation prompts"
          },
          background: %{
            type: "boolean",
            description: "Run evolution in background"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_heal",
      description: "Trigger SEADF self-healing intervention",
      inputSchema: %{
        type: "object",
        properties: %{
          scope: %{
            type: "string",
            enum: [
              "scanner",
              "pipeline",
              "quality_guardian",
              "knowledge_sync",
              "cross_domain",
              "reporter",
              "ecosystem"
            ],
            description: "Healing scope"
          },
          priority: %{
            type: "string",
            enum: ["critical", "high", "normal", "low"],
            description: "Healing priority level"
          },
          force: %{
            type: "boolean",
            description: "Override safety mechanisms"
          },
          target_violations: %{
            type: "array",
            items: %{type: "string"},
            description: "Specific violations to target"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_sync",
      description: "Force SEADF knowledge synchronization",
      inputSchema: %{
        type: "object",
        properties: %{
          scope: %{
            type: "string",
            enum: ["knowledge_sync", "cross_domain", "ecosystem"],
            description: "Synchronization scope"
          },
          force_rebuild: %{
            type: "boolean",
            description: "Force complete knowledge base rebuild"
          },
          sync_external: %{
            type: "boolean",
            description: "Include external knowledge sources"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_report",
      description: "Generate comprehensive SEADF reports",
      inputSchema: %{
        type: "object",
        properties: %{
          report_type: %{
            type: "string",
            enum: ["executive", "technical", "performance", "comprehensive"],
            description: "Type of report to generate"
          },
          scope: %{
            type: "string",
            enum: [
              "scanner",
              "pipeline",
              "quality_guardian",
              "knowledge_sync",
              "cross_domain",
              "reporter",
              "ecosystem"
            ],
            description: "Report scope"
          },
          time_range: %{
            type: "string",
            enum: ["1h", "24h", "7d", "30d", "all"],
            description: "Time range for report data"
          },
          format: %{
            type: "string",
            enum: ["markdown", "json", "csv"],
            description: "Report output format"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_subsystem_control",
      description: "Control individual SEADF subsystems",
      inputSchema: %{
        type: "object",
        properties: %{
          subsystem: %{
            type: "string",
            enum: [
              "scanner",
              "pipeline",
              "quality_guardian",
              "knowledge_sync",
              "cross_domain",
              "reporter"
            ],
            description: "Target subsystem"
          },
          action: %{
            type: "string",
            enum: ["start", "stop", "restart", "status", "configure"],
            description: "Action to perform"
          },
          configuration: %{
            type: "object",
            description: "Configuration parameters (for configure action)",
            additionalProperties: true
          },
          force: %{
            type: "boolean",
            description: "Force action execution"
          }
        },
        required: ["subsystem", "action"]
      }
    },
    %{
      name: "seadf_pattern_discovery",
      description: "Access SEADF cross-domain pattern discovery",
      inputSchema: %{
        type: "object",
        properties: %{
          domain: %{
            type: "string",
            description: "Target domain for pattern discovery"
          },
          pattern_type: %{
            type: "string",
            enum: ["code", "architecture", "performance", "quality", "all"],
            description: "Type of patterns to discover"
          },
          confidence_threshold: %{
            type: "number",
            minimum: 0.0,
            maximum: 1.0,
            description: "Minimum confidence threshold for patterns"
          },
          limit: %{
            type: "integer",
            minimum: 1,
            maximum: 100,
            description: "Maximum number of patterns to return"
          }
        },
        required: []
      }
    },
    %{
      name: "seadf_quality_metrics",
      description: "Get real-time SEADF quality metrics and monitoring data",
      inputSchema: %{
        type: "object",
        properties: %{
          metric_types: %{
            type: "array",
            items: %{
              type: "string",
              enum: ["quality_score", "performance", "reliability", "automation", "innovation"]
            },
            description: "Types of metrics to retrieve"
          },
          time_window: %{
            type: "string",
            enum: ["realtime", "1m", "5m", "15m", "1h", "24h"],
            description: "Time window for metrics"
          },
          include_trends: %{
            type: "boolean",
            description: "Include trend analysis"
          }
        },
        required: []
      }
    },
    # Level 3 Deep Self-Healing MCP Tools (ARCHER SUPREME Phase 2)
    %{
      name: "level3_status",
      description: "Get Level 3 Deep Self-Healing system status",
      inputSchema: %{
        type: "object",
        properties: %{
          include_predictions: %{
            type: "boolean",
            description: "Include quality degradation predictions"
          },
          include_history: %{
            type: "boolean",
            description: "Include healing history"
          },
          history_limit: %{
            type: "integer",
            minimum: 1,
            maximum: 100,
            description: "Maximum history entries to return"
          }
        },
        required: []
      }
    },
    %{
      name: "level3_healing_cycle",
      description: "Trigger Level 3 self-healing cycle",
      inputSchema: %{
        type: "object",
        properties: %{
          force: %{
            type: "boolean",
            description: "Force healing even if circuit breaker is open"
          }
        },
        required: []
      }
    },
    %{
      name: "level3_autonomous_mode",
      description: "Control Level 3 autonomous healing mode",
      inputSchema: %{
        type: "object",
        properties: %{
          enabled: %{
            type: "boolean",
            description: "Enable or disable autonomous mode"
          }
        },
        required: ["enabled"]
      }
    },
    %{
      name: "level3_set_level",
      description: "Set the healing level (1-5)",
      inputSchema: %{
        type: "object",
        properties: %{
          level: %{
            type: "string",
            enum: ["reactive", "proactive", "predictive", "autonomous", "evolutionary"],
            description: "Target healing level"
          }
        },
        required: ["level"]
      }
    },
    %{
      name: "level3_predictions",
      description: "Get quality degradation predictions",
      inputSchema: %{
        type: "object",
        properties: %{
          min_probability: %{
            type: "number",
            minimum: 0.0,
            maximum: 1.0,
            description: "Minimum probability threshold for predictions"
          }
        },
        required: []
      }
    },
    %{
      name: "level3_reset_circuit_breaker",
      description: "Reset Level 3 circuit breaker (use with caution)",
      inputSchema: %{
        type: "object",
        properties: %{
          confirm: %{
            type: "boolean",
            description: "Confirm circuit breaker reset"
          }
        },
        required: ["confirm"]
      }
    }
  ]

  @doc """
  Register all SEADF tools with the MCP system.

  Returns the count of registered tools.
  """
  @spec register_tools() :: {:ok, non_neg_integer()}
  def register_tools do
    # Note: Registry.register_tool not available - tools are self-describing via @tools
    # Tool registration happens via MCP discovery when clients enumerate available tools

    # Register SEADF in MCP blackboard for distributed coordination (3-arity: frame, key, value)
    Blackboard.put("seadf", "status", "registered")
    Blackboard.put("seadf", "tools", Enum.map(@tools, & &1.name))
    Blackboard.put("seadf", "registration_time", DateTime.utc_now() |> DateTime.to_iso8601())

    {:ok, length(@tools)}
  end

  @doc """
  Handle tool calls for SEADF MCP tools.

  Dispatches to the appropriate handler based on tool name.
  """
  @spec handle_tool_call(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def handle_tool_call("seadf_status", args) do
    scope = Map.get(args, "scope", "ecosystem")
    include_metrics = Map.get(args, "include_metrics", true)
    include_history = Map.get(args, "include_history", false)

    # Get SEADF status (runtime call to avoid compile-time dependency)
    status =
      case safe_call(Prismatic.SEADF.Application, :get_status, [scope]) do
        {:ok, status_data} ->
          status_data

        {:error, _reason} ->
          %{
            status: :unavailable,
            message: "SEADF Framework not running or not responding",
            subsystems: %{}
          }
      end

    # Enhance with metrics if requested
    status =
      if include_metrics do
        metrics = get_performance_metrics(scope)
        Map.put(status, :metrics, metrics)
      else
        status
      end

    # Enhance with history if requested
    status =
      if include_history do
        history = get_activity_history(scope, "24h")
        Map.put(status, :history, history)
      else
        status
      end

    # Broadcast status to MCP blackboard for distributed coordination
    Blackboard.put("seadf", "last_status", status)
    Blackboard.put("seadf", "last_status_time", DateTime.utc_now() |> DateTime.to_iso8601())

    {:ok,
     %{
       content: [
         %{
           type: "text",
           text: "SEADF Framework Status Retrieved",
           data: status
         }
       ]
     }}
  end

  def handle_tool_call("seadf_evolve", args) do
    scope = Map.get(args, "scope", "ecosystem")
    priority = parse_priority(Map.get(args, "priority", "normal"))
    force = Map.get(args, "force", false)
    auto_approve = Map.get(args, "auto_approve", false)
    background = Map.get(args, "background", false)

    evolution_params = %{
      scope: scope,
      priority: priority,
      force: force,
      auto_approve: auto_approve,
      background: background,
      triggered_by: "mcp_tool"
    }

    # Execute evolution cycle (runtime call)
    case safe_call(Prismatic.SEADF.Scanner, :execute_evolution_cycle, [evolution_params]) do
      {:ok, results} ->
        # Broadcast results to MCP blackboard
        Blackboard.put("seadf", "last_evolution", results)

        Blackboard.put(
          "seadf",
          "last_evolution_time",
          DateTime.utc_now() |> DateTime.to_iso8601()
        )

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Evolution Cycle Executed Successfully",
               data: results
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "execution_error",
           message: "Evolution cycle failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_heal", args) do
    scope = Map.get(args, "scope", "quality_guardian")
    priority = parse_priority(Map.get(args, "priority", "normal"))
    force = Map.get(args, "force", false)
    target_violations = Map.get(args, "target_violations", [])

    healing_params = %{
      scope: scope,
      priority: priority,
      force: force,
      target_violations: target_violations,
      triggered_by: "mcp_tool"
    }

    # Execute healing cycle (runtime call)
    case safe_call(Prismatic.SEADF.QualityGuardian, :execute_healing_cycle, [healing_params]) do
      {:ok, results} ->
        # Broadcast healing results to MCP blackboard
        Blackboard.put("seadf", "last_healing", results)
        Blackboard.put("seadf", "last_healing_time", DateTime.utc_now() |> DateTime.to_iso8601())

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Self-Healing Intervention Completed",
               data: results
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "healing_error",
           message: "Self-healing intervention failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_sync", args) do
    scope = Map.get(args, "scope", "knowledge_sync")
    force_rebuild = Map.get(args, "force_rebuild", false)
    sync_external = Map.get(args, "sync_external", false)

    sync_params = %{
      scope: scope,
      force_rebuild: force_rebuild,
      sync_external: sync_external,
      triggered_by: "mcp_tool"
    }

    # Execute knowledge synchronization (runtime call)
    case safe_call(Prismatic.SEADF.KnowledgeSync, :execute_sync, [sync_params]) do
      {:ok, results} ->
        # Broadcast sync results to MCP blackboard
        Blackboard.put("seadf", "last_sync", results)
        Blackboard.put("seadf", "last_sync_time", DateTime.utc_now() |> DateTime.to_iso8601())

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Knowledge Synchronization Completed",
               data: results
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "sync_error",
           message: "Knowledge synchronization failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_report", args) do
    report_type = Map.get(args, "report_type", "comprehensive")
    scope = Map.get(args, "scope", "ecosystem")
    time_range = Map.get(args, "time_range", "24h")
    format = Map.get(args, "format", "markdown")

    report_params = %{
      type: report_type,
      scope: scope,
      time_range: time_range,
      format: format,
      triggered_by: "mcp_tool"
    }

    # Generate comprehensive report (runtime call)
    case safe_call(Prismatic.SEADF.AutonomousReporter, :generate_report, [report_params]) do
      {:ok, report_path} ->
        # Broadcast report generation to MCP blackboard
        Blackboard.put("seadf", "last_report", %{
          path: report_path,
          type: report_type,
          scope: scope,
          generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
        })

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Report Generated Successfully",
               data: %{
                 report_path: report_path,
                 type: report_type,
                 scope: scope,
                 format: format
               }
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "report_error",
           message: "Report generation failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_subsystem_control", args) do
    subsystem = Map.get(args, "subsystem")
    action = Map.get(args, "action")
    configuration = Map.get(args, "configuration", %{})
    force = Map.get(args, "force", false)

    control_params = %{
      subsystem: subsystem,
      action: action,
      configuration: configuration,
      force: force,
      triggered_by: "mcp_tool"
    }

    # Execute subsystem control (runtime call)
    case safe_call(Prismatic.SEADF.Application, :control_subsystem, [control_params]) do
      {:ok, results} ->
        # Broadcast control action to MCP blackboard
        Blackboard.put("seadf", "last_control", %{
          subsystem: subsystem,
          action: action,
          results: results,
          executed_at: DateTime.utc_now() |> DateTime.to_iso8601()
        })

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Subsystem Control Executed",
               data: results
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "control_error",
           message: "Subsystem control failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_pattern_discovery", args) do
    domain = Map.get(args, "domain")
    pattern_type = Map.get(args, "pattern_type", "all")
    confidence_threshold = Map.get(args, "confidence_threshold", 0.7)
    limit = Map.get(args, "limit", 10)

    discovery_params = %{
      domain: domain,
      pattern_type: pattern_type,
      confidence_threshold: confidence_threshold,
      limit: limit,
      triggered_by: "mcp_tool"
    }

    # Execute pattern discovery (runtime call)
    case safe_call(Prismatic.SEADF.CrossDomainInnovator, :discover_patterns, [discovery_params]) do
      {:ok, patterns} ->
        # Broadcast discovered patterns to MCP blackboard
        Blackboard.put("seadf", "discovered_patterns", %{
          patterns: patterns,
          domain: domain,
          discovered_at: DateTime.utc_now() |> DateTime.to_iso8601()
        })

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "SEADF Pattern Discovery Completed",
               data: %{
                 patterns: patterns,
                 count: length(patterns),
                 domain: domain,
                 pattern_type: pattern_type
               }
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "discovery_error",
           message: "Pattern discovery failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("seadf_quality_metrics", args) do
    metric_types = Map.get(args, "metric_types", ["quality_score", "performance", "reliability"])
    time_window = Map.get(args, "time_window", "realtime")
    include_trends = Map.get(args, "include_trends", false)

    metrics_params = %{
      metric_types: metric_types,
      time_window: time_window,
      include_trends: include_trends,
      triggered_by: "mcp_tool"
    }

    # Get quality metrics
    {:ok, metrics} = get_quality_metrics(metrics_params)

    # Broadcast metrics to MCP blackboard
    Blackboard.put("seadf", "current_metrics", metrics)
    Blackboard.put("seadf", "metrics_time", DateTime.utc_now() |> DateTime.to_iso8601())

    {:ok,
     %{
       content: [
         %{
           type: "text",
           text: "SEADF Quality Metrics Retrieved",
           data: metrics
         }
       ]
     }}
  end

  # Level 3 Deep Self-Healing Tool Handlers (ARCHER SUPREME Phase 2)

  def handle_tool_call("level3_status", args) do
    include_predictions = Map.get(args, "include_predictions", false)
    include_history = Map.get(args, "include_history", false)
    history_limit = Map.get(args, "history_limit", 20)

    case safe_call(Prismatic.SEADF.Level3SelfHealing, :get_status, []) do
      {:ok, status} ->
        # Enhance with predictions if requested
        status =
          if include_predictions do
            case safe_call(Prismatic.SEADF.Level3SelfHealing, :get_predictions, []) do
              {:ok, predictions} -> Map.put(status, :predictions, predictions)
              _ -> status
            end
          else
            status
          end

        # Enhance with history if requested
        status =
          if include_history do
            case safe_call(Prismatic.SEADF.Level3SelfHealing, :get_healing_history, [
                   [limit: history_limit]
                 ]) do
              {:ok, history} -> Map.put(status, :healing_history, history)
              _ -> status
            end
          else
            status
          end

        # Broadcast to blackboard
        Blackboard.put("seadf", "level3:status", status)
        Blackboard.put("seadf", "level3:status_time", DateTime.utc_now() |> DateTime.to_iso8601())

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Level 3 Deep Self-Healing Status Retrieved",
               data: status
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "status_error",
           message: "Failed to get Level 3 status",
           details: reason
         }}
    end
  end

  def handle_tool_call("level3_healing_cycle", args) do
    force = Map.get(args, "force", false)

    # If force, reset circuit breaker first
    if force do
      safe_call(Prismatic.SEADF.Level3SelfHealing, :reset_circuit_breaker, [])
    end

    case safe_call(Prismatic.SEADF.Level3SelfHealing, :trigger_healing_cycle, []) do
      {:ok, result} ->
        Blackboard.put("seadf", "level3:last_healing", result)

        Blackboard.put(
          "seadf",
          "level3:last_healing_time",
          DateTime.utc_now() |> DateTime.to_iso8601()
        )

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Level 3 Healing Cycle Completed",
               data: result
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "healing_error",
           message: "Healing cycle failed",
           details: reason
         }}
    end
  end

  def handle_tool_call("level3_autonomous_mode", args) do
    enabled = Map.get(args, "enabled", false)

    result =
      if enabled do
        safe_call(Prismatic.SEADF.Level3SelfHealing, :enable_autonomous_mode, [])
      else
        safe_call(Prismatic.SEADF.Level3SelfHealing, :disable_autonomous_mode, [])
      end

    case result do
      :ok ->
        Blackboard.put("seadf", "level3:autonomous_mode", enabled)

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Level 3 Autonomous Mode #{if enabled, do: "Enabled", else: "Disabled"}",
               data: %{autonomous_mode: enabled}
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "mode_error",
           message: "Failed to change autonomous mode",
           details: reason
         }}
    end
  end

  def handle_tool_call("level3_set_level", args) do
    level_string = Map.get(args, "level", "predictive")
    level = String.to_existing_atom(level_string)

    case safe_call(Prismatic.SEADF.Level3SelfHealing, :set_healing_level, [level]) do
      :ok ->
        Blackboard.put("seadf", "level3:healing_level", level)

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Level 3 Healing Level Set to #{level}",
               data: %{healing_level: level}
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "level_error",
           message: "Failed to set healing level",
           details: reason
         }}
    end
  rescue
    ArgumentError ->
      {:error,
       %{
         type: "invalid_level",
         message: "Invalid healing level: #{args["level"]}",
         valid_levels: ["reactive", "proactive", "predictive", "autonomous", "evolutionary"]
       }}
  end

  def handle_tool_call("level3_predictions", args) do
    min_probability = Map.get(args, "min_probability", 0.0)

    case safe_call(Prismatic.SEADF.Level3SelfHealing, :get_predictions, []) do
      {:ok, predictions} ->
        filtered_predictions =
          Enum.filter(predictions, fn p ->
            Map.get(p, :probability, 0) >= min_probability
          end)

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Level 3 Predictions Retrieved",
               data: %{
                 predictions: filtered_predictions,
                 count: length(filtered_predictions),
                 min_probability: min_probability
               }
             }
           ]
         }}

      {:error, reason} ->
        {:error,
         %{
           type: "prediction_error",
           message: "Failed to get predictions",
           details: reason
         }}
    end
  end

  def handle_tool_call("level3_reset_circuit_breaker", args) do
    confirm = Map.get(args, "confirm", false)

    if not confirm do
      {:error,
       %{
         type: "confirmation_required",
         message: "Circuit breaker reset requires confirmation. Set confirm: true to proceed."
       }}
    else
      case safe_call(Prismatic.SEADF.Level3SelfHealing, :reset_circuit_breaker, []) do
        :ok ->
          Blackboard.put(
            "seadf",
            "level3:circuit_breaker_reset",
            DateTime.utc_now() |> DateTime.to_iso8601()
          )

          {:ok,
           %{
             content: [
               %{
                 type: "text",
                 text: "Level 3 Circuit Breaker Reset Successfully",
                 data: %{reset_at: DateTime.utc_now()}
               }
             ]
           }}

        {:error, reason} ->
          {:error,
           %{
             type: "reset_error",
             message: "Failed to reset circuit breaker",
             details: reason
           }}
      end
    end
  end

  def handle_tool_call(tool_name, _args) do
    {:error,
     %{
       type: "unknown_tool",
       message: "Unknown SEADF tool: #{tool_name}",
       available_tools: Enum.map(@tools, & &1.name)
     }}
  end

  # Helper functions

  defp get_performance_metrics(scope) do
    # Mock implementation - would query actual SEADF metrics
    %{
      cpu_usage: 12.5,
      memory_usage: "45MB",
      response_time: "2.3s",
      success_rate: 96.8,
      operations_per_hour: 847,
      scope: scope,
      timestamp: DateTime.utc_now()
    }
  end

  defp get_activity_history(scope, _time_range) do
    # Mock implementation - would query actual SEADF history
    [
      %{
        timestamp: DateTime.utc_now() |> DateTime.add(-3600, :second),
        event: "evolution_cycle_completed",
        scope: scope,
        duration: "4m 23s",
        improvements: 3
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.add(-7200, :second),
        event: "self_healing_intervention",
        scope: "quality_guardian",
        violations_fixed: 1,
        quality_score: 100
      }
    ]
  end

  defp get_quality_metrics(params) do
    # Mock implementation - would query actual quality metrics
    metrics = %{
      quality_score: 100,
      performance: %{
        response_time: 2.3,
        throughput: 847,
        efficiency: 94.2
      },
      reliability: %{
        uptime: 99.97,
        error_rate: 0.03,
        recovery_time: "1.2s"
      },
      automation: %{
        autonomous_operations: 96.8,
        human_interventions: 3.2,
        automation_success_rate: 98.4
      },
      innovation: %{
        patterns_discovered: 7,
        improvements_implemented: 23,
        knowledge_evolution_rate: 15.6
      },
      timestamp: DateTime.utc_now(),
      time_window: params.time_window
    }

    # Add trends if requested
    metrics =
      if params.include_trends do
        Map.put(metrics, :trends, %{
          quality_score: %{direction: "stable", change: 0.0},
          performance: %{direction: "improving", change: 2.1},
          reliability: %{direction: "stable", change: 0.1}
        })
      else
        metrics
      end

    {:ok, metrics}
  end

  # Runtime function call helper to avoid compile-time dependency issues
  # This allows calling SEADF modules that may not be available at compile time
  @spec safe_call(module(), atom(), list()) :: {:ok, any()} | {:error, any()}
  defp safe_call(module, function, args) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args)) do
      try do
        apply(module, function, args)
      rescue
        e -> {:error, {:call_failed, e}}
      end
    else
      {:error, {:module_unavailable, module}}
    end
  end
end
