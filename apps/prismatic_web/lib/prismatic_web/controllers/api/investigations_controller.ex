defmodule PrismaticWeb.Api.InvestigationsController do
  @moduledoc """
  REST API controller for Due Diligence investigations.

  Provides programmatic access to investigation management:
  - Create new investigations
  - Query investigation status and findings

  ## Endpoints

  - `POST /api/investigations` - Start new investigation
  - `GET /api/investigations/:id` - Get investigation status + findings

  ## Request/Response Examples

  ### Create Investigation

      POST /api/investigations
      Content-Type: application/json

      {
        "subject": "REDACTED s.r.o."
      }

      # or structured:
      {
        "subject": {
          "name": "REDACTED s.r.o.",
          "ico": "24138819",
          "country": "CZ"
        }
      }

      Response 201:
      {
        "investigation_id": "550e8400-e29b-41d4-a716-446655440000",
        "status": "running",
        "created_at": "2025-10-04T12:00:00Z"
      }

  ### Get Investigation Status

      GET /api/investigations/550e8400-e29b-41d4-a716-446655440000

      Response 200 (completed):
      {
        "investigation_id": "550e8400-...",
        "status": "completed",
        "summary": {
          "recommendation": "conditional_go",
          "overall_risk": "medium",
          "confidence": 0.87,
          "findings_count": 5
        },
        "findings": [
          {
            "id": "finding-123",
            "title": "Entity Identified",
            "category": "identity",
            "risk_level": "low",
            "confidence": 0.95
          }
        ]
      }

      Response 200 (running):
      {
        "investigation_id": "550e8400-...",
        "status": "running",
        "message": "Investigation in progress"
      }

      Response 404:
      {
        "error": "Investigation not found"
      }
  """

  use PrismaticWeb, :controller

  alias Prismatic.Agents.Societies.DueDiligenceSociety
  alias Prismatic.OSINT.Finding
  alias Prismatic.OSINT.Summary

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Creates a new due diligence investigation.

  ## Parameters

  - `subject` (required) - String or map describing investigation subject

  ## Responses

  - 201 Created - Investigation started successfully
  - 400 Bad Request - Invalid subject format
  - 500 Internal Server Error - Failed to start investigation
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"subject" => subject}) when is_binary(subject) or is_map(subject) do
    case DueDiligenceSociety.start(subject) do
      {:ok, investigation_id} ->
        conn
        |> put_status(:created)
        |> json(%{
          investigation_id: investigation_id,
          status: "running",
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to start investigation", reason: inspect(reason)})
    end
  end

  @spec create(term(), term()) :: term()
  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Missing or invalid 'subject' parameter"})
  end

  @doc """
  Retrieves investigation status and findings.

  ## Parameters

  - `id` (path) - Investigation UUID

  ## Responses

  - 200 OK - Investigation found (may be running or completed)
  - 404 Not Found - Investigation doesn't exist
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => investigation_id}) do
    case DueDiligenceSociety.get_status(investigation_id) do
      {:ok, summary} ->
        # Investigation completed - return full summary
        render_completed_investigation(conn, summary)

      {:error, :still_running} ->
        # Investigation in progress
        conn
        |> put_status(:ok)
        |> json(%{
          investigation_id: investigation_id,
          status: "running",
          message: "Investigation in progress. Findings will be available upon completion."
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Investigation not found"})
    end
  end

  # Private helpers

  @spec render_completed_investigation(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp render_completed_investigation(conn, %Summary{} = summary) do
    conn
    |> put_status(:ok)
    |> json(%{
      investigation_id: summary.investigation_id,
      status: "completed",
      subject: summary.subject,
      summary: %{
        recommendation: to_string(summary.recommendation),
        overall_risk: to_string(summary.overall_risk),
        confidence: summary.confidence,
        findings_count: summary.findings_count,
        critical_flags_count: length(summary.critical_flags),
        started_at: summary.started_at,
        completed_at: summary.completed_at,
        duration_seconds: summary.duration_seconds
      },
      critical_flags: Enum.map(summary.critical_flags, &Finding.to_map/1),
      providers_used: summary.providers_used
    })
  end
end
