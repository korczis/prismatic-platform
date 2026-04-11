defmodule PrismaticIntelligenceFusion.PubSubBridge do
  @moduledoc """
  PubSub bridge for coordinating events across intelligence systems.

  This GenServer serves as a central hub for cross-system event coordination,
  bridging OSINT, DD, and Academy systems with Intelligence Fusion sessions.
  It handles event transformation, routing, and session-specific filtering.

  ## Event Coordination

  The bridge subscribes to events from all intelligence systems and routes
  relevant events to specific session coordinators:

  * **OSINT Events**: Tool execution completion, rate limiting, errors
  * **DD Events**: Entity creation, relationship updates, pipeline status
  * **Academy Events**: Case generation, learning progress, assessments
  * **Session Events**: Phase transitions, completion, errors

  ## PubSub Topics

  ### Subscriptions (Incoming)
  * `"osint:*"` - All OSINT tool events
  * `"dd:*"` - All DD pipeline events
  * `"academy:*"` - All Academy learning events

  ### Publications (Outgoing)
  * `"intelligence:fusion:<session_id>"` - Session-specific events
  * `"intelligence:fusion:global"` - System-wide fusion events
  * `"intelligence:fusion:stats"` - Statistics and monitoring events

  ## Event Types

  ### Session Events
  * `{:phase_started, session_id, phase, metadata}`
  * `{:phase_completed, session_id, phase, result}`
  * `{:phase_failed, session_id, phase, error}`
  * `{:session_completed, session_id, final_state}`
  * `{:session_timeout, session_id, phase}`

  ### Cross-System Events
  * `{:osint_completed, session_id, run_id, result}`
  * `{:dd_entity_created, session_id, entity_id}`
  * `{:academy_case_generated, session_id, case_id}`
  """

  use GenServer

  require Logger

  @doc """
  Start the PubSub bridge.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publish a session-specific event to the intelligence fusion topic.

  ## Parameters
  * `session_id` - UUID string identifying the session
  * `event` - Event tuple to publish

  ## Examples

      PubSubBridge.publish_session_event(session_id, {:phase_started, session_id, :osint_running, %{}})
      PubSubBridge.publish_session_event(session_id, {:session_completed, session_id, final_state})
  """
  @spec publish_session_event(String.t(), tuple()) :: :ok
  def publish_session_event(session_id, event) do
    topic = "intelligence:fusion:#{session_id}"

    try do
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, topic, event)
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "intelligence:fusion:global", event)
      Logger.debug("Published session event: #{inspect(event)} to #{topic}")
    rescue
      _ -> Logger.debug("PubSub unavailable, skipping publish to #{topic}")
    end

    :ok
  end

  @doc """
  Publish a system-wide intelligence fusion event.

  ## Parameters
  * `event` - Event tuple to publish to global fusion topic

  ## Examples

      PubSubBridge.publish_global_event({:system_started, DateTime.utc_now()})
      PubSubBridge.publish_global_event({:statistics_updated, stats})
  """
  @spec publish_global_event(tuple()) :: :ok
  def publish_global_event(event) do
    try do
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "intelligence:fusion:global", event)
      Logger.debug("Published global fusion event: #{inspect(event)}")
    rescue
      _ -> Logger.debug("PubSub unavailable, skipping global publish")
    end

    :ok
  end

  @doc """
  Get bridge statistics including event counts and routing metrics.

  ## Returns
  * `{:ok, stats}` - Bridge statistics map
  * `{:error, reason}` - Error retrieving statistics

  Statistics include:
  * `:events_processed` - Total events processed since start
  * `:events_routed` - Events successfully routed to sessions
  * `:events_dropped` - Events dropped due to routing failures
  * `:session_events_published` - Session-specific events published
  * `:global_events_published` - Global events published
  * `:uptime_seconds` - Bridge uptime in seconds
  """
  @spec get_statistics() :: {:ok, map()} | {:error, any()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("Starting Intelligence Fusion PubSub Bridge")

    topics = [
      "osint:run:*",
      "osint:tool:*",
      "dd:pipeline",
      "dd:entity:*",
      "academy:case:*",
      "academy:progress:*"
    ]

    # Subscribe to all intelligence system events (skip if PubSub not running)
    subscribed =
      Enum.filter(topics, fn topic ->
        try do
          Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)
          true
        rescue
          ArgumentError ->
            Logger.debug("PubSub not available, skipping subscription to #{topic}")
            false
        end
      end)

    state = %{
      started_at: DateTime.utc_now(),
      events_processed: 0,
      events_routed: 0,
      events_dropped: 0,
      session_events_published: 0,
      global_events_published: 0,
      active_subscriptions: subscribed
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    stats = %{
      events_processed: state.events_processed,
      events_routed: state.events_routed,
      events_dropped: state.events_dropped,
      session_events_published: state.session_events_published,
      global_events_published: state.global_events_published,
      uptime_seconds: uptime_seconds,
      active_subscriptions: state.active_subscriptions
    }

    {:reply, {:ok, stats}, state}
  end

  # OSINT Event Handlers

  @impl true
  def handle_info({:osint_run_completed, run_id, result}, state) do
    Logger.debug("Received OSINT run completed event: #{run_id}")

    # Extract session_id from run metadata if available
    case extract_session_id_from_osint_result(result) do
      {:ok, session_id} ->
        event = {:osint_completed, run_id, result}
        route_event_to_session(session_id, event)
        {:noreply, increment_counter(state, :events_routed)}

      {:error, :no_session_id} ->
        Logger.debug("OSINT run #{run_id} not associated with intelligence session")
        {:noreply, increment_counter(state, :events_dropped)}
    end
    |> update_processed_counter()
  end

  @impl true
  def handle_info({:osint_run_failed, run_id, error}, state) do
    Logger.debug("Received OSINT run failed event: #{run_id}")

    # Route failure to session if associated
    case extract_session_id_from_run_id(run_id) do
      {:ok, session_id} ->
        event = {:osint_failed, run_id, error}
        route_event_to_session(session_id, event)
        {:noreply, increment_counter(state, :events_routed)}

      {:error, :no_session_id} ->
        {:noreply, increment_counter(state, :events_dropped)}
    end
    |> update_processed_counter()
  end

  # DD Event Handlers

  @impl true
  def handle_info({:dd_entity_created, entity_id, metadata}, state) do
    Logger.debug("Received DD entity created event: #{entity_id}")

    case extract_session_id_from_dd_metadata(metadata) do
      {:ok, session_id} ->
        event = {:dd_entity_created, entity_id}
        route_event_to_session(session_id, event)
        {:noreply, increment_counter(state, :events_routed)}

      {:error, :no_session_id} ->
        {:noreply, increment_counter(state, :events_dropped)}
    end
    |> update_processed_counter()
  end

  @impl true
  def handle_info({:dd_pipeline_completed, group, stats}, state) do
    Logger.debug("Received DD pipeline completed event: #{group}")

    # Broadcast to global topic for monitoring
    event = {:dd_pipeline_completed, group, stats}
    publish_global_event(event)

    {:noreply, increment_counter(increment_counter(state, :events_processed), :global_events_published)}
  end

  # Academy Event Handlers

  @impl true
  def handle_info({:academy_case_generated, case_id, session_metadata}, state) do
    Logger.debug("Received Academy case generated event: #{case_id}")

    case extract_session_id_from_academy_metadata(session_metadata) do
      {:ok, session_id} ->
        event = {:academy_case_generated, case_id}
        route_event_to_session(session_id, event)
        {:noreply, increment_counter(state, :events_routed)}

      {:error, :no_session_id} ->
        {:noreply, increment_counter(state, :events_dropped)}
    end
    |> update_processed_counter()
  end

  @impl true
  def handle_info({:academy_progress_updated, progress}, state) do
    Logger.debug("Received Academy progress updated event")

    # Broadcast progress updates to global topic
    event = {:academy_progress_updated, progress}
    publish_global_event(event)

    {:noreply, increment_counter(increment_counter(state, :events_processed), :global_events_published)}
  end

  # Generic event handler for unmatched events

  @impl true
  def handle_info(event, state) do
    Logger.debug("Received unhandled PubSub event: #{inspect(event)}")
    {:noreply, increment_counter(state, :events_processed)}
  end

  @impl true
  def terminate(reason, _state) do
    Logger.info("Intelligence Fusion PubSub Bridge terminating: #{inspect(reason)}")
    :ok
  end

  # Private helper functions

  @spec route_event_to_session(String.t(), tuple()) :: :ok
  defp route_event_to_session(session_id, event) do
    case PrismaticIntelligenceFusion.SessionRegistry.get_session(session_id) do
      {:ok, pid} ->
        send(pid, event)
        Logger.debug("Routed event to session #{session_id}: #{inspect(event)}")
        :ok

      {:error, :not_found} ->
        Logger.debug("Session not found for event routing: #{session_id}")
        :ok
    end
  end

  @spec extract_session_id_from_osint_result(map()) :: {:ok, String.t()} | {:error, :no_session_id}
  defp extract_session_id_from_osint_result(%{metadata: %{session_id: session_id}}) when is_binary(session_id) do
    {:ok, session_id}
  end

  defp extract_session_id_from_osint_result(_result) do
    {:error, :no_session_id}
  end

  @spec extract_session_id_from_run_id(String.t()) :: {:ok, String.t()} | {:error, :no_session_id}
  defp extract_session_id_from_run_id(run_id) when is_binary(run_id) do
    # In a real implementation, we might store run_id -> session_id mappings
    # For now, simulate by checking if run_id contains session pattern
    case String.contains?(run_id, "intelligence-fusion") do
      true -> {:ok, "simulated-session-id"}
      false -> {:error, :no_session_id}
    end
  end

  @spec extract_session_id_from_dd_metadata(map()) :: {:ok, String.t()} | {:error, :no_session_id}
  defp extract_session_id_from_dd_metadata(%{created_via: "intelligence_fusion", session_id: session_id})
       when is_binary(session_id) do
    {:ok, session_id}
  end

  defp extract_session_id_from_dd_metadata(_metadata) do
    {:error, :no_session_id}
  end

  @spec extract_session_id_from_academy_metadata(map()) :: {:ok, String.t()} | {:error, :no_session_id}
  defp extract_session_id_from_academy_metadata(%{intelligence_session_id: session_id}) when is_binary(session_id) do
    {:ok, session_id}
  end

  defp extract_session_id_from_academy_metadata(_metadata) do
    {:error, :no_session_id}
  end

  @spec increment_counter(map(), atom()) :: map()
  defp increment_counter(state, counter) do
    Map.update!(state, counter, &(&1 + 1))
  end

  @spec update_processed_counter({:noreply, map()}) :: {:noreply, map()}
  defp update_processed_counter({:noreply, state}) do
    {:noreply, increment_counter(state, :events_processed)}
  end
end
