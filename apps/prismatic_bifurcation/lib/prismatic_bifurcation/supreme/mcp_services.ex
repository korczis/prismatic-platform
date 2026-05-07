defmodule PrismaticBifurcation.Supreme.MCPServices do
  @moduledoc """
  MCP (Model Context Protocol) Services for Bifurcation Detection.

  This module exposes bifurcation detection capabilities through the MCP protocol,
  enabling Claude Code and other LLM tools to leverage platform bifurcation
  intelligence during conversations.

  ## Available Services

  1. **bifurcation_analyze** - Analyze data for bifurcation points
  2. **bifurcation_status** - Get platform-wide bifurcation status
  3. **bifurcation_check_decision** - Validate decision against bifurcation risks
  4. **bifurcation_veto_evaluate** - Evaluate VETO authority for action
  5. **bifurcation_halt_recommend** - Get HALT recommendation
  6. **bifurcation_trinity_validate** - Run Trinity Gate validation
  7. **stack_check_advance** - Check if stack frame can advance

  ## Integration Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                      MCP PROTOCOL LAYER                             │
  │                                                                     │
  │  Claude Code  →  MCP Request  →  MCPServices  →  UnifiedEngine     │
  │                                       ↓                             │
  │                              Bifurcation Analysis                   │
  │                                       ↓                             │
  │  Claude Code  ←  MCP Response  ←  Formatted Result                 │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

  Services are automatically registered with the MCP server on startup.
  Claude Code can invoke them through standard MCP tool calls.

  """

  require Logger

  alias PrismaticBifurcation.Supreme.{StackModeIntegration, UnifiedEngine}

  @doc """
  Get the list of MCP tool definitions for bifurcation services.

  This is used by the MCP server to register available tools.
  """
  @spec tool_definitions() :: list(map())
  def tool_definitions do
    [
      %{
        name: "bifurcation_analyze",
        description: """
        Analyze time series or state data for bifurcation points.
        Returns detection results including type, confidence, and platform impact.
        Use this to detect critical transition points in system behavior.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            data: %{
              type: "array",
              items: %{type: "number"},
              description: "Time series data to analyze (array of numbers)"
            },
            detector_type: %{
              type: "string",
              enum: ["auto", "saddle_node", "pitchfork", "hopf", "crisis", "codimension2"],
              description: "Specific detector type or 'auto' for all detectors"
            },
            require_verification: %{
              type: "boolean",
              description: "Whether to require Lean4 formal verification (default: true)"
            }
          },
          required: ["data"]
        }
      },
      %{
        name: "bifurcation_status",
        description: """
        Get the current platform-wide bifurcation status.
        Returns health indicators, active alerts, and system state.
        """,
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "bifurcation_check_decision",
        description: """
        Check a proposed decision against bifurcation risks.
        Returns whether the decision should proceed, be vetoed, or halted.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            decision_type: %{
              type: "string",
              description: "Type of decision being made"
            },
            confidence: %{
              type: "number",
              description: "Confidence level in the decision (0.0-1.0)"
            },
            signals: %{
              type: "array",
              items: %{type: "string"},
              description: "Supporting signals for the decision"
            },
            context: %{
              type: "string",
              description: "Additional context about the decision"
            }
          },
          required: ["decision_type", "confidence"]
        }
      },
      %{
        name: "bifurcation_veto_evaluate",
        description: """
        Evaluate VETO authority for a proposed action.
        Returns whether the action should be vetoed based on NM/ND doctrine.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            action: %{
              type: "string",
              description: "The action being evaluated"
            },
            confidence: %{
              type: "number",
              description: "Confidence in the action (0.0-1.0)"
            },
            consequences: %{
              type: "array",
              items: %{type: "string"},
              description: "Potential consequences of the action"
            }
          },
          required: ["action", "confidence"]
        }
      },
      %{
        name: "bifurcation_halt_recommend",
        description: """
        Get HALT recommendation for current context.
        Returns whether halting is recommended over acting.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            current_state: %{
              type: "string",
              description: "Description of current state"
            },
            available_actions: %{
              type: "array",
              items: %{type: "string"},
              description: "List of available actions"
            },
            uncertainty_level: %{
              type: "number",
              description: "Level of uncertainty (0.0-1.0)"
            }
          },
          required: ["current_state", "uncertainty_level"]
        }
      },
      %{
        name: "bifurcation_trinity_validate",
        description: """
        Validate an entity through the Trinity Gate (4-layer verification).
        Returns validation result for structural, logical, formal, and consciousness layers.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            entity_type: %{
              type: "string",
              description: "Type of entity being validated"
            },
            entity_data: %{
              type: "object",
              description: "The entity data to validate"
            }
          },
          required: ["entity_type", "entity_data"]
        }
      },
      %{
        name: "stack_check_advance",
        description: """
        Check if a stack frame can safely advance.
        Used in Stack-Based Conversation Mode to prevent bifurcation-related issues.
        """,
        inputSchema: %{
          type: "object",
          properties: %{
            frame_id: %{
              type: "integer",
              description: "Current frame ID"
            },
            session_id: %{
              type: "string",
              description: "Session identifier"
            },
            user_input: %{
              type: "string",
              description: "User input for this frame"
            },
            decisions: %{
              type: "array",
              items: %{type: "object"},
              description: "Decisions made in this frame"
            },
            assumptions: %{
              type: "array",
              items: %{type: "string"},
              description: "Assumptions introduced in this frame"
            }
          },
          required: ["frame_id"]
        }
      }
    ]
  end

  @doc """
  Handle an MCP tool call for bifurcation services.

  ## Parameters

  - `tool_name` - Name of the tool being called
  - `arguments` - Tool arguments as a map

  ## Returns

  - `{:ok, result}` - Successful execution with result
  - `{:error, reason}` - Execution failed

  """
  @spec handle_tool_call(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def handle_tool_call(tool_name, arguments) do
    Logger.debug("[MCPServices] Handling tool call: #{tool_name}")

    case tool_name do
      "bifurcation_analyze" ->
        handle_analyze(arguments)

      "bifurcation_status" ->
        handle_status(arguments)

      "bifurcation_check_decision" ->
        handle_check_decision(arguments)

      "bifurcation_veto_evaluate" ->
        handle_veto_evaluate(arguments)

      "bifurcation_halt_recommend" ->
        handle_halt_recommend(arguments)

      "bifurcation_trinity_validate" ->
        handle_trinity_validate(arguments)

      "stack_check_advance" ->
        handle_stack_check_advance(arguments)

      _ ->
        {:error, {:unknown_tool, tool_name}}
    end
  end

  # ============================================================================
  # Tool Handlers
  # ============================================================================

  defp handle_analyze(arguments) do
    data = Map.get(arguments, "data", [])
    _detector_type = Map.get(arguments, "detector_type", "auto")
    require_verification = Map.get(arguments, "require_verification", true)

    engine = ensure_engine()

    context = %{
      source: :mcp,
      session_id: nil,
      frame_id: nil,
      agent_id: "mcp_client",
      conversation_stack: nil,
      epistemic_level: 0,
      confidence_threshold: 0.80,
      require_formal_verification: require_verification,
      require_prolog_reasoning: true
    }

    case UnifiedEngine.analyze(engine, data, context) do
      {:ok, result} ->
        {:ok, format_analysis_result(result)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp handle_status(_arguments) do
    engine = ensure_engine()
    status = UnifiedEngine.platform_status(engine)
    {:ok, format_status(status)}
  end

  defp handle_check_decision(arguments) do
    decision_type = Map.get(arguments, "decision_type")
    confidence = Map.get(arguments, "confidence", 0.5)
    signals = Map.get(arguments, "signals", [])
    context_text = Map.get(arguments, "context", "")

    engine = ensure_engine()

    # Build decision context
    decision_context = %{
      type: decision_type,
      confidence: confidence,
      signals: signals,
      context: context_text,
      trinity_gate_passed: true
    }

    # Evaluate VETO and HALT
    veto_result = UnifiedEngine.evaluate_veto(engine, decision_context)
    halt_result = UnifiedEngine.evaluate_halt(engine, decision_context)

    # Determine recommendation
    recommendation =
      cond do
        veto_result.should_veto ->
          %{
            action: :veto,
            reason: veto_result.reasoning,
            veto_type: veto_result.veto_type
          }

        halt_result.halt_recommended ->
          %{
            action: :halt,
            reason: "HALT recommended",
            halt_type: halt_result.halt_type
          }

        confidence < 0.80 ->
          %{
            action: :proceed_with_caution,
            reason: "Confidence below threshold, proceed carefully"
          }

        true ->
          %{
            action: :proceed,
            reason: "Decision passes bifurcation checks"
          }
      end

    {:ok,
     %{
       recommendation: recommendation,
       veto_evaluation: veto_result,
       halt_evaluation: halt_result,
       decision_type: decision_type,
       confidence: confidence
     }}
  end

  defp handle_veto_evaluate(arguments) do
    action = Map.get(arguments, "action")
    confidence = Map.get(arguments, "confidence", 0.5)
    consequences = Map.get(arguments, "consequences", [])

    engine = ensure_engine()

    decision_context = %{
      action: action,
      confidence: confidence,
      consequences: consequences,
      trinity_gate_passed: true
    }

    result = UnifiedEngine.evaluate_veto(engine, decision_context)

    {:ok,
     %{
       should_veto: result.should_veto,
       veto_type: result.veto_type,
       reasoning: result.reasoning,
       action: action,
       confidence: confidence
     }}
  end

  defp handle_halt_recommend(arguments) do
    current_state = Map.get(arguments, "current_state")
    available_actions = Map.get(arguments, "available_actions", [])
    uncertainty_level = Map.get(arguments, "uncertainty_level", 0.5)

    engine = ensure_engine()

    action_context = %{
      current_state: current_state,
      available_actions: available_actions,
      uncertainty_level: uncertainty_level
    }

    result = UnifiedEngine.evaluate_halt(engine, action_context)

    {:ok,
     %{
       halt_recommended: result.halt_recommended,
       halt_type: result.halt_type,
       expected_value_analysis: result.expected_value_analysis,
       current_state: current_state,
       uncertainty_level: uncertainty_level
     }}
  end

  defp handle_trinity_validate(arguments) do
    entity_type = Map.get(arguments, "entity_type")
    entity_data = Map.get(arguments, "entity_data", %{})

    engine = ensure_engine()

    entity =
      entity_data
      |> Map.put(:type, entity_type)

    case UnifiedEngine.trinity_gate_validate(engine, entity) do
      {:ok, validation_result} ->
        {:ok,
         %{
           valid: true,
           layers_passed: validation_result.layers_passed,
           entity_type: entity_type,
           timestamp: DateTime.to_iso8601(validation_result.timestamp)
         }}

      {:error, layer, reason} ->
        {:ok,
         %{
           valid: false,
           failed_layer: layer,
           reason: reason,
           entity_type: entity_type
         }}
    end
  end

  defp handle_stack_check_advance(arguments) do
    frame_id = Map.get(arguments, "frame_id", 0)
    session_id = Map.get(arguments, "session_id")
    user_input = Map.get(arguments, "user_input", "")
    decisions = Map.get(arguments, "decisions", [])
    assumptions = Map.get(arguments, "assumptions", [])

    frame_context = %{
      frame_id: frame_id,
      session_id: session_id,
      parent_frame: nil,
      user_input: user_input,
      assistant_output: nil,
      assumptions: assumptions,
      decisions: decisions,
      timestamp: DateTime.utc_now()
    }

    case StackModeIntegration.check_frame_advance(frame_id, frame_context) do
      {:continue, metadata} ->
        {:ok,
         %{
           action: :continue,
           can_advance: true,
           metadata: metadata
         }}

      {:hard_stop, reason, data} ->
        {:ok,
         %{
           action: :hard_stop,
           can_advance: false,
           reason: Atom.to_string(reason),
           recovery_options: data[:recovery_options] || [],
           data: sanitize_for_json(data)
         }}

      {:checkpoint_required, metadata} ->
        {:ok,
         %{
           action: :checkpoint_required,
           can_advance: true,
           requires_checkpoint: true,
           metadata: metadata
         }}

      {:fork_required, branches} ->
        {:ok,
         %{
           action: :fork_required,
           can_advance: false,
           requires_fork: true,
           branches: branches
         }}
    end
  end

  # ============================================================================
  # Formatting Helpers
  # ============================================================================

  defp format_analysis_result(result) do
    %{
      bifurcation_detected: result.detection.bifurcation_type != :none,
      bifurcation_type: Atom.to_string(result.detection.bifurcation_type),
      confidence: result.epistemic_analysis.confidence_level,
      formal_verification: %{
        verified: result.formal_verification.verified,
        proof_status: Atom.to_string(result.formal_verification.proof_status)
      },
      prolog_reasoning: %{
        classification: Atom.to_string(result.prolog_reasoning.classification),
        rules_triggered: result.prolog_reasoning.rules_triggered
      },
      epistemic_analysis: %{
        axioms_satisfied:
          Enum.map(result.epistemic_analysis.axioms_satisfied, &Atom.to_string/1),
        axioms_violated: Enum.map(result.epistemic_analysis.axioms_violated, &Atom.to_string/1),
        pipeline_level: result.epistemic_analysis.pipeline_level
      },
      stack_action: Atom.to_string(result.stack_mode_action),
      veto_decision: result.veto_decision,
      halt_recommendation: result.halt_recommendation,
      platform_impact: %{
        severity: Atom.to_string(result.platform_impact.severity),
        affected_systems:
          Enum.map(result.platform_impact.affected_systems, &Atom.to_string/1),
        recommended_actions: result.platform_impact.recommended_actions
      },
      timestamp: DateTime.to_iso8601(result.timestamp)
    }
  end

  defp format_status(status) do
    %{
      overall_health: Atom.to_string(status.overall_health),
      active_bifurcations: status.active_bifurcations,
      critical_alerts: status.critical_alerts,
      high_alerts: Map.get(status, :high_alerts, 0),
      last_check: DateTime.to_iso8601(status.last_check),
      integrations: %{
        prolog_enabled: status.prolog_enabled,
        lean4_enabled: status.lean4_enabled,
        nabla_enabled: status.nabla_enabled,
        stack_mode_enabled: status.stack_mode_enabled
      },
      detection_history_size: Map.get(status, :detection_history_size, 0)
    }
  end

  defp sanitize_for_json(data) when is_map(data) do
    data
    |> Enum.map(fn {k, v} -> {k, sanitize_for_json(v)} end)
    |> Map.new()
  end

  defp sanitize_for_json(data) when is_atom(data), do: Atom.to_string(data)
  defp sanitize_for_json(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp sanitize_for_json(data) when is_list(data), do: Enum.map(data, &sanitize_for_json/1)
  defp sanitize_for_json(data), do: data

  # ============================================================================
  # Infrastructure
  # ============================================================================

  defp ensure_engine do
    case Process.whereis(PrismaticBifurcation.Supreme.UnifiedEngine) do
      nil ->
        {:ok, pid} = UnifiedEngine.start_link(name: UnifiedEngine)
        pid

      pid ->
        pid
    end
  end
end
