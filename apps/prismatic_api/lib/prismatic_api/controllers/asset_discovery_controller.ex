# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticApi.Controllers.AssetDiscoveryController do
  @moduledoc """
  Controller for synchronous asset discovery endpoints.

  Implements the canonical MVP specification for Phase 2:
  - POST /api/v1/asset-discovery - Synchronous discovery (blocks until complete)
  - GET /api/v1/asset-discovery/{id} - Retrieve discovery results
  """

  use Phoenix.Controller, formats: [:json]

  alias PrismaticApi.AssetDiscovery.Pipeline

  require Logger

  @doc """
  POST /api/v1/asset-discovery

  STRICT MODE: All-or-nothing synchronous discovery.
  Blocks until all analysis is complete (3-60 seconds).

  Request body:
    {
      "domain": "example.com" # REAL:DOCTEST_OK - documentation/test example
    }

  Success Response (201):
    {
      "discovery_id": "disc_a1b2c3d4e5f6",
      "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
      "status": "completed",  // ALWAYS "completed" on success
      "started_at": "2026-02-02T14:30:00.123456Z",
      "completed_at": "2026-02-02T14:30:08.654321Z",
      "assets": [...]  // ALWAYS contains all 3 types (dns, tls, http)
    }

  Error Responses:
    - 400: Invalid domain format
    - 424: ANY analyzer failed (DNS OR TLS OR HTTP)
    - 503: Database unavailable
    - 500: Unexpected error

  STRICT RULES:
    - If ANY analyzer fails -> 424, NOTHING persisted
    - If DB unavailable -> 503, NOTHING persisted
    - Only 201 responses have persisted data
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"domain" => domain}) when is_binary(domain) do
    Logger.info("Asset discovery requested for domain: #{domain}")

    case Pipeline.discover(domain) do
      {:ok, discovery_data} ->
        Logger.info("Asset discovery completed for domain: #{domain}")

        conn
        |> put_status(:created)
        |> json(discovery_data)

      {:error, :invalid_domain} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          "error" => "invalid_domain",
          "message" => "The provided domain format is invalid"
        })

      {:error, :database_unavailable} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          "error" => "database_unavailable",
          "message" => "Database connection is unavailable"
        })

      {:error, :all_analyzers_failed} ->
        conn
        # Failed Dependency
        |> put_status(424)
        |> json(%{
          "error" => "upstream_dependency_failed",
          "message" => "All analysis components failed to retrieve data"
        })

      {:error, reason} ->
        Logger.error("Asset discovery failed: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          "error" => "internal_server_error",
          "message" => "An unexpected error occurred during discovery"
        })
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      "error" => "missing_domain",
      "message" => "The 'domain' field is required in the request body"
    })
  end

  @doc """
  GET /api/v1/asset-discovery/{id}

  STRICT MODE: Only retrieves COMPLETED discoveries.
  Failed discoveries are NEVER persisted, so they cannot be retrieved.

  Success Response (200):
    {
      "discovery_id": "disc_a1b2c3d4e5f6",
      "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
      "status": "completed",  // ALWAYS "completed"
      "started_at": "2026-02-02T14:30:00.123456Z",
      "completed_at": "2026-02-02T14:30:08.654321Z",
      "assets": [...]  // ALWAYS contains all 3 types
    }

  Error Responses:
    - 404: Discovery not found (or never existed due to failure)
    - 503: Database unavailable
    - 500: Unexpected error
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => discovery_id}) when is_binary(discovery_id) do
    case Pipeline.get_discovery(discovery_id) do
      {:ok, discovery_data} ->
        json(conn, discovery_data)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          "error" => "not_found",
          "message" => "Discovery with the specified ID was not found"
        })

      {:error, reason} ->
        Logger.error("Failed to retrieve discovery: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          "error" => "internal_server_error",
          "message" => "An unexpected error occurred"
        })
    end
  end

  def show(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      "error" => "missing_id",
      "message" => "Discovery ID is required"
    })
  end
end
