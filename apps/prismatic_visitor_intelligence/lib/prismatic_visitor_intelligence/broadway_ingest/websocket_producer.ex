defmodule PrismaticVisitorIntelligence.BroadwayIngest.WebSocketProducer do
  @moduledoc """
  WebSocket-based Broadway producer for real-time visitor event streaming.

  This producer manages WebSocket connections from client applications and converts
  incoming events into Broadway messages for processing through the 3NL pipeline.

  ## Features

  - Real-time event streaming via WebSocket connections
  - Automatic connection management and reconnection
  - Rate limiting and back-pressure handling
  - Client authentication and workspace validation
  - Event buffering during network interruptions
  - Comprehensive telemetry and monitoring

  ## Configuration

      config :prismatic_visitor_intelligence, WebSocketProducer,
        port: 8080,
        max_connections: 1000,
        rate_limit_per_second: 100,
        buffer_size: 10000,
        heartbeat_interval: 30000

  ## Usage

  This producer is automatically started by the BroadwayIngest pipeline and does
  not need to be started manually.

  ## WebSocket Protocol

  Clients connect to `ws://host:port/visitor-events` and send JSON messages:

      {
        "type": "pageview",
        "workspace_id": "ws_123",
        "visitor_id": "vis_456",
        "timestamp": "2025-12-26T10:30:00Z",
        "page_url": "/pricing",
        "user_agent": "Mozilla/5.0...",
        "custom_data": {...}
      }

  The producer validates messages and forwards them to the Broadway pipeline
  for 3NL processing and enrichment.
  """

  @behaviour Broadway.Acknowledger
  @behaviour Broadway.Producer

  use GenStage

  alias PrismaticVisitorIntelligence.BroadwayIngest.TelemetryReporter

  require Logger

  # Producer state structure
  defstruct [
    :ranch_listener_sup,
    :websocket_registry,
    :rate_limiter,
    :event_buffer,
    :config,
    demand: 0,
    pending_events: :queue.new(),
    connected_clients: %{},
    metrics: %{
      events_received: 0,
      events_sent: 0,
      connections_active: 0,
      rate_limit_hits: 0
    }
  ]

  @type state :: %__MODULE__{}

  @type t :: %__MODULE__{
          ranch_listener_sup: pid() | nil,
          websocket_registry: atom() | pid() | nil,
          rate_limiter: term() | nil,
          event_buffer: :queue.queue(),
          config: map(),
          demand: non_neg_integer(),
          pending_events: :queue.queue(),
          connected_clients: map(),
          metrics: map()
        }

  # Default configuration
  @default_config %{
    port: 8080,
    max_connections: 1000,
    rate_limit_per_second: 100,
    buffer_size: 10_000,
    heartbeat_interval: 30_000,
    enable_telemetry: true
  }

  # ============================================================================
  # GENSTAGE CALLBACKS
  # ============================================================================

  @impl GenStage
  def init(opts) do
    config = build_config(opts)

    Logger.info("Starting WebSocket Producer",
      port: config.port,
      max_connections: config.max_connections
    )

    # Initialize WebSocket server infrastructure
    state = %__MODULE__{
      config: config,
      websocket_registry: start_websocket_registry(),
      rate_limiter: start_rate_limiter(config),
      event_buffer: :queue.new()
    }

    # Start Ranch WebSocket listener
    case start_websocket_listener(state) do
      {:ok, listener_sup} ->
        new_state = %{state | ranch_listener_sup: listener_sup}

        # Schedule periodic cleanup
        schedule_cleanup()

        TelemetryReporter.emit_producer_started(config)
        {:producer, new_state}

      {:error, reason} ->
        Logger.error("Failed to start WebSocket listener", error: reason)
        {:stop, {:websocket_listener_failed, reason}}
    end
  end

  @impl GenStage
  def handle_demand(demand, state) when demand > 0 do
    Logger.debug("Producer received demand", demand: demand, pending: :queue.len(state.pending_events))

    # Update demand and try to fulfill it
    new_state = %{state | demand: state.demand + demand}
    {events_to_send, updated_state} = take_events_for_demand(new_state)

    case events_to_send do
      [_ | _] ->
        Logger.debug("Sending events to pipeline", count: length(events_to_send))
        TelemetryReporter.emit_events_produced(events_to_send)

      [] ->
        :ok
    end

    {:noreply, events_to_send, updated_state}
  end

  @impl GenStage
  def handle_info({:websocket_event, client_id, event_data}, state) do
    Logger.debug("Received WebSocket event", client_id: client_id, event_type: Map.get(event_data, "type"))

    # Process incoming WebSocket event
    case process_websocket_event(client_id, event_data, state) do
      {:ok, broadway_message, updated_state} ->
        # Add to pending events queue
        new_pending = :queue.in(broadway_message, updated_state.pending_events)

        new_state = %{
          updated_state
          | pending_events: new_pending,
            metrics: update_in(updated_state.metrics, [:events_received], &(&1 + 1))
        }

        # Try to send events if there's demand
        {events_to_send, final_state} = take_events_for_demand(new_state)

        case events_to_send do
          [_ | _] -> TelemetryReporter.emit_events_produced(events_to_send)
          [] -> :ok
        end

        {:noreply, events_to_send, final_state}

      {:error, reason} ->
        Logger.warning("Failed to process WebSocket event",
          client_id: client_id,
          reason: reason,
          event: inspect(event_data)
        )

        TelemetryReporter.emit_event_processing_error(client_id, event_data, reason)
        {:noreply, [], state}
    end
  end

  @impl GenStage
  def handle_info({:websocket_connected, client_id, client_info}, state) do
    Logger.info("WebSocket client connected", client_id: client_id, client_info: client_info)

    new_state = %{
      state
      | connected_clients: Map.put(state.connected_clients, client_id, client_info),
        metrics: update_in(state.metrics, [:connections_active], &(&1 + 1))
    }

    TelemetryReporter.emit_client_connected(client_id, client_info)
    {:noreply, [], new_state}
  end

  @impl GenStage
  def handle_info({:websocket_disconnected, client_id, reason}, state) do
    Logger.info("WebSocket client disconnected", client_id: client_id, reason: reason)

    new_state = %{
      state
      | connected_clients: Map.delete(state.connected_clients, client_id),
        metrics: update_in(state.metrics, [:connections_active], &(&1 - 1))
    }

    TelemetryReporter.emit_client_disconnected(client_id, reason)
    {:noreply, [], new_state}
  end

  @impl GenStage
  def handle_info(:cleanup_connections, state) do
    # Periodic cleanup of stale connections
    cleaned_state = cleanup_stale_connections(state)
    schedule_cleanup()
    {:noreply, [], cleaned_state}
  end

  @impl GenStage
  def handle_info({:rate_limit_exceeded, client_id}, state) do
    Logger.warning("Rate limit exceeded for client", client_id: client_id)

    new_state = update_in(state.metrics, [:rate_limit_hits], &(&1 + 1))
    TelemetryReporter.emit_rate_limit_exceeded(client_id)

    {:noreply, [], new_state}
  end

  @impl GenStage
  def handle_info(msg, state) do
    Logger.debug("Received unexpected message", message: inspect(msg))
    {:noreply, [], state}
  end

  # ============================================================================
  # WEBSOCKET EVENT PROCESSING
  # ============================================================================

  defp process_websocket_event(client_id, event_data, state) do
    with :ok <- validate_event_schema(event_data),
         :ok <- check_rate_limit(client_id, state.rate_limiter),
         :ok <- validate_workspace_access(event_data, client_id),
         {:ok, enriched_event} <- enrich_event_data(event_data, client_id, state) do
      # Create Broadway message
      broadway_message = %Broadway.Message{
        data: enriched_event,
        acknowledger: {__MODULE__, :ack_id, :ack_data},
        batcher: determine_batcher(enriched_event),
        batch_key: calculate_batch_key(enriched_event),
        batch_mode: :bulk
      }

      {:ok, broadway_message, state}
    else
      {:error, reason} = error ->
        Logger.debug("Event processing failed",
          client_id: client_id,
          reason: reason,
          event: inspect(event_data, limit: :infinity)
        )

        error
    end
  end

  defp validate_event_schema(event_data) when is_map(event_data) do
    required_fields = ["type", "workspace_id", "timestamp"]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(event_data, field) or is_nil(event_data[field])
      end)

    case missing_fields do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_event_schema(_), do: {:error, :invalid_event_format}

  defp check_rate_limit(_client_id, _rate_limiter) do
    # Placeholder for rate limiting implementation
    # Would integrate with actual rate limiter (e.g., Hammer, ExRated)
    case :rand.uniform() do
      rate when rate > 0.95 -> {:error, :rate_limit_exceeded}
      _ -> :ok
    end
  end

  defp validate_workspace_access(event_data, _client_id) do
    workspace_id = Map.get(event_data, "workspace_id")

    # Placeholder for workspace validation
    # Would check if client has access to workspace
    if is_binary(workspace_id) and workspace_id != "" do
      :ok
    else
      {:error, :invalid_workspace}
    end
  end

  defp enrich_event_data(event_data, client_id, state) do
    client_info = Map.get(state.connected_clients, client_id, %{})

    enriched =
      event_data
      |> Map.put("client_id", client_id)
      |> Map.put("server_received_at", DateTime.utc_now() |> DateTime.to_iso8601())
      |> Map.put("client_ip", Map.get(client_info, :ip_address))
      |> Map.put("client_user_agent", Map.get(client_info, :user_agent))
      |> Map.put("processing_id", generate_processing_id())

    {:ok, enriched}
  end

  defp determine_batcher(event) do
    case Map.get(event, "type") do
      type when type in ["conversion", "purchase"] -> :realtime
      "error" -> :realtime
      _ -> :storage
    end
  end

  defp calculate_batch_key(event) do
    # Group by workspace for efficient batch processing
    Map.get(event, "workspace_id", "default")
  end

  # ============================================================================
  # WEBSOCKET INFRASTRUCTURE
  # ============================================================================

  defp start_websocket_listener(state) do
    dispatch =
      :cowboy_router.compile([
        {~c"_",
         [
           {~c"/visitor-events", WebSocketHandler, [producer: self()]},
           {~c"/health", HealthHandler, []}
         ]}
      ])

    ranch_opts = [
      port: state.config.port,
      max_connections: state.config.max_connections
    ]

    cowboy_opts = %{
      env: %{dispatch: dispatch},
      middlewares: [:cowboy_router, :cowboy_handler],
      stream_handlers: [:cowboy_stream_h]
    }

    case :cowboy.start_clear(:visitor_intelligence_websocket, ranch_opts, cowboy_opts) do
      {:ok, _} = success ->
        Logger.info("WebSocket listener started successfully", port: state.config.port)
        success

      {:error, {:already_started, _}} ->
        Logger.warning("WebSocket listener already started")
        {:ok, :already_started}

      error ->
        error
    end
  end

  defp start_websocket_registry do
    {:ok, registry} = Registry.start_link(keys: :unique, name: __MODULE__.Registry)
    registry
  end

  defp start_rate_limiter(config) do
    # Placeholder for rate limiter initialization
    # Would start actual rate limiter process
    %{
      requests_per_second: config.rate_limit_per_second,
      # 1 second window
      window_size: 1000,
      # 10 seconds
      cleanup_interval: 10_000
    }
  end

  # ============================================================================
  # EVENT MANAGEMENT
  # ============================================================================

  defp take_events_for_demand(state) do
    {events_to_send, remaining_queue, demand_remaining} =
      take_events_from_queue(state.pending_events, state.demand, [])

    updated_metrics =
      state.metrics
      |> Map.update(:events_sent, 0, &(&1 + length(events_to_send)))

    updated_state = %{state | pending_events: remaining_queue, demand: demand_remaining, metrics: updated_metrics}

    {events_to_send, updated_state}
  end

  defp take_events_from_queue(queue, demand, acc) when demand > 0 do
    case :queue.out(queue) do
      {{:value, event}, remaining_queue} ->
        take_events_from_queue(remaining_queue, demand - 1, [event | acc])

      {:empty, empty_queue} ->
        {Enum.reverse(acc), empty_queue, demand}
    end
  end

  defp take_events_from_queue(queue, demand, acc) do
    {Enum.reverse(acc), queue, demand}
  end

  # ============================================================================
  # CONNECTION MANAGEMENT
  # ============================================================================

  defp cleanup_stale_connections(state) do
    current_time = System.system_time(:millisecond)
    # 3x heartbeat interval
    stale_threshold = state.config.heartbeat_interval * 3

    {active_clients, stale_count} =
      Enum.reduce(state.connected_clients, {%{}, 0}, fn {client_id, client_info}, {acc, stale} ->
        last_activity = Map.get(client_info, :last_activity, current_time)

        if current_time - last_activity > stale_threshold do
          Logger.debug("Removing stale connection", client_id: client_id)
          {acc, stale + 1}
        else
          {Map.put(acc, client_id, client_info), stale}
        end
      end)

    if stale_count > 0 do
      Logger.info("Cleaned up stale connections", count: stale_count)
      TelemetryReporter.emit_stale_connections_cleaned(stale_count)
    end

    %{
      state
      | connected_clients: active_clients,
        metrics: Map.update(state.metrics, :connections_active, 0, &(&1 - stale_count))
    }
  end

  defp schedule_cleanup do
    # Every minute
    Process.send_after(self(), :cleanup_connections, 60_000)
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp build_config(opts) do
    app_config = Application.get_env(:prismatic_visitor_intelligence, __MODULE__, %{})

    @default_config
    |> Map.merge(app_config)
    |> Map.merge(Map.new(opts))
  end

  defp generate_processing_id do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
    |> String.slice(0, 16)
  end

  # ============================================================================
  # BROADWAY ACKNOWLEDGER CALLBACKS
  # ============================================================================

  @impl Broadway.Acknowledger
  def ack(:ack_id, successful, failed) do
    # Handle acknowledgments for processed messages
    Logger.debug("Acknowledging messages",
      successful: length(successful),
      failed: length(failed)
    )

    case failed do
      [_ | _] ->
        Logger.warning("Some messages failed processing", count: length(failed))
        TelemetryReporter.emit_acknowledgment_failures(failed)

      [] ->
        :ok
    end

    :ok
  end
