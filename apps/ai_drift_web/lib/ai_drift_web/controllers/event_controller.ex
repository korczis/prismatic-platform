defmodule AiDriftWeb.EventController do
  @moduledoc """
  Event ingestion and management API controller
  """

  use AiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AiDriftWeb.Schemas.{EventApi, Common}

  tags ["Events"]

  operation :create,
    summary: "Ingest events",
    request_body: {"Event request", "application/json", EventApi.EventRequest},
    responses: [
      ok: {"Event response", "application/json", EventApi.EventResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  POST /api/v1/events
  Ingest one or more AI decision events
  """
  def create(conn, %{"events" => events}) do
    # TODO: Integrate with AiDrift.Ingestion.EventProcessor
    # For now, return mock successful response
    event_ids =
      Enum.map(events, fn _ ->
        Ecto.UUID.generate()
      end)

    json(conn, %{
      success: true,
      processed: length(events),
      failed: 0,
      event_ids: event_ids,
      errors: []
    })
  end

  operation :index,
    summary: "List events",
    parameters: [
      page: [in: :query, type: :integer, description: "Page number"],
      per_page: [in: :query, type: :integer, description: "Items per page"],
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      event_type: [in: :query, type: :string, description: "Filter by event type"]
    ],
    responses: [
      ok: {"Event list", "application/json", EventApi.EventList},
      unauthorized: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/events
  List events with pagination and filtering
  """
  def index(conn, params) do
    # TODO: Integrate with AiDrift event storage
    # For now, return mock empty list
    page = Map.get(params, "page", "1") |> String.to_integer()
    per_page = Map.get(params, "per_page", "50") |> String.to_integer()

    json(conn, %{
      events: [],
      meta: %{
        total: 0,
        page: page,
        per_page: per_page,
        total_pages: 0
      }
    })
  end

  operation :show,
    summary: "Get event details",
    parameters: [
      id: [in: :path, type: :string, description: "Event ID"]
    ],
    responses: [
      ok: {"Event", "application/json", EventApi.Event},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  @doc """
  GET /api/v1/events/:id
  Get specific event details
  """
  def show(conn, %{"id" => _id}) do
    # TODO: Integrate with AiDrift event storage
    # For now, return not found
    conn
    |> put_status(:not_found)
    |> json(%{
      error: %{
        code: "not_found",
        message: "Event not found"
      }
    })
  end
end
