defmodule Prismatic.MCP.StreamController do
  @moduledoc """
  Phoenix controller for SSE streaming endpoints.

  Provides HTTP endpoints for real-time event streaming:
  - GET /mcp/stream/:topic - Stream events from a specific topic
  - GET /mcp/stream/all - Stream all MCP events

  ## Example Usage

      # JavaScript client:
      const eventSource = new EventSource('/mcp/stream/mcp:system');

      eventSource.addEventListener('instance_registered', (event) => {
        const data = JSON.parse(event.data);
        console.log('Instance registered:', data);
      });

      eventSource.addEventListener('health_check', (event) => {
        const data = JSON.parse(event.data);
        console.log('Health check:', data);
      });

      // Close when done
      eventSource.close();
  """

  use Plug.Router

  plug(:match)
  plug(:dispatch)

  alias Prismatic.MCP.{PubSub, Stream}

  # GET /stream/:topic - Stream events from a specific topic
  # Parameters: topic (one of: "mcp:system", "mcp:coordination", "mcp:tools", "mcp:cache")
  get "/stream/:topic" do
    topic = conn.params["topic"]

    cond do
      topic not in PubSub.topics() ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(
          400,
          Jason.encode!(%{
            error: "Invalid topic",
            valid_topics: PubSub.topics()
          })
        )

      true ->
        conn
        |> put_resp_header("cache-control", "no-cache")
        |> put_resp_header("connection", "keep-alive")
        |> put_resp_content_type("text/event-stream")
        |> send_chunked(200)
        |> Stream.start_streaming(topic)
    end
  end

  # GET /stream/all - Stream all MCP events from all topics
  # Subscribes to all topics simultaneously and merges events
  get "/stream/all" do
    conn =
      conn
      |> put_resp_header("cache-control", "no-cache")
      |> put_resp_header("connection", "keep-alive")
      |> put_resp_content_type("text/event-stream")
      |> send_chunked(200)

    # Subscribe to all topics
    Enum.each(PubSub.topics(), &PubSub.subscribe/1)

    # Start streaming with all topics
    stream_all_topics(conn)
  end

  # Health check endpoint
  get "/health" do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(%{status: "ok", service: "mcp-stream"}))
  end

  match _ do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(404, Jason.encode!(%{error: "Not found"}))
  end

  # Private Functions

  defp stream_all_topics(conn) do
    receive do
      {:mcp_event, event} ->
        case send_sse_event(conn, event) do
          {:ok, conn} ->
            stream_all_topics(conn)

          {:error, _reason} ->
            cleanup_all_subscriptions()
            conn
        end
    after
      60_000 ->
        cleanup_all_subscriptions()
        conn
    end
  end

  @spec send_sse_event(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp send_sse_event(conn, event) do
    event_type = to_string(event.type)
    json_data = Jason.encode!(event)

    sse_data = """
    event: #{event_type}
    data: #{json_data}

    """

    chunk(conn, sse_data)
  end

  defp cleanup_all_subscriptions do
    Enum.each(PubSub.topics(), &PubSub.unsubscribe/1)
  end
end
