defmodule Prismatic.MCP.Events.StreamWorker do
  @moduledoc """
  GenServer for managing individual Server-Sent Events (SSE) client connections.

  Each StreamWorker process manages one SSE client connection lifecycle:
  - Initial connection handshake
  - PubSub topic subscription based on filter
  - Event filtering and forwarding
  - Heartbeat keepalive
  - Graceful disconnection and cleanup

  ## Lifecycle

  1. **Start** - Spawned by SSESupervisor for new client connection
  2. **Subscribe** - Subscribe to requested PubSub topics
  3. **Stream** - Forward events matching filter to client
  4. **Heartbeat** - Send periodic heartbeat events
  5. **Stop** - Clean up subscriptions on disconnect

  ## Examples

      # Started by SSESupervisor
      {:ok, pid} = SSESupervisor.start_stream(conn, "client_123", nil, %{"filter" => "system"})

      # StreamWorker handles:
      # - Initial connected event
      # - Event replay (if last_event_id provided)
      # - Event filtering and forwarding
      # - Heartbeat keepalive
      # - Cleanup on disconnect
  """

  use GenServer
  require Logger

  alias Plug.Conn

  # 15 seconds
  @heartbeat_interval 15_000

  defstruct [
    :conn,
    :client_id,
    :last_event_id,
    :filter,
    :topics,
    :started_at,
    :event_count
  ]

  @type t :: %__MODULE__{
          conn: Conn.t(),
          client_id: String.t(),
          last_event_id: String.t() | nil,
          filter: String.t(),
          topics: String.t() | nil,
          started_at: DateTime.t(),
          event_count: non_neg_integer()
        }

  ## Client API

  @doc """
  Start a StreamWorker for an SSE client connection.

  ## Options

    * `:conn` - Plug.Conn with chunked response started
    * `:client_id` - Unique client identifier
    * `:last_event_id` - Last event ID for reconnection (optional)
    * `:params` - Query parameters (filter, topics)

  ## Returns

    * `{:ok, pid}` - StreamWorker started successfully
    * `{:error, reason}` - Failed to start
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    conn = Keyword.fetch!(opts, :conn)
    client_id = Keyword.fetch!(opts, :client_id)
    last_event_id = Keyword.get(opts, :last_event_id)
    params = Keyword.get(opts, :params, %{})

    filter = Map.get(params, "filter", "all")
    topics = Map.get(params, "topics")

    state = %__MODULE__{
      conn: conn,
      client_id: client_id,
      last_event_id: last_event_id,
      filter: filter,
      topics: topics,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      event_count: 0
    }

    Logger.info("StreamWorker started for client #{client_id}",
      filter: filter,
      last_event_id: last_event_id
    )

    # Subscribe to PubSub topics
    subscribe_to_topics(filter, topics)

    # Send initial connection event
    send_sse_event(state, %{
      id: "connect_#{client_id}",
      event: "connected",
      data: %{
        client_id: client_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        heartbeat_interval_ms: @heartbeat_interval
      }
    })

    # Replay missed events if reconnecting
    if last_event_id do
      replay_missed_events(state, last_event_id)
    end

    # Schedule first heartbeat
    schedule_heartbeat()

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:pubsub_event, event_type, event_data}, state) do
    if matches_filter?(event_type, state.filter) do
      event = %{
        id: "event_#{:os.system_time(:millisecond)}",
        event: event_type,
        data: event_data
      }

      case send_sse_event(state, event) do
        :ok ->
          updated_state = %{state | event_count: state.event_count + 1}
          {:noreply, updated_state}

        {:error, reason} ->
          Logger.warning(
            "Failed to send SSE event to client #{state.client_id}: #{inspect(reason)}"
          )

          {:stop, :normal, state}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:heartbeat, state) do
    event = %{
      id: "heartbeat_#{:os.system_time(:millisecond)}",
      event: "heartbeat",
      data: %{
        client_id: state.client_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        event_count: state.event_count,
        uptime_seconds:
          DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
      }
    }

    case send_sse_event(state, event) do
      :ok ->
        schedule_heartbeat()
        {:noreply, state}

      {:error, reason} ->
        Logger.info("Client #{state.client_id} disconnected during heartbeat: #{inspect(reason)}")
        {:stop, :normal, state}
    end
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, state) do
    Logger.info("StreamWorker terminating for client #{state.client_id}",
      reason: inspect(reason),
      event_count: state.event_count,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
    )

    cleanup_subscriptions()
    :ok
  end

  ## Private Functions

  defp subscribe_to_topics(filter, _topics) do
    case filter do
      "all" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:blackboard")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:exec")

      "system" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      "blackboard" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:blackboard")

      "agents" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      "exec" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:exec")

      filters when is_binary(filters) ->
        String.split(filters, ",")
        |> Enum.each(fn f ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:#{String.trim(f)}")
        end)

      _ ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
    end
  end

  defp cleanup_subscriptions do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:system")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:blackboard")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:agents")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:exec")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:audit")
  end

  defp send_sse_event(state, event) do
    sse_data = format_sse(event)

    case Conn.chunk(state.conn, sse_data) do
      {:ok, _conn} ->
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_sse(event) do
    id_line = if Map.has_key?(event, :id), do: "id: #{event.id}\n", else: ""
    event_line = if Map.has_key?(event, :event), do: "event: #{event.event}\n", else: ""
    data_line = "data: #{Jason.encode!(event.data)}\n"

    "#{id_line}#{event_line}#{data_line}\n"
  end

  defp matches_filter?(_event_type, "all"), do: true

  defp matches_filter?(event_type, filter) when is_binary(filter) do
    filters = String.split(filter, ",") |> Enum.map(&String.trim/1)

    # Extract category from event_type (e.g., "system.health" -> "system")
    category = event_type |> String.split(".") |> List.first()

    category in filters
  end

  defp matches_filter?(_event_type, _filter), do: false

  defp replay_missed_events(state, last_event_id) do
    # Placeholder for event replay logic
    # In production, would query event store for missed events since last_event_id
    Logger.debug("Replaying missed events for client #{state.client_id} since #{last_event_id}")
    :ok
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end
end
