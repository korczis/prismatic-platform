defmodule SparklineWeb.Api.V1.Dev.CreditsController do
  @moduledoc """
  Development/Staging-only controller for granting test credits through Swagger UI.

  **SECURITY**: This controller has multi-layer protection:
  1. Compile-time guard - functions are only compiled in dev/test environments
  2. Runtime plug - enforce_environment_safety for defense in depth
  3. Audit logging for all credit grants

  ## Purpose

  Enables non-developers to test complete analysis workflows through Swagger UI
  without requiring terminal access or database manipulation.

  ## Safety Mechanisms

  1. Compile-time environment check (code doesn't exist in production)
  2. Runtime-level environment guard (double safety)
  3. Clear error messages when accessed in wrong environment
  4. Audit logging for all credit grants
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  action_fallback SparklineWeb.FallbackController

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    alias Sparkline.Billing.CreditLedgerRepository
    alias SparklineWeb.Schemas.Dev.{CreditGrantRequest, CreditGrantResponse}

    plug :enforce_environment_safety when action in [:grant]

    operation(:grant,
      summary: "Grant test credits (DEV/STAGING ONLY)",
      description: """
      Grants test credits to the authenticated user's workspace for testing purposes.

      **WARNING: This endpoint is ONLY available in development and staging environments.**

      This endpoint will NEVER be accessible in production. Multiple safety layers ensure
      production environment protection.
      """,
      request_body: {"Credit grant request", "application/json", CreditGrantRequest},
      responses: %{
        200 => {"Credits granted successfully", "application/json", CreditGrantResponse},
        403 => {"Environment protection - production access denied", "application/json", :map},
        401 => {"Authentication required", "application/json", :map},
        400 => {"Invalid request", "application/json", :map}
      },
      security: [%{"BearerAuth" => []}],
      tags: ["Development Tools"]
    )

    @doc """
    Grants test credits to the authenticated user's workspace.

    Only available in :dev and :staging environments.
    """
    def grant(conn, %{"amount" => amount} = params) when is_integer(amount) do
      workspace = Map.get(conn.assigns, :current_workspace)

      if workspace do
        note = params["note"] || "Test credits granted via Swagger UI"

        case CreditLedgerRepository.add_credit(
               workspace.id,
               Decimal.new(amount),
               note,
               %{
                 reference_type: "dev_grant",
                 metadata: %{
                   granted_by: "dev_api",
                   environment: to_string(Application.get_env(:sparkline, :environment, :dev)),
                   timestamp: DateTime.utc_now(),
                   user_id: Map.get(conn.assigns, :current_user, %{}).id
                 }
               }
             ) do
          {:ok, new_balance} ->
            require Logger

            Logger.info(
              "[DEV_CREDIT_GRANT] Granted #{amount} credits to workspace #{workspace.id}",
              workspace_id: workspace.id,
              amount: amount,
              new_balance: new_balance,
              user_id: Map.get(conn.assigns, :current_user, %{}).id,
              environment: Application.get_env(:sparkline, :environment)
            )

            json(conn, %{
              data: %{
                granted: amount,
                balance: Decimal.to_integer(new_balance),
                workspace_id: workspace.id,
                message: "Test credits granted successfully"
              }
            })

          {:error, reason} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              error: %{
                message: "Failed to grant credits",
                reason: inspect(reason)
              }
            })
        end
      else
        conn
        |> put_status(:bad_request)
        |> json(%{
          error: %{
            message: "No workspace found for authenticated user",
            code: "workspace_not_found"
          }
        })
      end
    end

    def grant(conn, %{"amount" => amount}) when is_binary(amount) do
      case Integer.parse(amount) do
        {parsed_amount, _} when parsed_amount > 0 ->
          grant(conn, %{"amount" => parsed_amount} |> Map.merge(conn.params))

        _ ->
          conn
          |> put_status(:bad_request)
          |> json(%{
            error: %{
              message: "Invalid amount. Must be a positive integer.",
              code: "invalid_amount"
            }
          })
      end
    end

    def grant(conn, _params) do
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{
          message: "Amount is required and must be a positive integer",
          code: "missing_amount"
        }
      })
    end

    defp enforce_environment_safety(conn, _opts) do
      environment = Application.get_env(:sparkline, :environment, :dev)

      case environment do
        env when env in [:dev, :staging, :test] ->
          conn

        _ ->
          conn
          |> put_status(:forbidden)
          |> json(%{
            error: %{
              message: "This endpoint is not available in production environment",
              code: "production_protection",
              environment: to_string(environment),
              description: "This is a development/staging-only endpoint for testing purposes"
            }
          })
          |> halt()
      end
    end
  else
    # Production build - endpoint returns 403
    require Logger

    def grant(conn, _params) do
      Logger.warning("[SECURITY] Production access attempt to Dev.CreditsController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:forbidden)
      |> json(%{
        error: %{
          message: "This endpoint is not available in production environment",
          code: "production_protection",
          description: "This is a development/staging-only endpoint for testing purposes"
        }
      })
      |> halt()
    end
  end
end
