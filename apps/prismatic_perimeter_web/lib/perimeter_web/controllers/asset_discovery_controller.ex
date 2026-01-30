defmodule PrismaticPerimeterWeb.AssetDiscoveryController do
  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticPerimeterWeb.Schemas.{AssetDiscoveryApi, Common}

  tags ["Asset Discovery"]

  operation :create,
    summary: "Discover assets",
    description: "Start asset discovery for a target",
    request_body: {"Request body", "application/json", AssetDiscoveryApi.AssetDiscoveryRequest},
    responses: [
      created: {"Discovery started", "application/json", AssetDiscoveryApi.AssetDiscoveryResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def create(conn, params) do
    # Mock asset discovery response
    discovery_id = "disc_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

    response = %{
      target: params["target"],
      discovery_id: discovery_id,
      status: "in_progress",
      assets_found: 0,
      assets: [],
      started_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      completed_at: nil
    }

    conn
    |> put_status(:created)
    |> json(response)
  end

  operation :show,
    summary: "Get discovery status",
    description: "Retrieve asset discovery results",
    parameters: [
      discovery_id: [in: :path, description: "Discovery ID", type: :string, required: true]
    ],
    responses: [
      ok: {"Discovery results", "application/json", AssetDiscoveryApi.AssetDiscoveryResponse},
      not_found: {"Not found", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def show(conn, %{"discovery_id" => discovery_id}) do
    response = %{
      target: "example.com",
      discovery_id: discovery_id,
      status: "completed",
      assets_found: 15,
      assets: [
        %{
          id: "asset_123",
          type: "domain",
          value: "api.example.com",
          discovered_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          confidence: 0.98,
          metadata: %{
            dns_records: ["A", "AAAA", "MX"],
            parent_domain: "example.com"
          },
          risk_score: 45
        }
      ],
      started_at: DateTime.utc_now() |> DateTime.add(-300, :second) |> DateTime.to_iso8601(),
      completed_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    conn
    |> put_status(:ok)
    |> json(response)
  end

  operation :index,
    summary: "List assets",
    description: "List discovered assets with filtering",
    parameters: [
      target: [in: :query, description: "Filter by target", type: :string],
      type: [in: :query, description: "Filter by asset type", type: :string],
      page: [in: :query, description: "Page number", type: :integer],
      per_page: [in: :query, description: "Items per page", type: :integer]
    ],
    responses: [
      ok: {"Asset list", "application/json", AssetDiscoveryApi.AssetList}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def index(conn, params) do
    page = Map.get(params, "page", 1)
    per_page = Map.get(params, "per_page", 20)

    response = %{
      assets: [
        %{
          id: "asset_123",
          type: "domain",
          value: "api.example.com",
          discovered_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          confidence: 0.98,
          risk_score: 45
        }
      ],
      meta: %{
        total: 42,
        page: page,
        per_page: per_page,
        total_pages: 3
      }
    }

    conn
    |> put_status(:ok)
    |> json(response)
  end
end
