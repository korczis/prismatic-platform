defmodule PrismaticPerimeterWeb.SecurityRatingController do
  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticPerimeterWeb.Schemas.{SecurityRatingApi, Common}

  tags ["Security Ratings"]

  operation :create,
    summary: "Assess security rating",
    description: "Calculate security rating for a domain",
    request_body: {"Request body", "application/json", SecurityRatingApi.SecurityRatingRequest},
    responses: [
      ok: {"Security rating response", "application/json", SecurityRatingApi.SecurityRatingResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse},
      unauthorized: {"Unauthorized", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]

  def create(conn, params) do
    # TODO: Implement actual security rating logic
    # For now, return mock data
    domain = params["domain"]

    response = %{
      domain: domain,
      rating: %{
        grade: "B",
        score: 780,
        industry_percentile: 72,
        confidence: 0.95,
        factors: %{
          network_security: 85,
          application_security: 78,
          endpoint_security: 90,
          patching_cadence: 70
        },
        assessed_at: DateTime.utc_now() |> DateTime.to_iso8601()
      },
      history: if(params["include_history"], do: [
        %{date: "2026-01-15", grade: "B", score: 770},
        %{date: "2026-01-01", grade: "C", score: 750}
      ], else: nil)
    }

    conn
    |> put_status(:ok)
    |> json(response)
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
    response = %{
      domain: domain,
      rating: %{
        grade: "B",
        score: 780,
        industry_percentile: 72,
        confidence: 0.95,
        assessed_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    conn
    |> put_status(:ok)
    |> json(response)
  end
end
