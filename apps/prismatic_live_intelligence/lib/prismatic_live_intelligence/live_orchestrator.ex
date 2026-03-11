defmodule PrismaticLiveIntelligence.LiveOrchestrator do
  @moduledoc """
  Central coordination GenServer for real-time intelligence orchestration.

  Manages live intelligence sessions with:
  - Real-time stream coordination across OSINT/DD/Academy/Security
  - Event-driven workflow adaptation
  - Cross-system correlation triggering
  - Predictive threat escalation
  - Session lifecycle management with persistence
  """

  use GenServer, restart: :permanent
  require Logger

  alias PrismaticLiveIntelligence.{
    EventCorrelator,
    AdaptiveWorkflow,
    ThreatAssessment
  }

  @session_timeout 3_600_000  # 1 hour
  @max_concurrent_sessions 50

  ## Public API

  @doc """
  Start live intelligence orchestrator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start new live intelligence session.
  """
  @spec start_session(map()) :: {:ok, String.t()} | {:error, term()}
  def start_session(config) do
    GenServer.call(__MODULE__, {:start_session, config}, 10_000)
  end

  @doc """
  Get live session state.
  """
  @spec get_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id})
  end

  @doc """
  Stop live session.
  """
  @spec stop_session(String.t()) :: :ok | {:error, :not_found}
  def stop_session(session_id) do
    GenServer.call(__MODULE__, {:stop_session, session_id})
  end

  @doc """
  Get orchestrator statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  @doc """
  Trigger session event processing.
  """
  @spec trigger_event(String.t(), map()) :: :ok | {:error, :not_found}
  def trigger_event(session_id, event) do
    GenServer.cast(__MODULE__, {:trigger_event, session_id, event})
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Subscribe to cross-system intelligence events
    intelligence_topics = [
      "osint:tool:*",
      "dd:pipeline",
      "academy:case:*",
      "intelligence:fusion:*",
      "security:threat:*",
      "market:competitive:*",
      "live_intelligence:test_events"
    ]

    subscribed =
      Enum.filter(intelligence_topics, fn topic ->
        try do
          Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)
          true
        rescue
          ArgumentError -> false
        end
      end)

    Logger.info("Live Intelligence Orchestrator started - subscribed to #{length(subscribed)}/#{length(intelligence_topics)} topics")

    state = %{
      sessions: %{},  # session_id => session_state
      session_refs: %{},  # ref => session_id for monitoring
      start_time: System.system_time(:millisecond),
      events_processed: 0,
      sessions_created: 0,
      sessions_completed: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_session, config}, _from, state) do
    if map_size(state.sessions) >= @max_concurrent_sessions do
      {:reply, {:error, :max_sessions_reached}, state}
    else
      session_id = generate_uuid()
      session_state = create_session_state(session_id, config)

      # Start monitoring streams based on config
      stream_refs = start_monitoring_streams(session_id, config)

      # Initialize threat assessment
      ThreatAssessment.initialize_session(session_id, config.entity)

      # Set session timeout
      timeout_ref = Process.send_after(self(), {:session_timeout, session_id}, @session_timeout)

      session_with_refs = Map.merge(session_state, %{
        stream_refs: stream_refs,
        timeout_ref: timeout_ref
      })

      new_state = %{
        state |
        sessions: Map.put(state.sessions, session_id, session_with_refs),
        sessions_created: state.sessions_created + 1
      }

      # Publish session started event
      publish_session_event(session_id, :session_started, %{
        entity: config.entity,
        streams: Map.get(config, :monitoring_streams, [])
      })

      Logger.info("Live intelligence session started: #{session_id}")

      {:reply, {:ok, session_id}, new_state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :not_found}, state}
      session -> {:reply, {:ok, session}, state}
    end
  end

  @impl true
  def handle_call({:stop_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        cleanup_session(session)
        new_state = remove_session(state, session_id)

        publish_session_event(session_id, :session_stopped, %{
          reason: :manual_stop,
          duration_ms: System.system_time(:millisecond) - session.started_at
        })

        Logger.info("Live intelligence session stopped: #{session_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      active_sessions: map_size(state.sessions),
      max_concurrent_sessions: @max_concurrent_sessions,
      total_sessions_created: state.sessions_created,
      total_sessions_completed: state.sessions_completed,
      total_events_processed: state.events_processed,
      uptime_ms: System.system_time(:millisecond) - state.start_time,
      session_timeout_ms: @session_timeout
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:trigger_event, session_id, event}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("Event for unknown session: #{session_id}")
        {:noreply, state}

      session ->
        # Process event through correlator
        EventCorrelator.process_event(session_id, event)

        # Update session state
        updated_session = update_session_with_event(session, event)
        new_state = %{
          state |
          sessions: Map.put(state.sessions, session_id, updated_session),
          events_processed: state.events_processed + 1
        }

        # Check for adaptive workflow triggers
        AdaptiveWorkflow.process_event(session_id, event)

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:session_timeout, session_id}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        Logger.info("Session timeout: #{session_id}")
        cleanup_session(session)
        new_state = remove_session(state, session_id)

        publish_session_event(session_id, :session_timeout, %{
          duration_ms: @session_timeout
        })

        {:noreply, new_state}
    end
  end

  # Handle cross-system intelligence events
  @impl true
  def handle_info({:osint_tool_completed, tool_slug, result}, state) do
    handle_cross_system_event(:osint_tool, %{
      tool_slug: tool_slug,
      result: result,
      timestamp: System.system_time(:millisecond)
    }, state)
  end

  @impl true
  def handle_info({:dd_entity_created, entity_id, metadata}, state) do
    handle_cross_system_event(:dd_entity, %{
      entity_id: entity_id,
      metadata: metadata,
      timestamp: System.system_time(:millisecond)
    }, state)
  end

  @impl true
  def handle_info({:academy_case_generated, case_id, metadata}, state) do
    handle_cross_system_event(:academy_case, %{
      case_id: case_id,
      metadata: metadata,
      timestamp: System.system_time(:millisecond)
    }, state)
  end

  @impl true
  def handle_info({:security_threat_detected, threat_data}, state) do
    handle_cross_system_event(:security_threat, %{
      threat_data: threat_data,
      severity: Map.get(threat_data, :severity, :medium),
      confidence: Map.get(threat_data, :confidence, 0.5),
      timestamp: System.system_time(:millisecond)
    }, state)
  end

  @impl true
  def handle_info({:test_event, event_data, timestamp}, state) do
    Logger.info("Processing test event: #{inspect(event_data)}")

    handle_cross_system_event(:test_event, %{
      data: event_data,
      timestamp: timestamp
    }, state)
  end

  @impl true
  def handle_info(_message, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp create_session_state(session_id, config) do
    %{
      session_id: session_id,
      entity: config.entity,
      monitoring_streams: Map.get(config, :monitoring_streams, [:osint, :dd, :security]),
      correlation_rules: Map.get(config, :correlation_rules, []),
      auto_escalation: Map.get(config, :auto_escalation, false),
      status: :active,
      events: [],
      threat_level: :low,
      correlations_found: 0,
      workflows_adapted: 0,
      started_at: System.system_time(:millisecond),
      last_activity: System.system_time(:millisecond),
      metadata: Map.get(config, :metadata, %{})
    }
  end

  defp start_monitoring_streams(session_id, config) do
    streams = Map.get(config, :monitoring_streams, [])

    Enum.reduce(streams, %{}, fn stream_type, acc ->
      case PrismaticLiveIntelligence.IntelligenceStream.start_monitoring(stream_type, %{
        session_id: session_id,
        entity: config.entity
      }) do
        {:ok, pid} ->
          ref = Process.monitor(pid)
          Map.put(acc, stream_type, %{pid: pid, ref: ref})

        {:error, reason} ->
          Logger.warning("Failed to start #{stream_type} monitoring: #{inspect(reason)}")
          acc
      end
    end)
  end

  defp cleanup_session(session) do
    # Cancel timeout
    if Map.get(session, :timeout_ref), do: Process.cancel_timer(session.timeout_ref)

    # Stop stream monitoring
    Enum.each(Map.get(session, :stream_refs, %{}), fn {_type, %{pid: pid, ref: ref}} ->
      Process.demonitor(ref)
      if Process.alive?(pid) do
        PrismaticLiveIntelligence.IntelligenceStream.stop_monitoring(pid)
      end
    end)

    # Cleanup threat assessment
    ThreatAssessment.cleanup_session(session.session_id)

    # Cleanup event correlation
    EventCorrelator.cleanup_session(session.session_id)
  end

  defp remove_session(state, session_id) do
    %{
      state |
      sessions: Map.delete(state.sessions, session_id),
      sessions_completed: state.sessions_completed + 1
    }
  end

  defp update_session_with_event(session, event) do
    %{
      session |
      events: [event | Enum.take(session.events, 99)],  # Keep last 100 events
      last_activity: System.system_time(:millisecond)
    }
  end

  defp handle_cross_system_event(event_type, event_data, state) do
    # Find relevant sessions based on entity or metadata
    relevant_sessions = find_relevant_sessions(state.sessions, event_data)

    Enum.each(relevant_sessions, fn session_id ->
      event = %{
        type: event_type,
        data: event_data,
        timestamp: event_data.timestamp
      }

      GenServer.cast(__MODULE__, {:trigger_event, session_id, event})
    end)

    # Publish global event
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:global",
      {:cross_system_event, event_type, event_data}
    )

    {:noreply, state}
  end

  defp find_relevant_sessions(sessions, _event_data) do
    # Broadcasts to all active sessions — entity-based filtering deferred until
    # session entity indexing is implemented for efficient matching.
    Map.keys(sessions)
  end

  defp publish_session_event(session_id, event_type, data) do
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {event_type, session_id, data}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:global",
      {event_type, session_id, data}
    )
  end

  defp generate_uuid, do: :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower) |> String.slice(0, 32)
end