# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticPerimeterWeb.SecurityRatingController do
  @moduledoc """
  REST API controller for security rating assessment and retrieval.
  """
  use PrismaticPerimeterWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Prismatic.Perimeter.SecurityRatingService
  alias PrismaticPerimeterWeb.{MemoryStore, PhaseGuard}
  alias PrismaticPerimeterWeb.Schemas.{Common, SecurityRatingApi}
  alias PrismaticPerimeterWeb.SecurityRating.Calculator

  require Logger

  tags(["Security Ratings"])

  operation(:create,
    summary: "Assess security rating",
    description: "Calculate security rating for a domain (Phase 3)",
    request_body: {"Request body", "application/json", SecurityRatingApi.SecurityRatingRequest},
    responses: [
      ok: {"Security rating response", "application/json", SecurityRatingApi.SecurityRatingResponse},
      bad_request: {"Invalid request", "application/json", Common.ErrorResponse},
      precondition_required: {"No discovery exists", "application/json", Common.ErrorResponse},
      service_unavailable: {"Phase disabled", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc "POST — computes the A–F security rating for a domain (with optional database persistence)."
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    domain = params["domain"]
    request_id = Logger.metadata()[:request_id]

    Logger.info("[SecurityRatingController] Security rating request for #{domain}",
      request_id: request_id
    )

    # Check if Phase 3 is enabled
    if PhaseGuard.phase_enabled?(3) do
      # Phase-aware rating calculation
      result =
        if PhaseGuard.phase_enabled?(5) do
          # Phase 5: Use database service
          SecurityRatingService.calculate_and_persist_rating(domain)
        else
          # Phase 3-4: Memory-based calculation
          calculate_rating_from_memory(domain)
        end

      case result do
        {:ok, rating} ->
          # 200 - Rating calculated successfully
          response = %{
            domain: domain,
            rating: %{
              grade: rating.grade,
              score: rating.score,
              factors: rating.factors,
              discovery_id: Map.get(rating, :discovery_id),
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
    else
      conn
      |> put_status(:service_unavailable)
      |> json(%{
        error: "phase_disabled",
        message: "Security rating (Phase 3) is not enabled",
        enabled_phases: PhaseGuard.enabled_phases()
      })
    end
  end

  operation(:show,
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
      not_found: {"Not found", "application/json", Common.ErrorResponse},
      service_unavailable: {"Phase disabled", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc "GET — returns the most recently persisted security rating for the supplied domain."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"domain" => domain}) do
    # Check if Phase 3 is enabled
    if PhaseGuard.phase_enabled?(3) do
      result =
        if PhaseGuard.phase_enabled?(5) do
          # Phase 5: Get from database
          SecurityRatingService.get_rating(domain)
        else
          # Phase 3-4: Get from memory store
          MemoryStore.get_rating(domain)
        end

      case result do
        {:ok, rating} ->
          response = %{
            domain: domain,
            rating: %{
              grade: rating.grade,
              score: rating.score,
              factors: rating.factors,
              discovery_id: Map.get(rating, :discovery_id),
              assessed_at: DateTime.to_iso8601(rating.calculated_at)
            }
          }

          conn
          |> put_status(:ok)
          |> json(response)

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: "not_found",
            message: "No security rating found for this domain",
            domain: domain
          })
      end
    else
      conn
      |> put_status(:service_unavailable)
      |> json(%{
        error: "phase_disabled",
        message: "Security rating (Phase 3) is not enabled",
        enabled_phases: PhaseGuard.enabled_phases()
      })
    end
  end

  # Private helper for memory-based rating calculation
  defp calculate_rating_from_memory(domain) do
    # Find the most recent discovery for this domain
    with discovery_ids when discovery_ids != [] <- MemoryStore.list_discoveries(),
         discoveries = Enum.map(discovery_ids, &MemoryStore.get_discovery/1),
         domain_discoveries =
           Enum.filter(discoveries, fn
             {:ok, disc} -> disc.domain == domain
             _ -> false
           end),
         {:ok, latest_discovery} <-
           (case domain_discoveries do
              [] ->
                {:error, :no_discovery}

              discs ->
                latest =
                  discs
                  |> Enum.map(fn {:ok, disc} -> disc end)
                  |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
                  |> List.first()

                {:ok, latest}
            end) do
      # Calculate rating using pure computation
      rating = Calculator.calculate(latest_discovery)

      # Add discovery_id reference
      rating_with_id = Map.put(rating, :discovery_id, latest_discovery.discovery_id)

      # Store in memory
      :ok = MemoryStore.store_rating(domain, rating_with_id)

      {:ok, rating_with_id}
    else
      _ -> {:error, :no_discovery}
    end
  end
end
