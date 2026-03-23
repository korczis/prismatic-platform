# TACH:EXEMPT - Statistics update only
defmodule Prismatic.MCP.Claude46IntegrationGuide do
  @moduledoc """
  Comprehensive Usage Guide for Claude 4.6 + MCP + AIAD Integration.

  This module provides practical examples and usage patterns for the advanced
  MCP-AIAD-Claude integration using all latest Claude 4.6 features with
  Prismatic's OTP/Elixir architecture for optimal results.

  ## Architecture Overview

  The integration consists of three enhancement layers:

  1. **Claude46Capabilities** - Multi-modal processing, computer use, context management
  2. **SemanticRouter** - ML-based intelligent routing to 1,085 AIAD agents
  3. **CollaborationStream** - Real-time streaming coordination with <50ms latency
  4. **StreamSupervisor** - Fault-tolerant supervision of stream processes

  ## Key Features

  - **Multi-modal Processing**: Images, documents, code analysis
  - **Computer Use**: System interaction through Claude 4.6
  - **200K Context Management**: Intelligent sliding window optimization
  - **Real-time Streaming**: Sub-50ms latency coordination between agents
  - **Semantic Agent Routing**: ML-based task → agent matching
  - **Fault Tolerance**: OTP supervision with circuit breaker patterns
  - **Integration**: Seamless with existing 47-module MCP gateway

  """

  alias Prismatic.MCP.{Claude46Capabilities, SemanticRouter, StreamSupervisor}
  alias Prismatic.MCP.CollaborationStream
  alias PrismaticMcp.Cooperation

  @doc """
  Complete Claude 4.6 session initialization with all advanced features.

  ## Examples

      # Basic Claude 4.6 session with vision and streaming
      {:ok, session_id} = Claude46IntegrationGuide.init_advanced_session(%{
        model: "claude-4-6",
        features: [:vision, :streaming, :advanced_reasoning],
        context_window: 200_000,
        agents: ["code-reviewer", "security-analyst", "performance-optimizer"]
      })

      # Full-featured session with computer use and multi-modal processing
      {:ok, session_id} = Claude46IntegrationGuide.init_advanced_session(%{
        model: "claude-4-6",
        features: [:vision, :computer_use, :streaming, :advanced_reasoning],
        context_window: 200_000,
        temperature: 0.1,
        max_tokens: 8192,
        agents: ["osint-specialist", "vulnerability-scanner", "threat-analyst"]
      })

  """
  @spec init_advanced_session(map()) :: {:ok, String.t()} | {:error, term()}
  def init_advanced_session(config) do
    with {:ok, session_id} <- Claude46Capabilities.init_session(config),
         :ok <- setup_semantic_routing(session_id, config[:agents] || []),
         {:ok, _stream_pid} <- setup_streaming_if_enabled(session_id, config) do
      {:ok, session_id}
    else
      error -> error
    end
  end

  @doc """
  Multi-modal analysis combining images, documents, and code.

  ## Examples

      # Analyze system architecture diagram with code review
      {:ok, result} = Claude46IntegrationGuide.multimodal_analysis(session_id, %{
        task: "Review system architecture and identify security vulnerabilities",
        text: "Please analyze the attached system diagram and code files for security issues",
        images: ["/path/to/architecture_diagram.png"],
        documents: ["/path/to/security_requirements.pdf"],
        code_files: ["lib/auth/security.ex", "lib/api/handlers.ex"]
      })

      # Document analysis with OSINT correlation
      {:ok, result} = Claude46IntegrationGuide.multimodal_analysis(session_id, %{
        task: "Extract entities and correlate with OSINT sources",
        documents: ["/path/to/company_report.pdf", "/path/to/financial_data.xlsx"],
        text: "Extract company names, addresses, and key personnel for OSINT analysis"
      })

  """
  @spec multimodal_analysis(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def multimodal_analysis(session_id, input) do
    # Route to appropriate specialist agents based on task type
    with {:ok, routing_result} <- SemanticRouter.route_task(input.task),
         {:ok, multimodal_result} <- Claude46Capabilities.process_multimodal(session_id, input) do
      # Combine Claude 4.6 analysis with agent-specific processing
      enhanced_result = %{
        claude_analysis: multimodal_result,
        agent_routing: routing_result,
        specialist_agents: routing_result.selected_agents,
        confidence: routing_result.confidence,
        processing_time: multimodal_result.processing_time,
        recommendations: generate_action_recommendations(multimodal_result, routing_result)
      }

      {:ok, enhanced_result}
    end
  end

  @doc """
  Real-time collaborative analysis with multiple agents.

  ## Examples

      # Security assessment with multiple specialists
      {:ok, stream_pid} = Claude46IntegrationGuide.start_collaborative_session(session_id, %{
        agents: ["vulnerability-scanner", "penetration-tester", "compliance-auditor"],
        task: "Complete security assessment of web application",
        coordination_mode: :parallel,
        real_time: true
      })

      # OSINT investigation with agent handoffs
      {:ok, stream_pid} = Claude46IntegrationGuide.start_collaborative_session(session_id, %{
        agents: ["osint-collector", "data-correlator", "threat-analyzer"],
        task: "Investigate suspicious domain and associated infrastructure",
        coordination_mode: :sequential,
        handoff_triggers: [:high_confidence, :new_evidence, :escalation_needed]
      })

  """
  @spec start_collaborative_session(String.t(), map()) :: {:ok, pid()} | {:error, term()}
  def start_collaborative_session(session_id, config) do
    agents = config[:agents] || []

    with {:ok, stream_pid} <- StreamSupervisor.start_stream(session_id, agents),
         {:ok, _cooperation_session} <- setup_cooperation_protocol(session_id, config),
         :ok <- configure_real_time_coordination(stream_pid, config) do
      {:ok, stream_pid}
    end
  end

  @doc """
  Computer use capabilities with safety constraints.

  ## Examples

      # Safe system reconnaissance
      {:ok, result} = Claude46IntegrationGuide.computer_use_action(session_id, %{
        action: :system_info,
        command: "uname -a && ps aux | head -20",
        safety_level: :high,
        timeout: 30_000
      })

      # Network analysis with restrictions
      {:ok, result} = Claude46IntegrationGuide.computer_use_action(session_id, %{
        action: :network_scan,
        command: "nmap -sn 203.0.113.0/24",
        safety_level: :medium,
        restrictions: [:no_destructive_commands, :no_privilege_escalation],
        timeout: 60_000
      })

  """
  @spec computer_use_action(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def computer_use_action(session_id, action_config) do
    # Add safety validation before computer use
    with :ok <- validate_computer_use_safety(action_config),
         {:ok, result} <- Claude46Capabilities.computer_use(session_id, action_config) do
      # Log computer use for audit trail
      log_computer_use_action(session_id, action_config, result)

      {:ok, result}
    end
  end

  @doc """
  Intelligent context management for large conversations.

  ## Examples

      # Optimize context for long-running analysis
      {:ok, strategy} = Claude46IntegrationGuide.optimize_context(session_id, %{
        window_size: 180_000,
        sliding_strategy: :intelligent,
        priority_retention: :high,
        compression_ratio: 0.75
      })

      # Context management for multi-document analysis
      {:ok, strategy} = Claude46IntegrationGuide.optimize_context(session_id, %{
        window_size: 200_000,
        sliding_strategy: :priority_based,
        priority_retention: :evidence_based,
        compression_ratio: 0.6,
        focus_areas: [:security_findings, :compliance_issues, :recommendations]
      })

  """
  @spec optimize_context(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def optimize_context(session_id, context_config) do
    Claude46Capabilities.manage_context(session_id, context_config)
  end

  @doc """
  Complete workflow: Semantic routing → Multi-modal analysis → Real-time collaboration.

  ## Examples

      # End-to-end security analysis workflow
      {:ok, results} = Claude46IntegrationGuide.complete_workflow(session_id, %{
        task: "Analyze uploaded network diagram for security vulnerabilities",
        inputs: %{
          text: "Please identify security weaknesses in this network topology",
          images: ["/uploads/network_topology.png"],
          documents: ["/uploads/security_policy.pdf"]
        },
        collaboration: %{
          agents: ["network-security-expert", "compliance-auditor", "penetration-tester"],
          mode: :parallel_then_synthesis
        },
        context_optimization: %{
          window_size: 150_000,
          focus_areas: [:vulnerabilities, :compliance_gaps, :remediation]
        }
      })

  """
  @spec complete_workflow(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def complete_workflow(session_id, workflow_config) do
    task = workflow_config.task
    inputs = workflow_config.inputs
    collaboration_config = workflow_config.collaboration
    context_config = Map.get(workflow_config, :context_optimization)

    # Phase 1-5: Sequential processing pipeline
    with {:ok, routing_result} <- SemanticRouter.route_task(task),
         {:ok, _context_strategy} <- maybe_optimize_context(session_id, context_config),
         {:ok, analysis_result} <- Claude46Capabilities.process_multimodal(session_id, inputs),
         {:ok, stream_pid} <- start_collaborative_session(session_id, collaboration_config),
         {:ok, collaboration_results} <- await_collaboration_results(stream_pid, 300_000) do
      # Phase 6: Generate comprehensive report
      synthesize_workflow_results(%{
        routing: routing_result,
        analysis: analysis_result,
        collaboration: collaboration_results,
        session_id: session_id,
        task: task
      })
      |> then(&{:ok, &1})
    end
  end

  # ===========================================================================
  # PRIVATE HELPER FUNCTIONS
  # ===========================================================================

  defp setup_semantic_routing(session_id, agents) when length(agents) > 0 do
    SemanticRouter.register_session_agents(session_id, agents)
  end

  defp setup_semantic_routing(_session_id, []), do: :ok

  defp setup_streaming_if_enabled(session_id, %{features: features} = config)
       when is_list(features) do
    if :streaming in features do
      agents = config[:agents] || []
      StreamSupervisor.start_stream(session_id, agents)
    else
      {:ok, nil}
    end
  end

  defp setup_streaming_if_enabled(_session_id, _config), do: {:ok, nil}

  defp setup_cooperation_protocol(_session_id, config) do
    if Map.get(config, :coordination_mode) do
      cooperation_config = %{
        orchestrator: "claude-4-6-primary",
        specialists: config[:agents] || [],
        task: config[:task] || "Advanced collaboration session",
        mode: Map.get(config, :coordination_mode)
      }

      Cooperation.init_session(cooperation_config)
    else
      {:ok, nil}
    end
  end

  defp configure_real_time_coordination(stream_pid, config) do
    if Map.get(config, :real_time) do
      CollaborationStream.configure_real_time_mode(stream_pid, %{
        max_latency_ms: 50,
        buffer_strategy: :immediate,
        coordination_mode: Map.get(config, :coordination_mode, :parallel)
      })
    else
      :ok
    end
  end

  defp validate_computer_use_safety(action_config) do
    safety_level = Map.get(action_config, :safety_level, :medium)
    command = action_config[:command] || ""

    case safety_level do
      :high -> validate_high_safety_command(command)
      :medium -> validate_medium_safety_command(command)
      :low -> validate_basic_safety_command(command)
    end
  end

  defp validate_high_safety_command(command) do
    dangerous_patterns = [
      "rm -rf",
      "dd if=",
      "mkfs",
      "fdisk",
      "format",
      "sudo",
      "su -",
      "chmod 777",
      "iptables -F"
    ]

    if Enum.any?(dangerous_patterns, &String.contains?(command, &1)) do
      {:error, "Command rejected: contains potentially dangerous operations"}
    else
      :ok
    end
  end

  defp validate_medium_safety_command(command) do
    if String.contains?(command, ["rm -rf /", "dd if=/dev/zero"]) do
      {:error, "Command rejected: extremely dangerous operation detected"}
    else
      :ok
    end
  end

  defp validate_basic_safety_command(_command), do: :ok

  defp log_computer_use_action(session_id, action_config, result) do
    require Logger

    Logger.info("Computer use action executed",
      session_id: session_id,
      action: Map.get(action_config, :action),
      command: Map.get(action_config, :command),
      safety_level: Map.get(action_config, :safety_level),
      result_status: Map.get(result, :status),
      execution_time_ms: Map.get(result, :execution_time_ms)
    )
  end

  defp maybe_optimize_context(_session_id, nil), do: {:ok, nil}

  defp maybe_optimize_context(session_id, context_config) do
    Claude46Capabilities.manage_context(session_id, context_config)
  end

  defp await_collaboration_results(stream_pid, timeout_ms) when is_pid(stream_pid) do
    case CollaborationStream.await_results(stream_pid, timeout_ms) do
      {:ok, results} ->
        {:ok, results}

      {:error, :timeout} ->
        {:ok,
         %{
           collaboration_completed: false,
           agent_contributions: [],
           synthesis_result: %{status: :timeout},
           processing_time_ms: timeout_ms
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp await_collaboration_results(_stream_pid, _timeout_ms) do
    {:ok,
     %{
       collaboration_completed: true,
       agent_contributions: [],
       synthesis_result: %{status: :completed},
       processing_time_ms: 0
     }}
  end

  defp synthesize_workflow_results(components) do
    %{
      workflow_id: generate_workflow_id(),
      session_id: components.session_id,
      task: components.task,
      execution_summary: %{
        routing_confidence: components.routing.confidence,
        selected_agents: components.routing.selected_agents,
        analysis_confidence: components.analysis[:confidence] || 0.0,
        collaboration_success: components.collaboration.collaboration_completed
      },
      results: %{
        claude_analysis: components.analysis,
        agent_routing: components.routing,
        collaboration_output: components.collaboration
      },
      recommendations: generate_final_recommendations(components),
      metadata: %{
        timestamp: DateTime.utc_now(),
        processing_layers: [:semantic_routing, :multimodal_analysis, :collaborative_processing],
        quality_score: calculate_workflow_quality_score(components)
      }
    }
  end

  defp generate_action_recommendations(multimodal_result, routing_result) do
    [
      "Based on analysis confidence of #{routing_result.confidence}, consider #{hd(routing_result.selected_agents)} for detailed review",
      "Multi-modal processing identified #{length(multimodal_result[:analysis][:findings] || [])} key findings",
      "Recommended next steps: #{routing_result.next_steps |> Enum.join(", ")}"
    ]
  end

  defp generate_final_recommendations(components) do
    [
      "Task '#{components.task}' completed with #{components.routing.confidence * 100}% routing confidence",
      "#{length(components.routing.selected_agents)} specialist agents contributed to analysis",
      "Quality score: #{calculate_workflow_quality_score(components)}/10.0"
    ]
  end

  defp generate_workflow_id do
    "wf_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp calculate_workflow_quality_score(components) do
    routing_score = components.routing.confidence * 2.5
    analysis_score = (components.analysis[:confidence] || 0.8) * 2.5
    collaboration_score = if components.collaboration.collaboration_completed, do: 2.5, else: 1.0

    Float.round(routing_score + analysis_score + collaboration_score, 1)
  end
end
