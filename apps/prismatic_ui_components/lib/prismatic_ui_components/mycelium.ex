defmodule PrismaticUiComponents.Mycelium do
  @moduledoc """
  Mycelium Network Integration Layer

  The mycelium layer provides the neural network that connects UI components
  to the full Prismatic platform ecosystem, enabling:

  - Real-time data integration from OSINT adapters
  - Agent coordination and orchestration
  - Cross-system data flows and synchronization
  - Live dashboard updates and event streaming
  - Platform-wide state management

  This module implements the "mycelialized" integration that transforms
  static UI components into living, breathing parts of the intelligence
  ecosystem.
  """

  use GenServer

  alias PrismaticUiComponents.Mycelium.{
    DataStreamer,
    AgentCoordinator,
    PlatformConnector,
    EventBus,
    StateManager
  }

  @doc """
  Start the mycelium network integration system.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Connect a UI component to the mycelium network.
  """
  def connect_component(component_id, component_type, options \\ %{}) do
    GenServer.call(__MODULE__, {:connect_component, component_id, component_type, options})
  end

  @doc """
  Disconnect a UI component from the mycelium network.
  """
  def disconnect_component(component_id) do
    GenServer.call(__MODULE__, {:disconnect_component, component_id})
  end

  @doc """
  Get real-time data stream for a component.
  """
  def get_data_stream(component_id, data_type) do
    GenServer.call(__MODULE__, {:get_data_stream, component_id, data_type})
  end

  @doc """
  Trigger agent coordination for a component action.
  """
  def trigger_agent_action(component_id, action, params) do
    GenServer.call(__MODULE__, {:trigger_agent_action, component_id, action, params})
  end

  @doc """
  Subscribe to platform events for a component.
  """
  def subscribe_to_events(component_id, event_types) do
    GenServer.call(__MODULE__, {:subscribe_events, component_id, event_types})
  end

  # Server Implementation

  @impl true
  def init(opts) do
    state = %{
      connected_components: %{},
      data_streams: %{},
      event_subscriptions: %{},
      platform_connections: %{},
      opts: opts
    }

    # Start subsystems
    {:ok, _} = DataStreamer.start_link()
    {:ok, _} = AgentCoordinator.start_link()
    {:ok, _} = PlatformConnector.start_link()
    {:ok, _} = EventBus.start_link()
    {:ok, _} = StateManager.start_link()

    {:ok, state}
  end

  @impl true
  def handle_call({:connect_component, component_id, component_type, options}, _from, state) do
    case do_connect_component(component_id, component_type, options, state) do
      {:ok, updated_state} ->
        {:reply, {:ok, :connected}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:disconnect_component, component_id}, _from, state) do
    updated_state = do_disconnect_component(component_id, state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:get_data_stream, component_id, data_type}, _from, state) do
    case do_get_data_stream(component_id, data_type, state) do
      {:ok, stream} -> {:reply, {:ok, stream}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:trigger_agent_action, component_id, action, params}, _from, state) do
    result = do_trigger_agent_action(component_id, action, params, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:subscribe_events, component_id, event_types}, _from, state) do
    updated_state = do_subscribe_events(component_id, event_types, state)
    {:reply, :ok, updated_state}
  end

  # Private Implementation

  defp do_connect_component(component_id, component_type, options, state) do
    try do
      # Create component connection profile
      connection_profile = %{
        id: component_id,
        type: component_type,
        connected_at: DateTime.utc_now(),
        options: options,
        data_sources: determine_data_sources(component_type),
        agents: determine_required_agents(component_type),
        events: determine_event_subscriptions(component_type)
      }

      # Establish data streams
      data_streams = setup_data_streams(connection_profile)

      # Configure agent coordination
      _agent_config = setup_agent_coordination(connection_profile)

      # Subscribe to platform events
      event_subscriptions = setup_event_subscriptions(connection_profile)

      # Update state
      updated_state = state
                      |> put_in([:connected_components, component_id], connection_profile)
                      |> put_in([:data_streams, component_id], data_streams)
                      |> put_in([:event_subscriptions, component_id], event_subscriptions)

      {:ok, updated_state}
    rescue
      error -> {:error, error}
    end
  end

  defp do_disconnect_component(component_id, state) do
    # Clean up data streams
    if streams = get_in(state, [:data_streams, component_id]) do
      DataStreamer.cleanup_streams(streams)
    end

    # Clean up event subscriptions
    if subscriptions = get_in(state, [:event_subscriptions, component_id]) do
      EventBus.unsubscribe_all(subscriptions)
    end

    # Remove from state
    state
    |> update_in([:connected_components], &Map.delete(&1, component_id))
    |> update_in([:data_streams], &Map.delete(&1, component_id))
    |> update_in([:event_subscriptions], &Map.delete(&1, component_id))
  end

  defp do_get_data_stream(component_id, data_type, state) do
    case get_in(state, [:data_streams, component_id]) do
      nil ->
        {:error, :component_not_connected}

      streams ->
        case Map.get(streams, data_type) do
          nil -> {:error, :stream_not_available}
          stream -> {:ok, stream}
        end
    end
  end

  defp do_trigger_agent_action(component_id, action, params, state) do
    case get_in(state, [:connected_components, component_id]) do
      nil ->
        {:error, :component_not_connected}

      component ->
        AgentCoordinator.trigger_action(component.type, action, params)
    end
  end

  defp do_subscribe_events(component_id, event_types, state) do
    existing = get_in(state, [:event_subscriptions, component_id]) || []
    new_subscriptions = EventBus.subscribe(component_id, event_types)
    updated_subscriptions = existing ++ new_subscriptions

    put_in(state, [:event_subscriptions, component_id], updated_subscriptions)
  end

  # Component Type Configurations

  defp determine_data_sources(component_type) do
    case component_type do
      "SecurityRatingCard" ->
        [
          "perimeter_security_ratings",
          "compliance_assessments",
          "vulnerability_scans"
        ]

      "IntelligenceGrid" ->
        [
          "threat_intelligence_feed",
          "osint_indicators",
          "malware_signatures",
          "ip_reputation_data"
        ]

      "RiskHeatmap" ->
        [
          "risk_assessments",
          "attack_surface_data",
          "vulnerability_metrics",
          "compliance_scores"
        ]

      "NetworkGraph" ->
        [
          "network_topology",
          "entity_relationships",
          "attack_paths",
          "infrastructure_mapping"
        ]

      _ ->
        ["general_intelligence_feed"]
    end
  end

  defp determine_required_agents(component_type) do
    case component_type do
      "SecurityRatingCard" ->
        [
          "perimeter-security-analyst",
          "compliance-assessor",
          "vulnerability-scanner"
        ]

      "IntelligenceGrid" ->
        [
          "osint-coordinator",
          "threat-intel-analyst",
          "indicator-enricher"
        ]

      "RiskHeatmap" ->
        [
          "risk-assessor",
          "vulnerability-analyzer",
          "attack-surface-mapper"
        ]

      "NetworkGraph" ->
        [
          "network-mapper",
          "relationship-analyzer",
          "attack-path-finder"
        ]

      _ ->
        ["general-intelligence-coordinator"]
    end
  end

  defp determine_event_subscriptions(component_type) do
    base_events = [
      "platform.component.update",
      "platform.data.refresh",
      "platform.agent.status_change"
    ]

    component_specific = case component_type do
      "SecurityRatingCard" ->
        [
          "security.rating.updated",
          "compliance.assessment.complete",
          "vulnerability.scan.complete"
        ]

      "IntelligenceGrid" ->
        [
          "intelligence.indicator.new",
          "threat.feed.updated",
          "osint.data.enriched"
        ]

      "RiskHeatmap" ->
        [
          "risk.assessment.updated",
          "attack_surface.changed",
          "vulnerability.severity.changed"
        ]

      "NetworkGraph" ->
        [
          "network.topology.updated",
          "entity.relationship.discovered",
          "attack_path.identified"
        ]

      _ ->
        []
    end

    base_events ++ component_specific
  end

  defp setup_data_streams(connection_profile) do
    connection_profile.data_sources
    |> Enum.into(%{}, fn source ->
      stream_id = "#{connection_profile.id}_#{source}"
      stream_config = %{
        id: stream_id,
        source: source,
        component_id: connection_profile.id,
        refresh_interval: get_refresh_interval(source),
        buffer_size: get_buffer_size(source)
      }

      {:ok, stream} = DataStreamer.create_stream(stream_config)
      {source, stream}
    end)
  end

  defp setup_agent_coordination(connection_profile) do
    connection_profile.agents
    |> Enum.map(fn agent_name ->
      AgentCoordinator.register_component_agent(connection_profile.id, agent_name)
    end)
  end

  defp setup_event_subscriptions(connection_profile) do
    EventBus.subscribe(connection_profile.id, connection_profile.events)
  end

  defp get_refresh_interval(source) do
    case source do
      "threat_intelligence_feed" -> :timer.seconds(30)
      "osint_indicators" -> :timer.seconds(60)
      "perimeter_security_ratings" -> :timer.minutes(5)
      "network_topology" -> :timer.minutes(10)
      _ -> :timer.minutes(1)
    end
  end

  defp get_buffer_size(source) do
    case source do
      "threat_intelligence_feed" -> 1000
      "osint_indicators" -> 500
      _ -> 100
    end
  end
end