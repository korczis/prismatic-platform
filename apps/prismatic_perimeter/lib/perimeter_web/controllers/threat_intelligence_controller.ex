defmodule PerimeterWeb.ThreatIntelligenceController do
  @moduledoc """
  REST API controller for threat intelligence operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  GET /api/perimeter/threat-intelligence/:domain

  Queries threat intelligence for an organization's assets.
  """
  def threat_intelligence(conn, %{"domain" => domain}) do
    opts = []

    case PrismaticPerimeter.threat_intelligence(domain, opts) do
      {:ok, threats} ->
        json(conn, %{
          success: true,
          domain: domain,
          threats: threats,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Threat intelligence query failed for #{domain}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Threat intelligence query failed",
          reason: inspect(reason),
          domain: domain
        })
    end
  end
end
