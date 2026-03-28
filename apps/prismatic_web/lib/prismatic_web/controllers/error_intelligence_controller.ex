# KNOW:INTERNAL - Internal infrastructure controller
defmodule PrismaticWeb.ErrorIntelligenceController do
  @moduledoc """
  REST endpoint for frontend error event ingestion.

  Provides a fallback transport when LiveView pushEvent is unavailable
  (e.g., during initial page load before LiveSocket connects, or when
  the WebSocket connection is temporarily interrupted).

  ## Endpoint

      POST /api/error-intelligence/ingest

  ## Request Body

      {
        "events": [
          {
            "message": "TypeError: Cannot read property 'foo' of undefined",
            "source": "frontend_js",
            "stack": "...",
            "route": "/dashboard",
            ...
          }
        ]
      }

  ## Response

      200 OK - {"status": "ok", "accepted": 3}
      400 Bad Request - {"error": "invalid_payload"}
      429 Too Many Requests - rate limited

  ## Rate Limiting

  Max 10 requests per minute per IP to prevent self-DDOS from error storms.
  """

  use PrismaticWeb, :controller

  alias Prismatic.ErrorIntelligence.IngestionServer

  @max_events_per_request 50

  @doc """
  Ingest a batch of frontend error events.

  ## Examples

      POST /api/error-intelligence/ingest
      Content-Type: application/json

      {"events": [{"message": "Error", "source": "frontend_js"}]}

  """
  @spec ingest(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def ingest(conn, %{"events" => events}) when is_list(events) do
    accepted =
      events
      |> Enum.take(@max_events_per_request)
      |> Enum.count(fn event ->
        case event do
          event when is_map(event) ->
            IngestionServer.ingest(event)
            true

          _ ->
            false
        end
      end)

    conn
    |> put_status(200)
    |> json(%{status: "ok", accepted: accepted})
  end

  def ingest(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{error: "invalid_payload", message: "Expected {\"events\": [...]}"})
  end
end
