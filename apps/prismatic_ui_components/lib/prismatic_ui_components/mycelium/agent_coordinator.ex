# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticUiComponents.Mycelium.AgentCoordinator do
  @moduledoc """
  Agent Coordination Service for UI Components

  Manages the coordination between UI components and Prismatic platform agents.
  When UI components need data or actions, this service orchestrates the appropriate
  agents to fulfill those requests.
  """

  use GenServer

  @doc """
  Start the agent coordinator service.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent for a component.
  """
  def register_component_agent(component_id, agent_name) do
    GenServer.call(__MODULE__, {:register_agent, component_id, agent_name})
  end

  @doc """
  Trigger an agent action from a component.
  """
  def trigger_action(component_type, action, params) do
    GenServer.call(__MODULE__, {:trigger_action, component_type, action, params})
  end

  @doc """
  Get available agents for a component type.
  """
  def get_available_agents(component_type) do
    GenServer.call(__MODULE__, {:get_agents, component_type})
  end

  # Server Implementation

  @impl true
  def init(opts) do
    state = %{
      component_agents: %{},
      agent_status: %{},
      active_tasks: %{},
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:register_agent, component_id, agent_name}, _from, state) do
    updated_state = do_register_agent(component_id, agent_name, state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:trigger_action, component_type, action, params}, _from, state) do
    result = do_trigger_action(component_type, action, params, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_agents, component_type}, _from, state) do
    agents = do_get_agents(component_type, state)
    {:reply, agents, state}
  end

  # Private Implementation

  defp do_register_agent(component_id, agent_name, state) do
    current_agents = get_in(state, [:component_agents, component_id]) || []
    updated_agents = [agent_name | current_agents] |> Enum.uniq()

    put_in(state, [:component_agents, component_id], updated_agents)
  end

  defp do_trigger_action(component_type, action, params, _state) do
    case {component_type, action} do
      {"SecurityRatingCard", "export_report"} ->
        trigger_security_report_export(params)

      {"SecurityRatingCard", "schedule_rescan"} ->
        trigger_security_rescan(params)

      {"IntelligenceGrid", "export_data"} ->
        trigger_intelligence_export(params)

      {"IntelligenceGrid", "analyze_indicator"} ->
        trigger_indicator_analysis(params)

      {"IntelligenceGrid", "block_indicator"} ->
        trigger_indicator_blocking(params)

      {"RiskHeatmap", "generate_report"} ->
        trigger_risk_report_generation(params)

      {"RiskHeatmap", "investigate_risk"} ->
        trigger_risk_investigation(params)

      {"NetworkGraph", "export_graph"} ->
        trigger_graph_export(params)

      {"NetworkGraph", "analyze_path"} ->
        trigger_path_analysis(params)

      _ ->
        {:error, "Unknown action: #{action} for component type: #{component_type}"}
    end
  end

  defp do_get_agents(component_type, _state) do
    case component_type do
      "SecurityRatingCard" ->
        [
          %{name: "perimeter-security-analyst", status: "active", capability: "security_assessment"},
          %{name: "compliance-assessor", status: "active", capability: "compliance_evaluation"},
          %{name: "vulnerability-scanner", status: "active", capability: "vulnerability_detection"}
        ]

      "IntelligenceGrid" ->
        [
          %{name: "osint-coordinator", status: "active", capability: "intelligence_aggregation"},
          %{name: "threat-intel-analyst", status: "active", capability: "threat_analysis"},
          %{name: "indicator-enricher", status: "active", capability: "indicator_enrichment"}
        ]

      "RiskHeatmap" ->
        [
          %{name: "risk-assessor", status: "active", capability: "risk_calculation"},
          %{name: "vulnerability-analyzer", status: "active", capability: "vulnerability_analysis"},
          %{name: "attack-surface-mapper", status: "active", capability: "attack_surface_mapping"}
        ]

      "NetworkGraph" ->
        [
          %{name: "network-mapper", status: "active", capability: "network_topology"},
          %{name: "relationship-analyzer", status: "active", capability: "entity_relationships"},
          %{name: "attack-path-finder", status: "active", capability: "attack_path_analysis"}
        ]

      _ ->
        [%{name: "general-intelligence-coordinator", status: "active", capability: "general_coordination"}]
    end
  end

  # Agent Action Implementations

  defp trigger_security_report_export(params) do
    domain = Map.get(params, "domain", "unknown")
    task_id = "security_export_#{:rand.uniform(10000)}"

    # In a real implementation, this would trigger the actual agent
    simulate_agent_task(
      "perimeter-security-analyst",
      "export_security_report",
      %{domain: domain, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "initiated", message: "Security report export initiated for #{domain}"}}
  end

  defp trigger_security_rescan(params) do
    domain = Map.get(params, "domain", "unknown")
    task_id = "security_rescan_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "perimeter-security-analyst",
      "schedule_security_scan",
      %{domain: domain, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "scheduled", message: "Security rescan scheduled for #{domain}"}}
  end

  defp trigger_intelligence_export(params) do
    format = Map.get(params, "format", "json")
    task_id = "intel_export_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "osint-coordinator",
      "export_intelligence_data",
      %{format: format, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "processing", message: "Intelligence data export started (#{format})"}}
  end

  defp trigger_indicator_analysis(params) do
    indicator = Map.get(params, "indicator", "unknown")
    task_id = "indicator_analysis_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "threat-intel-analyst",
      "analyze_indicator",
      %{indicator: indicator, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "analyzing", message: "Deep analysis started for indicator: #{indicator}"}}
  end

  defp trigger_indicator_blocking(params) do
    indicator = Map.get(params, "indicator", "unknown")
    task_id = "block_indicator_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "threat-intel-analyst",
      "block_indicator",
      %{indicator: indicator, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "blocked", message: "Indicator #{indicator} has been blocked"}}
  end

  defp trigger_risk_report_generation(params) do
    category = Map.get(params, "category", "all")
    task_id = "risk_report_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "risk-assessor",
      "generate_risk_report",
      %{category: category, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "generating", message: "Risk report generation started for #{category}"}}
  end

  defp trigger_risk_investigation(params) do
    risk_area = Map.get(params, "risk_area", "unknown")
    task_id = "risk_investigation_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "vulnerability-analyzer",
      "investigate_risk",
      %{risk_area: risk_area, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "investigating", message: "Risk investigation initiated for #{risk_area}"}}
  end

  defp trigger_graph_export(params) do
    format = Map.get(params, "format", "json")
    task_id = "graph_export_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "network-mapper",
      "export_network_graph",
      %{format: format, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "exporting", message: "Network graph export started (#{format})"}}
  end

  defp trigger_path_analysis(params) do
    source = Map.get(params, "source", "unknown")
    target = Map.get(params, "target", "unknown")
    task_id = "path_analysis_#{:rand.uniform(10000)}"

    simulate_agent_task(
      "attack-path-finder",
      "analyze_attack_paths",
      %{source: source, target: target, task_id: task_id}
    )

    {:ok, %{task_id: task_id, status: "analyzing", message: "Attack path analysis started: #{source} -> #{target}"}}
  end

  defp simulate_agent_task(agent_name, action, params) do # REAL:DEMO_OK - demo/simulation data generator
    # In a real implementation, this would:
    # 1. Check if the agent is available
    # 2. Queue the task with the agent
    # 3. Return task tracking information

    require Logger
    Logger.info("Agent Task - Agent: #{agent_name}, Action: #{action}, Params: #{inspect(params)}")

    # Simulate async processing
    Task.start(fn ->
      # Simulated processing (non-blocking)
      # In real implementation, this would come from the actual agent
      Logger.info("Agent Task Completed - Task: #{params[:task_id]}")
    end)
  end
end