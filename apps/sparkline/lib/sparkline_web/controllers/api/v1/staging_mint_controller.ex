defmodule SparklineWeb.Api.V1.StagingMintController do
  @moduledoc """
  Staging-only JWT token minting endpoint for testing.

  **SECURITY**: This controller has multi-layer protection:
  1. Compile-time guard - functions are only compiled in dev/test environments
  2. Runtime guard - staging_environment?() check for defense in depth

  Creates a test JWT token for staging environment testing.
  Protected by environment check - only works when STAGING_ENV=true.
  """
  use SparklineWeb, :controller

  alias SparklineWeb.JsonUtils

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    require Logger

    def mint_token(conn, _params) do
      if staging_environment?() do
        user_id = Ecto.UUID.generate()
        workspace_id = Ecto.UUID.generate()

        test_user = %Sparkline.Auth.User{
          id: user_id,
          email: "staging-test@futuretics.com",
          confirmed_at: DateTime.utc_now(),
          inserted_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }

        claims = %{
          "typ" => "access",
          "email" => test_user.email,
          "workspace_id" => workspace_id
        }

        case Sparkline.Auth.Guardian.encode_and_sign(test_user, claims, ttl: {1, :hour}) do
          {:ok, token, _claims} ->
            Logger.info("Minted staging test JWT token")

            conn
            |> put_status(:ok)
            |> JsonUtils.safe_json(%{
              jwt_token: token,
              user: %{
                id: user_id,
                email: test_user.email,
                workspace_id: workspace_id
              },
              expires_in: 3600,
              message: "Staging test token generated",
              usage: "curl -H 'Authorization: Bearer #{token}' #{url(~p"/api/v1/analyze_jwt")}"
            })

          {:error, reason} ->
            conn
            |> put_status(:internal_server_error)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "token_generation_failed",
                message: "Failed to generate JWT: #{inspect(reason)}"
              }
            })
        end
      else
        conn
        |> put_status(:forbidden)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "staging_only",
            message: "This endpoint is only available in staging environment"
          }
        })
      end
    end

    defp staging_environment? do
      System.get_env("STAGING_ENV") == "true" ||
        System.get_env("ENVIRONMENT") == "staging" ||
        System.get_env("FLY_APP_NAME") == "sparkline-staging"
    end
  else
    # Production build - endpoint returns 403
    require Logger

    def mint_token(conn, _params) do
      Logger.warning("[SECURITY] Production access attempt to StagingMintController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "staging_only",
          message: "This endpoint is only available in staging environment"
        }
      })
      |> halt()
    end
  end
end
