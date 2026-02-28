defmodule PrismaticPerimeterWeb.SecurityRatingController do
  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticPerimeterWeb.Schemas.{SecurityRatingApi, Common}
  alias PerimeterStandalone.{SecurityRatingService, DiscoveryService}
  require Logger

  tags ["Security Ratings"]

  operation :create,
    summary: "Assess security rating",
    description: "Calculate security rating for a domain",
    request_body: {"Request body", "application/json", SecurityRatingApi.SecurityRatingRequest},
    responses: [
      ok: {"Security rating response", "application/json", SecurityRatingApi.SecurityRatingResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse},
      precondition_required: {"No discovery exists", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def create(conn, params) do
    domain = params["domain"]
    request_id = Logger.metadata()[:request_id]

    Logger.info("[SecurityRatingController] Security rating request for #{domain}",
      request_id: request_id
    )

    # CANONICAL Phase 3 implementation - calculate from persisted discovery data
    case get_latest_discovery_and_calculate_rating(domain) do
      {:ok, rating} ->
        # 200 - Rating calculated successfully
        response = %{
          domain: domain,
          rating: %{
            grade: rating.grade,
            score: rating.score,
            factors: rating.factors,
            discovery_id: rating.discovery_id,
            assessed_at: DateTime.to_iso8601(rating.calculated_at)
          }
        }

        conn
        |> put_status(:ok)
        |> json(response)

      {:error, :no_discovery} ->
        # 428 - Precondition Required (no discovery exists)
        Logger.warning("[SecurityRatingController] No discovery found for #{domain}")

        conn
        |> put_status(428)
        |> json(%{
          error: "precondition_required",
          message: "No discovery data exists for this domain. Please run discovery first.",
          domain: domain
        })

      {:error, :invalid_domain} ->
        # 400 - Bad Request
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: "invalid_domain",
          message: "The provided domain format is invalid",
          domain: domain
        })

      {:error, reason} ->
        # 500 - Internal Server Error
        Logger.error("[SecurityRatingController] Failed to calculate rating: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: "internal_error",
          message: "Failed to calculate security rating"
        })
    end
  end

  operation :show,
    summary: "Get security rating",
    description: "Retrieve existing security rating for a domain",
    parameters: [
      domain: [
        in: :path,
        description: "Domain name",
        type: :string,
        required: true
      ]
    ],
    responses: [
      ok: {"Security rating", "application/json", SecurityRatingApi.SecurityRatingResponse},
      not_found: {"Not found", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def show(conn, %{"domain" => domain}) do
    case get_latest_discovery_and_calculate_rating(domain) do
      {:ok, rating} ->
        response = %{
          domain: domain,
          rating: %{
            grade: rating.grade,
            score: rating.score,
            factors: rating.factors,
            discovery_id: rating.discovery_id,
            assessed_at: DateTime.to_iso8601(rating.calculated_at)
          }
        }

        conn
        |> put_status(:ok)
        |> json(response)

      {:error, :no_discovery} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: "not_found",
          message: "No security rating found for this domain",
          domain: domain
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          error: "not_found",
          message: "No security rating found for this domain",
          domain: domain
        })
    end
  end

  # Private helper function
  defp get_latest_discovery_and_calculate_rating(domain) do
    case DiscoveryService.list_discoveries(domain, limit: 1) do
      {:ok, [discovery | _]} ->
        SecurityRatingService.calculate_rating(discovery)
      {:ok, []} ->
        {:error, :no_discovery}
      {:error, reason} ->
        {:error, reason}
    end
  end
end
