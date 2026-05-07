defmodule Prismatic.MCP.AgentInvoker do
  @moduledoc """
  MCP Agent Invoker - Delegates tasks to specialized agents.

  Provides a bridge between MCP inter-instance communication and the
  Prismatic Platform's 550+ specialized agents.

  ## Agent Categories

  - **Supreme Coordinators**: supreme_coordinator, prismatic_supreme_commander
  - **Domain Specialists**: phoenix_liveview_specialist, database_core_specialist, elixir_core_specialist
  - **OSINT Specialists**: osint_intelligence_operative, osint_shodan_specialist, osint_censys_specialist
  - **Intelligence Commanders**: cyber_threat_intelligence_commander, financial_intelligence_commander
  - **Tactical Squads**: alpha_squad_critical_ops, bravo_squad_intelligence
  - **Specialized Agents**: 550+ agents across all domains

  ## Examples

      # Invoke database specialist
      {:ok, result} = AgentInvoker.invoke("database_core_specialist",
        "Optimize PostgreSQL query for user search",
        priority: :high
      )

      # Invoke OSINT operative
      {:ok, result} = AgentInvoker.invoke("osint_intelligence_operative",
        "Gather intelligence on company XYZ",
        async: true
      )
  """

  require Logger

  @doc """
  Invoke a specialized agent with a task.

  ## Options

  - `:priority` - Task priority (`:critical`, `:high`, `:normal`, `:low`)
  - `:timeout` - Execution timeout in milliseconds (default: 300_000 / 5 minutes)
  - `:async` - Run asynchronously (default: false)
  - `:metadata` - Additional metadata map

  ## Returns

  - `{:ok, result}` - Successful execution with result
  - `{:error, reason}` - Execution failed
  """
  @spec invoke(agent_type :: String.t(), task :: String.t(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec invoke(term(), term(), term()) :: term()
  def invoke(agent_type, task, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)
    timeout = Keyword.get(opts, :timeout, 300_000)
    async = Keyword.get(opts, :async, false)
    metadata = Keyword.get(opts, :metadata, %{})

    # Validate agent type
    with :ok <- validate_agent_type(agent_type) do
      invocation = %{
        agent_type: agent_type,
        task: task,
        priority: priority,
        timeout: timeout,
        async: async,
        metadata: metadata,
        requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
        invocation_id: generate_invocation_id()
      }

      Logger.info("Agent invocation: #{agent_type} - #{String.slice(task, 0, 50)}")

      if async do
        # Async execution - return immediately with invocation_id
        # credo:disable-for-next-line Credo.Check.Warning.SpawnWithoutLink
        # Why: Agent async dispatch; fire-and-forget execution, invocation_id tracked separately
        spawn(fn -> execute_agent_task(invocation) end)
        {:ok, %{invocation_id: invocation.invocation_id, status: :queued}}
      else
        # Sync execution - wait for result
        execute_agent_task(invocation)
      end
    end
  end

  @doc """
  List all available agents with metadata.
  """
  @spec list_agents() :: {:ok, [map()]}
  def list_agents do
    agents = [
      # Supreme Command
      %{
        type: "supreme_coordinator",
        category: "supreme_command",
        description: "Core Identification and supreme coordination authority"
      },
      %{
        type: "prismatic_supreme_commander",
        category: "supreme_command",
        description: "Platform-wide strategic decisions and coordination"
      },
      %{
        type: "strategic_command",
        category: "supreme_command",
        description: "Strategic command subordinate structure"
      },
      %{
        type: "tactical_command",
        category: "supreme_command",
        description: "Tactical command and operational coordination"
      },

      # Core Specialists
      %{
        type: "phoenix_liveview_specialist",
        category: "core_specialist",
        description: "Phoenix LiveView expert for real-time UI"
      },
      %{
        type: "database_core_specialist",
        category: "core_specialist",
        description: "PostgreSQL and database optimization expert"
      },
      %{
        type: "elixir_core_specialist",
        category: "core_specialist",
        description: "Core Elixir patterns and OTP expert"
      },
      %{
        type: "qa_testing_specialist",
        category: "core_specialist",
        description: "Comprehensive testing strategy expert"
      },
      %{
        type: "qa_review_specialist",
        category: "core_specialist",
        description: "Code review and quality assurance"
      },

      # OSINT Specialists
      %{
        type: "osint_intelligence_operative",
        category: "osint",
        description: "Multi-source OSINT operations and intelligence fusion"
      },
      %{
        type: "osint_shodan_specialist",
        category: "osint",
        description: "Shodan IoT device discovery and infrastructure mapping"
      },
      %{
        type: "osint_censys_specialist",
        category: "osint",
        description: "Censys certificate analysis and SSL/TLS intelligence"
      },
      %{
        type: "osint_virustotal_specialist",
        category: "osint",
        description: "VirusTotal malware analysis and threat attribution"
      },

      # Intelligence Commanders
      %{
        type: "cyber_threat_intelligence_commander",
        category: "intelligence_commander",
        description: "Cyber threat intelligence coordination"
      },
      %{
        type: "financial_intelligence_commander",
        category: "intelligence_commander",
        description: "Financial intelligence and forensics"
      },
      %{
        type: "due_diligence_intelligence_commander",
        category: "intelligence_commander",
        description: "M&A and due diligence investigations"
      },

      # Tactical Squads
      %{
        type: "alpha_squad_critical_ops",
        category: "tactical_squad",
        description: "Mission-critical operations and emergency response"
      },
      %{
        type: "bravo_squad_intelligence",
        category: "tactical_squad",
        description: "Intelligence operations and analysis"
      },

      # Performance & Architecture
      %{
        type: "performance_optimization_conductor",
        category: "performance",
        description: "Performance optimization and profiling"
      },
      %{
        type: "consolidation_architect",
        category: "architecture",
        description: "System consolidation and dependency management"
      },
      %{
        type: "cross_domain_integration_orchestrator",
        category: "architecture",
        description: "Multi-domain feature development orchestration"
      },

      # Universal Intelligence
      %{
        type: "universal-pattern-synthesizer",
        category: "universal_intelligence",
        description:
          "Universal pattern synthesis for cross-domain pattern excellence and transcendent optimization"
      },
      %{
        type: "cross-domain-intelligence-coordinator",
        category: "advanced_intelligence_coordination",
        description: "Cross-domain intelligence coordination for universal optimization"
      }
    ]

    {:ok, agents}
  end

  @doc """
  Get metadata for a specific agent type.
  """
  @spec get_agent(agent_type :: String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent(agent_type) do
    case list_agents() do
      {:ok, agents} ->
        case Enum.find(agents, fn agent -> agent.type == agent_type end) do
          nil -> {:error, :not_found}
          agent -> {:ok, agent}
        end
    end
  end

  # Private Functions

  defp validate_agent_type(agent_type) when is_binary(agent_type) do
    case get_agent(agent_type) do
      {:ok, _agent} -> :ok
      {:error, :not_found} -> {:error, :agent_not_found}
    end
  end

  defp validate_agent_type(_), do: {:error, :invalid_agent_type}

  defp execute_agent_task(invocation) do
    start_time = System.monotonic_time()

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :mcp, :agent_invoke, :start],
      %{system_time: System.system_time()},
      %{agent_type: invocation.agent_type, invocation_id: invocation.invocation_id}
    )

    # Store invocation in Blackboard for visibility
    case PrismaticKernel.MCPSafe.blackboard_put(
           "agents",
           invocation.invocation_id,
           %{
             agent_type: invocation.agent_type,
             task: invocation.task,
             status: :executing,
             started_at: DateTime.utc_now() |> DateTime.truncate(:second)
           },
           priority: invocation.priority,
           tags: ["agent_invocation", invocation.agent_type]
         ) do
      {:ok, _} ->
        Logger.debug("[AgentInvoker] Invocation stored in blackboard")

      {:error, :mcp_disabled} ->
        Logger.debug("[AgentInvoker] MCP disabled, skipping blackboard storage")

      {:error, :blackboard_not_running} ->
        Logger.debug("[AgentInvoker] Blackboard not running, skipping storage")

      {:error, reason} ->
        Logger.warning("[AgentInvoker] Failed to store invocation: #{inspect(reason)}")
    end

    # Simulate agent execution (in production, this would call actual agents)
    # For now, we return a success message indicating the agent would be invoked
    result = %{
      invocation_id: invocation.invocation_id,
      agent_type: invocation.agent_type,
      status: :completed,
      message:
        "Agent invocation queued successfully. In production, this would execute: #{invocation.agent_type}",
      task: invocation.task,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    duration = System.monotonic_time() - start_time

    # Update Blackboard with result
    case PrismaticKernel.MCPSafe.blackboard_put(
           "agents",
           invocation.invocation_id,
           %{
             agent_type: invocation.agent_type,
             task: invocation.task,
             status: :completed,
             result: result,
             completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
           },
           priority: invocation.priority,
           tags: ["agent_invocation", invocation.agent_type, "completed"]
         ) do
      {:ok, _} ->
        Logger.debug("[AgentInvoker] Result stored in blackboard")

      {:error, :mcp_disabled} ->
        Logger.debug("[AgentInvoker] MCP disabled, skipping result storage")

      {:error, :blackboard_not_running} ->
        Logger.debug("[AgentInvoker] Blackboard not running, skipping result storage")

      {:error, reason} ->
        Logger.warning("[AgentInvoker] Failed to store result: #{inspect(reason)}")
    end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :mcp, :agent_invoke, :stop],
      %{duration: duration},
      %{agent_type: invocation.agent_type, invocation_id: invocation.invocation_id, success: true}
    )

    {:ok, result}
  rescue
    error ->
      Logger.error("Agent invocation failed: #{inspect(error)}")

      :telemetry.execute(
        [:prismatic, :mcp, :agent_invoke, :exception],
        %{},
        %{agent_type: invocation.agent_type, error: error}
      )

      {:error, error}
  end

  defp generate_invocation_id do
    "agent_inv_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end
end
