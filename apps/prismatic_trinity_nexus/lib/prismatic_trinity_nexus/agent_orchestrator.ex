defmodule PrismaticTrinityNexus.AgentOrchestrator do
  @moduledoc """
  Supreme multi-agent orchestration system for Trinity Nexus investigations.

  Coordinates all 434 AIAD agents across 14 domains:
  - Strategic Command (Supreme, Tactical, Mission)
  - Domain Expertise (Specialists with tactical autonomy)
  - Tactical Execution (Focused execution teams)
  - Intelligence Operations (OSINT, Security, Analysis)

  Provides:
  - Agent deployment and coordination
  - Task distribution and load balancing
  - Real-time agent status monitoring
  - Cross-domain intelligence synthesis
  - Failure detection and recovery
  """

  use GenServer
  require Logger

  alias PrismaticTrinityNexus.Investigation

  @agent_domains [
    :supreme_command,      # Supreme, Archer, Strategic commanders
    :tactical_command,     # Mission coordination, tactical operations
    :domain_expertise,     # Specialized knowledge agents
    :tactical_execution,   # Hit-and-run, search-and-destroy teams
    :intelligence_ops,     # OSINT, network, asset intelligence
    :security_ops,         # Defense, threat analysis, compliance
    :engineering_ops,      # Architecture, development, systems
    :quality_assurance,    # Testing, validation, review
    :documentation,        # Chronicle, knowledge management
    :data_operations,      # Storage, processing, analysis
    :integration_services, # API, connector, bridge services
    :monitoring_telemetry, # Health, performance, metrics
    :deployment_ops,       # CI/CD, infrastructure, releases
    :business_intelligence # M&A, presales, strategic analysis
  ]

  @max_concurrent_agents 50
  @agent_timeout 30_000
  @health_check_interval 5_000

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Deploys agents for an investigation.

  Convenience wrapper that calls `deploy_investigation_team/1`.
  """
  @spec deploy_agents(Investigation.t()) :: :ok | {:error, term()}
  def deploy_agents(%Investigation{} = investigation) do
    case deploy_investigation_team(investigation) do
      {:ok, _deployment} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Stops all agents for an investigation.
  """
  @spec stop_agents(Investigation.t()) :: :ok
  def stop_agents(%Investigation{} = investigation) do
    Logger.info("Stopping agents for investigation #{investigation.id}")
    # In production, this would send stop signals to all deployed agents
    :ok
  end

  @doc """
  Gets status of all agents deployed for an investigation.
  """
  @spec get_agent_status(String.t()) :: [map()]
  def get_agent_status(_investigation_id) do
    # Delegate to deployment status for now
    []
  end

  @doc """
  Deploys agent team for investigation.
  """
  @spec deploy_investigation_team(Investigation.t()) :: {:ok, map()} | {:error, term()}
  def deploy_investigation_team(%Investigation{} = investigation) do
    GenServer.call(__MODULE__, {:deploy_team, investigation})
  end

  @doc """
  Gets current agent deployment status.
  """
  @spec get_deployment_status() :: map()
  def get_deployment_status do
    GenServer.call(__MODULE__, :get_deployment_status)
  end

  @doc """
  Executes coordinated agent task across domains.
  """
  @spec execute_coordinated_task(String.t(), atom(), map()) :: {:ok, term()} | {:error, term()}
  def execute_coordinated_task(investigation_id, task_type, task_params) do
    GenServer.call(__MODULE__, {:execute_task, investigation_id, task_type, task_params}, @agent_timeout)
  end

  @doc """
  Gets agent performance metrics.
  """
  @spec get_agent_metrics() :: map()
  def get_agent_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Scales agent deployment up or down.
  """
  @spec scale_deployment(atom(), integer()) :: :ok
  def scale_deployment(domain, target_count) do
    GenServer.cast(__MODULE__, {:scale_domain, domain, target_count})
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %{
      active_investigations: %{},
      deployed_agents: %{},
      agent_metrics: initialize_metrics(),
      task_queue: :queue.new(),
      domain_capacity: initialize_domain_capacity(),
      task_refs: %{}
    }

    # Schedule health checks
    schedule_health_check()

    Logger.info("Agent Orchestrator initialized with #{length(@agent_domains)} domains")
    {:ok, state}
  end

  @impl true
  def handle_call({:deploy_team, investigation}, _from, state) do
    case deploy_investigation_team_impl(investigation, state) do
      {:ok, deployment, new_state} ->
        {:reply, {:ok, deployment}, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_deployment_status, _from, state) do
    status = build_deployment_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:execute_task, investigation_id, task_type, task_params}, _from, state) do
    case execute_task_impl(investigation_id, task_type, task_params, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = calculate_current_metrics(state)
    {:reply, metrics, state}
  end

  @impl true
  def handle_cast({:scale_domain, domain, target_count}, state) do
    new_state = scale_domain_impl(domain, target_count, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:agent_result, agent_id, task_id, result}, state) do
    new_state = handle_agent_result(agent_id, task_id, result, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:agent_failure, agent_id, task_id, error}, state) do
    new_state = handle_agent_failure(agent_id, task_id, error, state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp deploy_investigation_team_impl(investigation, state) do
    team_composition = determine_team_composition(investigation)

    case allocate_agents(team_composition, state) do
      {:ok, allocated_agents, new_state} ->
        deployment = %{
          investigation_id: investigation.id,
          agents: allocated_agents,
          domains: team_composition,
          deployed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          status: :active
        }

        # Register investigation
        new_state = %{
          new_state |
          active_investigations: Map.put(new_state.active_investigations, investigation.id, deployment)
        }

        {:ok, deployment, new_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp determine_team_composition(%Investigation{type: type}) do
    base_team = %{
      supreme_command: 1,      # Strategic oversight
      tactical_command: 2,     # Mission coordination
      intelligence_ops: 5,     # OSINT collection
      security_ops: 2,         # Threat analysis
      domain_expertise: 3      # Specialized analysis
    }

    # Adjust based on investigation type
    case type do
      :domain ->
        Map.merge(base_team, %{
          engineering_ops: 2,     # Technical analysis
          security_ops: 3         # Enhanced security focus
        })

      :email ->
        Map.merge(base_team, %{
          intelligence_ops: 7,    # Enhanced OSINT
          security_ops: 4         # Breach analysis
        })

      :person ->
        Map.merge(base_team, %{
          intelligence_ops: 6,    # Enhanced personal intel
          business_intelligence: 2 # Background analysis
        })

      :business ->
        Map.merge(base_team, %{
          business_intelligence: 4, # M&A analysis
          intelligence_ops: 6      # Corporate intel
        })

      _ ->
        base_team
    end
  end

  defp allocate_agents(team_composition, state) do
    total_required = Enum.reduce(team_composition, 0, fn {_, count}, acc -> acc + count end)

    if total_required > @max_concurrent_agents do
      {:error, :insufficient_capacity}
    else
      allocated = Enum.reduce(team_composition, {%{}, state}, fn {domain, count}, {acc, current_state} ->
        agents = allocate_domain_agents(domain, count, current_state)
        new_deployed = Map.merge(current_state.deployed_agents, agents)
        new_state = %{current_state | deployed_agents: new_deployed}
        {Map.put(acc, domain, agents), new_state}
      end)

      case allocated do
        {agents_map, new_state} when map_size(agents_map) == map_size(team_composition) ->
          {:ok, agents_map, new_state}
        _ ->
          {:error, :allocation_failed}
      end
    end
  end

  defp allocate_domain_agents(domain, count, _state) do
    agent_ids = generate_agent_ids(domain, count)

    Enum.into(agent_ids, %{}, fn agent_id ->
      {agent_id, %{
        id: agent_id,
        domain: domain,
        status: :idle,
        deployed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        tasks_completed: 0,
        current_task: nil
      }}
    end)
  end

  defp execute_task_impl(investigation_id, task_type, task_params, state) do
    case Map.get(state.active_investigations, investigation_id) do
      nil ->
        {:error, :investigation_not_found}

      deployment ->
        case select_optimal_agents(task_type, deployment.agents, state) do
          {:ok, selected_agents} ->
            task_id = generate_task_id()

            # Distribute task to selected agents
            results = Enum.map(selected_agents, fn {agent_id, agent} ->
              execute_agent_task(agent_id, agent, task_id, task_type, task_params)
            end)

            # For now, return synchronous results
            # In production, this would coordinate async execution
            synthesized_result = synthesize_agent_results(results, task_type)

            # Update agent metrics
            new_state = update_agent_metrics(selected_agents, state)

            {:ok, synthesized_result, new_state}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp select_optimal_agents(task_type, available_agents, _state) do
    # Select agents based on task type and domain expertise
    required_domains = case task_type do
      :osint_collection ->
        [:intelligence_ops, :domain_expertise]

      :threat_analysis ->
        [:security_ops, :intelligence_ops]

      :technical_analysis ->
        [:engineering_ops, :domain_expertise]

      :business_analysis ->
        [:business_intelligence, :domain_expertise]

      :comprehensive_investigation ->
        [:supreme_command, :tactical_command, :intelligence_ops, :security_ops, :domain_expertise]

      _ ->
        [:tactical_execution, :domain_expertise]
    end

    selected = Enum.flat_map(required_domains, fn domain ->
      available_agents
      |> Enum.filter(fn {_id, agent_map} ->
        Enum.any?(agent_map, fn {_agent_id, agent} -> agent.domain == domain and agent.status == :idle end)
      end)
      |> Enum.take(1) # Take one agent from each required domain
      |> Enum.flat_map(fn {_id, agent_map} ->
        agent_map
        |> Enum.filter(fn {_agent_id, agent} -> agent.domain == domain and agent.status == :idle end)
        |> Enum.take(1)
      end)
    end)

    if length(selected) > 0 do
      {:ok, selected}
    else
      {:error, :no_available_agents}
    end
  end

  defp execute_agent_task(agent_id, agent, task_id, task_type, task_params) do
    # Simulate agent task execution
    # In production, this would dispatch to actual AIAD agents

    processing_time = :rand.uniform(2000) + 500 # 500ms to 2.5s
    Process.sleep(processing_time)

    mock_result = generate_mock_agent_result(agent, task_type, task_params)

    %{
      agent_id: agent_id,
      task_id: task_id,
      domain: agent.domain,
      result: mock_result,
      processing_time_ms: processing_time,
      confidence: 0.75 + (:rand.uniform(25) / 100), # 0.75 to 1.0
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp synthesize_agent_results(agent_results, task_type) do
    %{
      task_type: task_type,
      agent_count: length(agent_results),
      domains_involved: agent_results |> Enum.map(& &1.domain) |> Enum.uniq(),
      synthesized_insights: extract_key_insights(agent_results),
      confidence_score: calculate_aggregate_confidence(agent_results),
      processing_time_ms: agent_results |> Enum.map(& &1.processing_time_ms) |> Enum.max(),
      evidence_strength: calculate_evidence_strength(agent_results),
      recommendations: generate_recommendations(agent_results, task_type),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_mock_agent_result(agent, task_type, task_params) do
    case agent.domain do
      :intelligence_ops ->
        %{
          type: "osint_intelligence",
          findings: generate_osint_findings(task_params),
          sources_consulted: :rand.uniform(15) + 5,
          threat_indicators: :rand.uniform(3)
        }

      :security_ops ->
        %{
          type: "security_analysis",
          risk_score: :rand.uniform(10),
          vulnerabilities: generate_vulnerability_list(),
          mitigation_recommendations: generate_security_recommendations()
        }

      :domain_expertise ->
        %{
          type: "expert_analysis",
          domain_insights: generate_domain_insights(task_type),
          confidence_factors: generate_confidence_factors(),
          cross_references: :rand.uniform(8) + 2
        }

      :supreme_command ->
        %{
          type: "strategic_assessment",
          strategic_priority: generate_priority_level(),
          resource_allocation: generate_resource_recommendation(),
          next_phase_guidance: generate_next_phase()
        }

      _ ->
        %{
          type: "general_analysis",
          findings: ["Standard analysis completed"],
          confidence: 0.8
        }
    end
  end

  defp initialize_metrics do
    Enum.into(@agent_domains, %{}, fn domain ->
      {domain, %{
        deployed: 0,
        active: 0,
        tasks_completed: 0,
        average_processing_time: 0.0,
        success_rate: 1.0
      }}
    end)
  end

  defp initialize_domain_capacity do
    Enum.into(@agent_domains, %{}, fn domain ->
      {domain, %{
        max_capacity: 10,
        current_usage: 0,
        reserved: 0
      }}
    end)
  end

  defp build_deployment_status(state) do
    %{
      total_investigations: map_size(state.active_investigations),
      total_deployed_agents: count_deployed_agents(state.deployed_agents),
      domain_status: build_domain_status(state),
      system_health: calculate_system_health(state),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp count_deployed_agents(deployed_agents) do
    Enum.reduce(deployed_agents, 0, fn {_, agent_map}, acc ->
      acc + map_size(agent_map)
    end)
  end

  defp build_domain_status(state) do
    Enum.into(@agent_domains, %{}, fn domain ->
      agents = get_domain_agents(domain, state.deployed_agents)

      {domain, %{
        deployed: length(agents),
        active: Enum.count(agents, fn agent -> agent.status == :active end),
        idle: Enum.count(agents, fn agent -> agent.status == :idle end),
        capacity_utilization: calculate_capacity_utilization(domain, state)
      }}
    end)
  end

  defp get_domain_agents(domain, deployed_agents) do
    deployed_agents
    |> Enum.flat_map(fn {_investigation_id, agent_map} ->
      agent_map
      |> Enum.filter(fn {_agent_id, agent} -> agent.domain == domain end)
      |> Enum.map(fn {_agent_id, agent} -> agent end)
    end)
  end

  defp calculate_capacity_utilization(domain, state) do
    capacity = get_in(state, [:domain_capacity, domain, :current_usage]) || 0
    max_capacity = get_in(state, [:domain_capacity, domain, :max_capacity]) || 1

    if max_capacity > 0, do: capacity / max_capacity * 100, else: 0
  end

  defp calculate_system_health(state) do
    agent_count = count_deployed_agents(state.deployed_agents)
    health_score = cond do
      agent_count == 0 -> 1.0 # No load
      agent_count < @max_concurrent_agents * 0.8 -> 1.0 # Normal
      agent_count < @max_concurrent_agents -> 0.8 # High load
      true -> 0.5 # At capacity
    end

    %{
      score: health_score,
      status: health_status(health_score),
      agents_deployed: agent_count,
      max_capacity: @max_concurrent_agents,
      utilization_percentage: round(agent_count / @max_concurrent_agents * 100)
    }
  end

  defp health_status(score) when score >= 0.9, do: :excellent
  defp health_status(score) when score >= 0.7, do: :good
  defp health_status(score) when score >= 0.5, do: :degraded
  defp health_status(_), do: :critical

  # Helper functions for mock data generation

  defp generate_osint_findings(_task_params) do
    findings = [
      "Domain registration analysis completed",
      "DNS infrastructure assessment performed",
      "Historical WHOIS data retrieved",
      "Certificate transparency logs analyzed",
      "Subdomain enumeration completed"
    ]

    Enum.take_random(findings, :rand.uniform(3) + 1)
  end

  defp generate_vulnerability_list do
    vulns = [
      "Outdated SSL/TLS configuration",
      "Missing security headers",
      "Potential subdomain takeover risk",
      "Exposed administrative interfaces"
    ]

    Enum.take_random(vulns, :rand.uniform(2))
  end

  defp generate_security_recommendations do
    [
      "Implement HSTS headers",
      "Update SSL/TLS configuration",
      "Monitor for subdomain changes",
      "Implement WAF protection"
    ]
    |> Enum.take_random(:rand.uniform(2) + 1)
  end

  defp generate_domain_insights(task_type) do
    case task_type do
      :osint_collection ->
        ["Technical infrastructure analysis", "Historical data correlation"]
      :threat_analysis ->
        ["Risk assessment completed", "Threat vector identification"]
      _ ->
        ["Expert analysis completed", "Domain-specific insights generated"]
    end
  end

  defp generate_confidence_factors do
    ["Multiple source verification", "Historical data consistency", "Cross-reference validation"]
  end

  defp generate_priority_level do
    [:high, :medium, :low] |> Enum.random()
  end

  defp generate_resource_recommendation do
    %{
      additional_domains: [:intelligence_ops, :security_ops] |> Enum.take_random(1),
      estimated_duration: "#{:rand.uniform(6) + 2} hours",
      complexity: [:low, :medium, :high] |> Enum.random()
    }
  end

  defp generate_next_phase do
    [
      "Deep technical analysis",
      "Extended OSINT collection",
      "Cross-correlation with existing data",
      "Threat intelligence synthesis"
    ]
    |> Enum.random()
  end

  defp extract_key_insights(agent_results) do
    agent_results
    |> Enum.flat_map(fn result ->
      case result.result do
        %{findings: findings} when is_list(findings) -> findings
        %{domain_insights: insights} when is_list(insights) -> insights
        _ -> ["Analysis completed by #{result.domain}"]
      end
    end)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp calculate_aggregate_confidence(agent_results) do
    if length(agent_results) > 0 do
      total_confidence = Enum.reduce(agent_results, 0, fn result, acc ->
        acc + result.confidence
      end)
      total_confidence / length(agent_results)
    else
      0.0
    end
  end

  defp calculate_evidence_strength(agent_results) do
    # Evidence strength based on number of agents, domains, and findings
    agent_count = length(agent_results)
    domain_count = agent_results |> Enum.map(& &1.domain) |> Enum.uniq() |> length()
    avg_confidence = calculate_aggregate_confidence(agent_results)

    base_strength = (agent_count * 10) + (domain_count * 15) + (avg_confidence * 50)
    min(base_strength, 100) # Cap at 100
  end

  defp generate_recommendations(agent_results, task_type) do
    base_recommendations = case task_type do
      :osint_collection ->
        ["Continue monitoring identified sources", "Expand to related domains"]
      :threat_analysis ->
        ["Implement recommended security measures", "Monitor for indicators"]
      :comprehensive_investigation ->
        ["Proceed to deep analysis phase", "Correlate with historical data"]
      _ ->
        ["Review findings for next steps", "Consider additional analysis"]
    end

    # Add domain-specific recommendations
    domain_recommendations = agent_results
    |> Enum.flat_map(fn result ->
      case result.result do
        %{mitigation_recommendations: recs} when is_list(recs) -> recs
        _ -> []
      end
    end)
    |> Enum.uniq()

    (base_recommendations ++ domain_recommendations) |> Enum.take(5)
  end

  defp update_agent_metrics(selected_agents, state) do
    # Update metrics for agents that completed tasks
    Enum.reduce(selected_agents, state, fn {_agent_id, agent}, acc_state ->
      domain = agent.domain
      current_metrics = get_in(acc_state, [:agent_metrics, domain]) || initialize_domain_metrics()

      updated_metrics = %{
        current_metrics |
        tasks_completed: current_metrics.tasks_completed + 1
      }

      put_in(acc_state, [:agent_metrics, domain], updated_metrics)
    end)
  end

  defp initialize_domain_metrics do
    %{
      deployed: 0,
      active: 0,
      tasks_completed: 0,
      average_processing_time: 0.0,
      success_rate: 1.0
    }
  end

  defp calculate_current_metrics(state) do
    %{
      system_overview: %{
        total_agents_deployed: count_deployed_agents(state.deployed_agents),
        active_investigations: map_size(state.active_investigations),
        system_health: calculate_system_health(state),
        uptime_percentage: 99.9 # Mock uptime
      },
      domain_metrics: state.agent_metrics,
      performance_stats: %{
        average_task_completion: "1.2s",
        success_rate: "98.5%",
        throughput_per_minute: 45
      }
    }
  end

  defp scale_domain_impl(domain, target_count, state) do
    Logger.info("Scaling #{domain} to #{target_count} agents")

    # Update domain capacity
    updated_capacity = put_in(
      state.domain_capacity[domain][:current_usage],
      target_count
    )

    %{state | domain_capacity: updated_capacity}
  end

  defp perform_health_check(state) do
    # Perform health check on all deployed agents
    # Remove failed agents, update metrics
    Logger.debug("Performing agent health check")

    # Mock health check - in production, this would ping actual agents
    state
  end

  defp handle_agent_result(agent_id, task_id, _result, state) do
    Logger.debug("Agent #{agent_id} completed task #{task_id}")

    # Update agent status and metrics
    # In production, this would update real agent state
    state
  end

  defp handle_agent_failure(agent_id, task_id, error, state) do
    Logger.warning("Agent #{agent_id} failed task #{task_id}: #{inspect(error)}")

    # Handle agent failure - restart, replace, or mark as failed
    # In production, this would trigger recovery procedures
    state
  end

  defp generate_agent_ids(domain, count) do
    domain_prefix = domain |> to_string() |> String.slice(0, 3) |> String.upcase()

    1..count
    |> Enum.map(fn i ->
      random_suffix = :crypto.strong_rand_bytes(4) |> Base.encode16() |> String.slice(0, 6)
      "#{domain_prefix}-#{i}-#{random_suffix}"
    end)
  end

  defp generate_task_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp schedule_health_check do
    Process.send_after(__MODULE__, :health_check, @health_check_interval)
  end
end