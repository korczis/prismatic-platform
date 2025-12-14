defmodule Prismatic.Evolution.Coordination do
  @moduledoc """
  Evolution Engine coordination with AIAD agents and MCP blackboard.

  Provides seamless integration between the Evolution Engine and the broader
  AIAD ecosystem, enabling agent-triggered evolution cycles, shared state
  management, and coordinated improvement workflows.
  """

  require Logger
  use GenServer

  @type session_id :: String.t()
  @type coordination_state :: %{
          active_sessions: map(),
          agent_subscriptions: map(),
          blackboard_topics: [String.t()],
          telemetry_enabled: boolean()
        }

  @doc """
  Start the Evolution Coordination server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a coordinated evolution session.
  """
  @spec start_session(keyword()) :: {:ok, session_id()} | {:error, term()}
  def start_session(opts \\ []) do
    GenServer.call(__MODULE__, {:start_session, opts}, 30_000)
  end

  @doc """
  Trigger evolution from agent context.
  """
  @spec trigger_from_agent(String.t(), keyword()) :: {:ok, session_id()} | {:error, term()}
  def trigger_from_agent(agent_id, opts \\ []) do
    GenServer.call(__MODULE__, {:trigger_from_agent, agent_id, opts}, 30_000)
  end

  @doc """
  Subscribe agent to evolution events.
  """
  @spec subscribe_agent(String.t(), [String.t()]) :: :ok
  def subscribe_agent(agent_id, topics \\ ["all"]) do
    GenServer.call(__MODULE__, {:subscribe_agent, agent_id, topics}, 30_000)
  end

  @doc """
  Get current coordination status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  # ===========================================================================
  # GenServer Implementation
  # ===========================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("🔗 Evolution Coordination: Starting AIAD integration...")

    state = %{
      active_sessions: %{},
      agent_subscriptions: %{},
      blackboard_topics: [
        "mcp:evolution:session",
        "mcp:evolution:analysis",
        "mcp:evolution:execution",
        "mcp:evolution:validation",
        "mcp:evolution:complete"
      ],
      telemetry_enabled: Keyword.get(opts, :telemetry_enabled, true)
    }

    # Subscribe to MCP events
    subscribe_to_mcp_events(state.blackboard_topics)

    # Initialize telemetry
    if state.telemetry_enabled do
      initialize_telemetry()
    end

    Logger.info("🔗 Evolution Coordination: AIAD integration active")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:start_session, opts}, _from, state) do
    session_id = generate_session_id()

    session_data = %{
      id: session_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      triggered_by: Keyword.get(opts, :triggered_by, "manual"),
      mode: Keyword.get(opts, :mode, "full"),
      scope: Keyword.get(opts, :scope, ["all"]),
      options: opts,
      status: :initializing,
      agents_involved: [],
      blackboard_key: "evolution_session:#{session_id}"
    }

    # Create blackboard session
    create_blackboard_session(session_data)

    # Notify agents
    notify_evolution_start(session_data, state)

    # Update state
    updated_state = put_in(state.active_sessions[session_id], session_data)

    # Emit telemetry
    emit_telemetry([:evolution, :session, :started], %{session_id: session_id}, session_data)

    Logger.info("🔗 Evolution Session #{session_id} started with AIAD coordination")

    {:reply, {:ok, session_id}, updated_state}
  end

  @impl GenServer
  def handle_call({:trigger_from_agent, agent_id, opts}, _from, state) do
    Logger.info("🔗 Evolution triggered by agent: #{agent_id}")

    # Add triggering agent to options
    extended_opts = Keyword.merge(opts, triggered_by: "agent:#{agent_id}", agent_context: true)

    # Start coordinated session
    case start_coordinated_evolution(extended_opts) do
      {:ok, session_id} ->
        session_data = state.active_sessions[session_id]

        # Update session with agent context
        updated_session =
          session_data
          |> Map.put(:triggering_agent, agent_id)
          |> Map.update(:agents_involved, [agent_id], &[agent_id | &1])

        updated_state = put_in(state.active_sessions[session_id], updated_session)

        {:reply, {:ok, session_id}, updated_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:subscribe_agent, agent_id, topics}, _from, state) do
    Logger.debug("🔗 Agent #{agent_id} subscribing to evolution events: #{inspect(topics)}")

    subscription = %{
      agent_id: agent_id,
      topics: topics,
      subscribed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_state = put_in(state.agent_subscriptions[agent_id], subscription)

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      coordination_status: :active,
      active_sessions: map_size(state.active_sessions),
      subscribed_agents: map_size(state.agent_subscriptions),
      blackboard_topics: length(state.blackboard_topics),
      telemetry_enabled: state.telemetry_enabled,
      session_details: summarize_sessions(state.active_sessions)
    }

    {:reply, status, state}
  end

  # ===========================================================================
  # MCP Integration
  # ===========================================================================

  defp create_blackboard_session(session_data) do
    case get_mcp_blackboard() do
      {:ok, blackboard} ->
        try do
          # Create session frame in blackboard
          apply(blackboard, :create_frame, [session_data.blackboard_key])

          # Store initial session data
          apply(blackboard, :put, [
            session_data.blackboard_key,
            "session_metadata",
            session_data
          ])

          Logger.debug("🔗 Created blackboard frame: #{session_data.blackboard_key}")
          :ok
        rescue
          e ->
            Logger.warning("🔗 Blackboard session creation failed: #{inspect(e)}")
            :error
        end

      {:error, reason} ->
        Logger.warning("🔗 MCP Blackboard not available: #{inspect(reason)}")
        :error
    end
  end

  defp notify_evolution_start(session_data, state) do
    event = %{
      event_type: :evolution_session_started,
      session_id: session_data.id,
      triggered_by: session_data.triggered_by,
      mode: session_data.mode,
      scope: session_data.scope,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Notify subscribed agents
    notify_subscribed_agents(event, state.agent_subscriptions)

    # Publish to blackboard topics
    publish_to_blackboard("mcp:evolution:session", event)
  end

  defp notify_subscribed_agents(event, agent_subscriptions) do
    Enum.each(agent_subscriptions, fn {agent_id, subscription} ->
      if should_notify_agent?(event, subscription) do
        send_agent_notification(agent_id, event)
      end
    end)
  end

  defp should_notify_agent?(event, subscription) do
    subscription.topics == ["all"] or
      Enum.any?(subscription.topics, fn topic ->
        String.contains?(Atom.to_string(event.event_type), topic)
      end)
  end

  defp send_agent_notification(agent_id, event) do
    Logger.debug("🔗 Notifying agent #{agent_id}: #{event.event_type}")

    # This would integrate with actual agent notification system
    # For now, we log the notification
    Logger.info("📬 Agent notification: #{agent_id} -> #{event.event_type}")
  end

  # ===========================================================================
  # Coordinated Evolution Execution
  # ===========================================================================

  defp start_coordinated_evolution(opts) do
    try do
      # Execute evolution with coordination
      case Prismatic.Evolution.evolve(opts) do
        {:ok, result} ->
          session_id = get_session_id_from_result(result)
          {:ok, session_id}

        error ->
          error
      end
    rescue
      e ->
        Logger.error("🔗 Coordinated evolution failed: #{inspect(e)}")
        {:error, :evolution_failed}
    end
  end

  defp get_session_id_from_result(_result) do
    # Extract session ID from evolution result
    # For now, generate one based on timestamp
    "coord_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end

  # ===========================================================================
  # Blackboard Integration
  # ===========================================================================

  defp get_mcp_blackboard do
    blackboard_module = Prismatic.Blackboard

    if Code.ensure_loaded?(blackboard_module) do
      {:ok, blackboard_module}
    else
      {:error, :not_available}
    end
  end

  defp publish_to_blackboard(topic, event) do
    case get_mcp_blackboard() do
      {:ok, blackboard} ->
        try do
          apply(blackboard, :publish, [topic, event])
        rescue
          e ->
            Logger.debug("🔗 Blackboard publish failed: #{inspect(e)}")
        end

      _ ->
        :ok
    end
  end

  defp subscribe_to_mcp_events(topics) do
    case get_mcp_blackboard() do
      {:ok, blackboard} ->
        Enum.each(topics, fn topic ->
          try do
            apply(blackboard, :subscribe, [topic, self()])
          rescue
            e ->
              Logger.debug("🔗 Blackboard subscription failed for #{topic}: #{inspect(e)}")
          end
        end)

      _ ->
        Logger.debug("🔗 Blackboard not available, skipping subscriptions")
    end
  end

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp initialize_telemetry do
    # Attach telemetry handlers for evolution events
    events = [
      [:evolution, :session, :started],
      [:evolution, :session, :completed],
      [:evolution, :coordination, :agent_triggered],
      [:evolution, :coordination, :blackboard_sync]
    ]

    :telemetry.attach_many(
      "evolution-coordination-telemetry",
      events,
      &handle_telemetry_event/4,
      nil
    )

    Logger.debug("🔗 Evolution telemetry initialized")
  end

  @doc false
  def handle_telemetry_event(event, measurements, metadata, _config) do
    Logger.debug("📊 Evolution telemetry: #{inspect(event)} - #{inspect(measurements)}")

    # Emit to platform telemetry system
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "evolution_telemetry",
      {event, measurements, metadata}
    )
  end

  defp emit_telemetry(event, measurements, metadata) do
    if telemetry_enabled?() do
      :telemetry.execute(event, measurements, metadata)
    end
  end

  defp telemetry_enabled? do
    GenServer.call(__MODULE__, :telemetry_enabled?, 30_000)
  rescue
    _ -> false
  end

  # ===========================================================================
  # Utilities
  # ===========================================================================

  defp generate_session_id do
    "evo_#{System.system_time(:microsecond)}_#{:rand.uniform(9999)}"
  end

  defp summarize_sessions(active_sessions) do
    Enum.map(active_sessions, fn {session_id, session_data} ->
      %{
        id: session_id,
        status: session_data.status,
        started_at: session_data.started_at,
        triggered_by: session_data.triggered_by,
        mode: session_data.mode,
        agents_count: length(session_data.agents_involved)
      }
    end)
  end
end
