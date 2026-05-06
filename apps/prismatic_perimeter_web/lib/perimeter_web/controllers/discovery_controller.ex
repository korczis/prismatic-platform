defmodule PrismaticPerimeterWeb.DiscoveryController do
  @moduledoc """
  Discovery API Controller implementing STRICT atomic persistence.

  ## Response Codes (CANONICAL)

  - 201 Created: Discovery completed successfully, ALL data persisted
  - 424 Failed Dependency: Network analysis failed, NOTHING persisted
  - 503 Service Unavailable: Database failure, NOTHING persisted
  - 404 Not Found: Discovery not found (only completed discoveries are returned)
  """

  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticPerimeterWeb.Discovery.Orchestrator
  alias PrismaticPerimeterWeb.Schemas.{Common, DiscoveryApi}

  require Logger

  tags(["Discovery"])

  operation(:create,
    summary: "Start discovery",
    description: """
    Performs STRICT atomic discovery for a domain.
    ALL network analysis must succeed or NOTHING is persisted.
    """,
    request_body: {"Discovery request", "application/json", DiscoveryApi.DiscoveryRequest},
    responses: [
      created: {"Discovery completed", "application/json", DiscoveryApi.DiscoveryResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse},
      failed_dependency: {"Network analysis failed", "application/json", Common.ErrorResponse},
      service_unavailable: {"Database unavailable", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc "POST — performs atomic attack-surface discovery for a domain (all-or-nothing persistence)."
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    domain = params["domain"]
    request_id = Logger.metadata()[:request_id]

    Logger.info("[DiscoveryController] Discovery request for #{domain}",
      request_id: request_id
    )

    # Validate domain
    if valid_domain?(domain) do
      opts = [
        depth: String.to_existing_atom(params["depth"] || "standard"),
        request_id: request_id
      ]

      case Orchestrator.discover(domain, opts) do
        {:ok, discovery} ->
          # 201 - Complete success
          conn
          |> put_status(:created)
          |> json(%{
            discovery_id: discovery.discovery_id,
            domain: discovery.domain,
            status: "completed",
            assets_discovered: length(discovery.assets),
            assets: format_assets(discovery.assets),
            dns_analysis: discovery.dns_analysis,
            tls_analysis: discovery.tls_analysis,
            http_analysis: discovery.http_analysis,
            started_at: discovery.started_at,
            completed_at: discovery.completed_at
          })

        {:error, :dependency_failed} ->
          # 424 - Network analysis failed, NOTHING persisted
          conn
          |> put_status(424)
          |> json(%{
            error: "failed_dependency",
            message: "Network analysis failed. No data was persisted.",
            domain: domain
          })

        {:error, :service_unavailable} ->
          # 503 - Database failed
          conn
          |> put_status(:service_unavailable)
          |> json(%{
            error: "service_unavailable",
            message: "Database service is unavailable. No data was persisted.",
            domain: domain
          })
      end
    else
      # 400 - Invalid domain
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: "invalid_domain",
        message: "The provided domain is invalid",
        domain: domain
      })
    end
  end

  operation(:show,
    summary: "Get discovery",
    description: "Retrieve a completed discovery by ID",
    parameters: [
      discovery_id: [
        in: :path,
        description: "Discovery ID",
        type: :string,
        required: true
      ]
    ],
    responses: [
      ok: {"Discovery details", "application/json", DiscoveryApi.DiscoveryResponse},
      not_found: {"Discovery not found", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc "GET — fetches a previously persisted discovery result by `discovery_id`."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"discovery_id" => discovery_id}) do
    case Orchestrator.get_discovery(discovery_id) do
      {:ok, discovery} ->
        conn
        |> put_status(:ok)
        |> json(%{
          discovery_id: discovery.discovery_id,
          domain: discovery.domain,
          status: "completed",
          assets_discovered: length(discovery.assets),
          assets: format_assets(discovery.assets),
          dns_analysis: discovery.dns_analysis,
          tls_analysis: discovery.tls_analysis,
          http_analysis: discovery.http_analysis,
          started_at: discovery.started_at,
          completed_at: discovery.completed_at
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: "not_found",
          message: "Discovery not found or not completed",
          discovery_id: discovery_id
        })
    end
  end

  operation(:index,
    summary: "List discoveries",
    description: "List completed discoveries for a domain",
    parameters: [
      domain: [
        in: :query,
        description: "Filter by domain",
        type: :string,
        required: true
      ],
      limit: [
        in: :query,
        description: "Maximum results",
        type: :integer
      ]
    ],
    responses: [
      ok: {"Discovery list", "application/json", DiscoveryApi.DiscoveryList}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc "GET — lists discovery results with optional pagination/filtering query params."
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    domain = params["domain"]
    limit = String.to_integer(params["limit"] || "10")

    if valid_domain?(domain) do
      case Orchestrator.list_discoveries(domain, limit: limit) do
        {:ok, discoveries} ->
          conn
          |> put_status(:ok)
          |> json(%{
            domain: domain,
            discoveries: Enum.map(discoveries, &format_discovery/1),
            count: length(discoveries)
          })

        {:error, _} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{
            error: "internal_error",
            message: "Failed to retrieve discoveries"
          })
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: "invalid_domain",
        message: "The provided domain is invalid",
        domain: domain
      })
    end
  end

  # Private functions

  @spec valid_domain?(String.t() | nil) :: boolean()
  defp valid_domain?(nil), do: false

  defp valid_domain?(domain) do
    # Basic domain validation
    String.match?(domain, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?(\.[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?)*$/)
  end

  @spec format_assets([map()]) :: [map()]
  defp format_assets(assets) do
    Enum.map(assets, fn asset ->
      %{
        type: asset.type,
        confidence: asset.confidence,
        data: asset.data
      }
    end)
  end

  @spec format_discovery(map()) :: map()
  defp format_discovery(discovery) do
    %{
      discovery_id: discovery.discovery_id,
      status: "completed",
      assets_discovered: length(discovery.assets),
      started_at: discovery.started_at,
      completed_at: discovery.completed_at
    }
  end
end
