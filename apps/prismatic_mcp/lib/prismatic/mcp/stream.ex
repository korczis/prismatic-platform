defmodule Prismatic.MCP.Stream do
  @moduledoc """
  Server-Sent Events (SSE) streaming for MCP Gateway - Phase 3.

  Provides real-time event streaming to web clients using SSE:
  - Topic-based event subscriptions
  - Automatic PubSub integration
  - Connection keep-alive with heartbeat
  - Client disconnect handling

  ## Usage

      # In a Phoenix controller:
      @spec events(term(), term()) :: term()
      def events(conn, %{"topic" => topic}) do
        conn
        |> put_resp_content_type("text/event-stream")
        |> send_chunked(200)
        |> Stream.start_streaming(topic)
      end
  """

  require Logger
  import Plug.Conn, only: [chunk: 2]
  alias Prismatic.MCP.PubSub

  # 30 seconds
  @heartbeat_interval 30_000

  @doc """
  Start streaming events from a topic to an SSE connection.

  ## Parameters

  - `conn` - Plug.Conn with chunked response started
  - `topic` - PubSub topic to stream (e.g., "mcp:system")
  - `opts` - Options
    - `:filter` - Filter function for events
    - `:heartbeat` - Send heartbeat comments (default: true)

  ## Examples

      conn
      |> put_resp_content_type("text/event-stream")
      |> send_chunked(200)
      |> Stream.start_streaming("mcp:system")
  """
  @spec start_streaming(term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_streaming(conn, topic, opts \\ []) do
    # Subscribe to PubSub topic
    filter_fn = Keyword.get(opts, :filter)
    :ok = PubSub.subscribe(topic, filter: filter_fn)

    send_heartbeat? = Keyword.get(opts, :heartbeat, true)

    Logger.info("Started SSE stream for topic: #{topic}")

    # Send initial comment
    {:ok, conn} = chunk(conn, ": connected to #{topic}\n\n")

    # Schedule heartbeat if enabled
    if send_heartbeat? do
      schedule_heartbeat()
    end

    # Enter event loop
    stream_loop(conn, topic, send_heartbeat?)
  end

  # Private Functions

  defp stream_loop(conn, topic, send_heartbeat?) do
    receive do
      {:mcp_event, event} ->
        case send_event(conn, event) do
          {:ok, conn} ->
            stream_loop(conn, topic, send_heartbeat?)

          {:error, reason} ->
            Logger.info("SSE stream ended: #{inspect(reason)}")
            cleanup(topic)
            conn
        end

      :heartbeat ->
        case send_heartbeat(conn) do
          {:ok, conn} ->
            if send_heartbeat? do
              schedule_heartbeat()
            end

            stream_loop(conn, topic, send_heartbeat?)

          {:error, reason} ->
            Logger.info("SSE stream ended on heartbeat: #{inspect(reason)}")
            cleanup(topic)
            conn
        end
    after
      60_000 ->
        # Timeout after 60 seconds of no events
        Logger.info("SSE stream timeout (no events for 60s)")
        cleanup(topic)
        conn
    end
  end

  defp send_event(conn, event) do
    # Format as SSE event
    sse_data = format_sse_event(event)

    case chunk(conn, sse_data) do
      {:ok, conn} ->
        :telemetry.execute(
          [:mcp, :stream, :event_sent],
          %{},
          %{event_type: event.type}
        )

        {:ok, conn}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp send_heartbeat(conn) do
    # Send SSE comment as heartbeat
    chunk(conn, ": heartbeat\n\n")
  end

  defp format_sse_event(event) do
    # SSE format:
    # event: <event_type>
    # data: <json_data>
    # \n
    event_type = to_string(event.type)
    json_data = Jason.encode!(event)

    """
    event: #{event_type}
    data: #{json_data}

    """
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp cleanup(topic) do
    PubSub.unsubscribe(topic)
    Logger.debug("Cleaned up SSE stream for topic: #{topic}")
  end
end