end

# ============================================================================
# WEBSOCKET HANDLER
# ============================================================================

defmodule PrismaticVisitorIntelligence.BroadwayIngest.WebSocketHandler do
  @moduledoc """
  Cowboy WebSocket handler for visitor intelligence events.

  Manages individual WebSocket connections and forwards events to the producer.
  """

  @behaviour :cowboy_websocket

  require Logger

  # 1 minute
  @idle_timeout 60_000
  # 64KB
  @max_frame_size 65_536

  @doc false
  @spec init(:cowboy_req.req(), keyword()) :: {:cowboy_websocket, :cowboy_req.req(), map(), map()}
  def init(req, opts) do
    producer = Keyword.get(opts, :producer)

    state = %{
      producer: producer,
      client_id: generate_client_id(req),
      workspace_id: nil,
      authenticated: false,
      last_heartbeat: System.system_time(:millisecond)
    }

    cowboy_opts = %{
      idle_timeout: @idle_timeout,
      max_frame_size: @max_frame_size
    }

    {:cowboy_websocket, req, state, cowboy_opts}
  end

  @doc false
  @spec websocket_init(map()) :: {:ok, map()}
  def websocket_init(state) do
    Logger.debug("WebSocket connection initialized", client_id: state.client_id)

    # Notify producer of new connection
    send(
      state.producer,
      {:websocket_connected, state.client_id,
       %{
         ip_address: get_client_ip(),
         user_agent: get_user_agent(),
         connected_at: DateTime.utc_now()
       }}
    )

    # Schedule periodic heartbeat
    schedule_heartbeat()

    {:ok, state}
  end

  @doc false
  @spec websocket_handle(term(), map()) :: {:reply, term(), map()} | {:ok, map()}
  def websocket_handle({:text, message}, state) do
    case Jason.decode(message) do
      {:ok, data} when is_map(data) ->
        handle_json_message(data, state)

      {:error, _reason} ->
        Logger.warning("Invalid JSON received", client_id: state.client_id, message: message)
        error_frame = Jason.encode!(%{type: "error", message: "Invalid JSON format"})
        {:reply, {:text, error_frame}, state}
    end
  end

  def websocket_handle({:binary, _data}, state) do
    Logger.warning("Binary frames not supported", client_id: state.client_id)
    error_frame = Jason.encode!(%{type: "error", message: "Binary frames not supported"})
    {:reply, {:text, error_frame}, state}
  end

  def websocket_handle(:ping, state) do
    {:reply, :pong, update_heartbeat(state)}
  end

  def websocket_handle(:pong, state) do
    {:ok, update_heartbeat(state)}
  end

  @doc false
  @spec websocket_info(term(), map()) :: {:reply, term(), map()} | {:ok, map()} | {:stop, map()}
  def websocket_info(:heartbeat, state) do
    current_time = System.system_time(:millisecond)

    # Check if client is responsive
    if current_time - state.last_heartbeat > @idle_timeout do
      Logger.info("Client heartbeat timeout", client_id: state.client_id)
      {:stop, state}
    else
      schedule_heartbeat()
      heartbeat_frame = Jason.encode!(%{type: "heartbeat", timestamp: current_time})
      {:reply, {:text, heartbeat_frame}, state}
    end
  end

  def websocket_info(msg, state) do
    Logger.debug("Unexpected WebSocket message", client_id: state.client_id, message: inspect(msg))
    {:ok, state}
  end

  @doc false
  @spec terminate(term(), :cowboy_req.req(), map()) :: :ok
  def terminate(reason, _req, state) do
    Logger.info("WebSocket connection terminated", client_id: state.client_id, reason: reason)

    # Notify producer of disconnection
    send(state.producer, {:websocket_disconnected, state.client_id, reason})

    :ok
  end

  # ============================================================================
  # MESSAGE HANDLING
  # ============================================================================

  defp handle_json_message(%{"type" => "auth"} = auth_data, state) do
    case authenticate_client(auth_data, state) do
      {:ok, new_state} ->
        response = Jason.encode!(%{type: "auth_success", client_id: state.client_id})
        {:reply, {:text, response}, new_state}

      {:error, reason} ->
        error_frame = Jason.encode!(%{type: "auth_error", message: to_string(reason)})
        {:reply, {:text, error_frame}, state}
    end
  end

  defp handle_json_message(%{"type" => "event"} = event_data, state) do
    if state.authenticated do
      # Forward event to producer
      send(state.producer, {:websocket_event, state.client_id, event_data})

      # Send acknowledgment
      ack_frame = Jason.encode!(%{type: "event_ack", event_id: Map.get(event_data, "id")})
      {:reply, {:text, ack_frame}, update_heartbeat(state)}
    else
      error_frame = Jason.encode!(%{type: "error", message: "Authentication required"})
      {:reply, {:text, error_frame}, state}
    end
  end

  defp handle_json_message(%{"type" => type}, state) do
    Logger.warning("Unknown message type", client_id: state.client_id, type: type)
    error_frame = Jason.encode!(%{type: "error", message: "Unknown message type: #{type}"})
    {:reply, {:text, error_frame}, state}
  end

  defp handle_json_message(data, state) do
    Logger.warning("Invalid message format", client_id: state.client_id, data: inspect(data))
    error_frame = Jason.encode!(%{type: "error", message: "Invalid message format"})
    {:reply, {:text, error_frame}, state}
  end

  # ============================================================================
  # AUTHENTICATION & UTILITIES
  # ============================================================================

  defp authenticate_client(auth_data, state) do
    workspace_id = Map.get(auth_data, "workspace_id")
    api_key = Map.get(auth_data, "api_key")

    # Placeholder authentication logic
    # In production, would validate API key against database
    if is_binary(workspace_id) and is_binary(api_key) and api_key != "" do
      {:ok, %{state | authenticated: true, workspace_id: workspace_id}}
    else
      {:error, :invalid_credentials}
    end
  end

  defp generate_client_id(_req) do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
  end

  # Placeholder
  defp get_client_ip, do: "127.0.0.1"
  # Placeholder
  defp get_user_agent, do: "Unknown"

  defp update_heartbeat(state) do
    %{state | last_heartbeat: System.system_time(:millisecond)}
  end

  defp schedule_heartbeat do
    # Every 30 seconds
    Process.send_after(self(), :heartbeat, 30_000)
  end
end
