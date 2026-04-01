defmodule SparklineWeb.Api.V1.DevController do
  @moduledoc """
  Development-only API endpoints for testing and debugging.

  ## Security

  These endpoints are ONLY available when dev_routes is enabled at compile time.
  This ensures zero production exposure risk through compile-time elimination.

  ## Purpose

  Provides developer-friendly endpoints for:
  - Retrieving confirmation tokens for testing email confirmation flow
  - Other development testing utilities

  These endpoints allow testing full auth flows through Swagger UI without
  needing email infrastructure.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  # Only compile these functions in development
  if Application.compile_env(:sparkline, :dev_routes) do
    alias Sparkline.Auth
    alias Sparkline.Auth.UserToken
    alias Sparkline.Repo

    operation(:get_test_jwt,
      summary: "Generate test JWT token for staging API testing",
      description: """
      Generates a JWT token for a test user in staging environment.

      **STAGING ONLY** - This endpoint is only available when STAGING_ENV=true.

      Creates a test user and workspace if they don't exist, then returns a valid JWT
      token for testing the analyze_jwt endpoint.
      """,
      responses: %{
        200 =>
          {"JWT token generated successfully", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevJwtTokenResponse"}},
        403 =>
          {"Not available in this environment", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevErrorResponse"}}
      },
      tags: ["Development"]
    )

    @doc """
    Generates a test JWT token for staging API testing.

    STAGING ONLY - Creates/finds a test user and generates a valid JWT token
    for testing the analyze_jwt endpoint.
    """
    def get_test_jwt(conn, _params) do
      # Only available in staging environment
      if staging_environment?() do
        case create_or_find_test_user() do
          {:ok, user} ->
            case Sparkline.Auth.Guardian.encode_and_sign(user) do
              {:ok, token, _claims} ->
                conn
                |> put_status(:ok)
                |> JsonUtils.safe_json(%{
                  jwt_token: token,
                  user: %{
                    id: user.id,
                    email: user.email,
                    workspace_id: user.workspace_id
                  },
                  message: "Test JWT token generated for staging",
                  test_command:
                    "curl -H 'Authorization: Bearer #{token}' https://api.viral.expert/api/v1/analyze_jwt"
                })

              {:error, reason} ->
                conn
                |> put_status(:internal_server_error)
                |> JsonUtils.safe_json(%{
                  error: %{
                    code: "jwt_generation_failed",
                    message: "Failed to generate JWT token: #{inspect(reason)}"
                  }
                })
            end

          {:error, reason} ->
            conn
            |> put_status(:internal_server_error)
            |> JsonUtils.safe_json(%{
              error: %{
                code: "user_creation_failed",
                message: "Failed to create test user: #{inspect(reason)}"
              }
            })
        end
      else
        conn
        |> put_status(:forbidden)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "not_available",
            message: "JWT test endpoint only available in staging environment"
          }
        })
      end
    end

    defp staging_environment? do
      System.get_env("STAGING_ENV") == "true" ||
        System.get_env("ENVIRONMENT") == "staging"
    end

    defp create_or_find_test_user do
      email = "staging-test@futuretics.com"

      case Auth.get_user_by_email(email) do
        nil ->
          # Create new test user
          user_params = %{
            email: email,
            # SEAL:HARDCODED_OK
            password: "staging_test_password_123",
            password_confirmation: "staging_test_password_123",
            confirmed_at: DateTime.utc_now(),
            workspace_id: "staging-test-workspace"
          }

          case Auth.register_user(user_params) do
            {:ok, user} ->
              # Confirm the user immediately
              Auth.confirm_user(user)
              {:ok, user}

            error ->
              error
          end

        user ->
          {:ok, user}
      end
    end

    operation(:get_confirmation_token,
      summary: "Get confirmation token for development testing",
      description: """
      Retrieves the latest email confirmation token for a user.

      **DEV ONLY** - This endpoint is completely removed from production builds.

      Used for testing email confirmation flows in Swagger UI without needing
      actual email delivery.
      """,
      parameters: [
        email: [
          in: :query,
          type: :string,
          description: "Email address of the user",
          required: true,
          example: "test@example.com"
        ]
      ],
      responses: %{
        200 =>
          {"Token retrieved successfully", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevConfirmationTokenResponse"}},
        404 =>
          {"User or token not found", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevErrorResponse"}}
      },
      tags: ["Development"]
    )

    @doc """
    Retrieves the confirmation token for a user's email address.

    DEV ONLY - Returns the actual token that would be sent via email,
    allowing developers to test the confirmation flow through Swagger UI.
    """
    def get_confirmation_token(conn, %{"email" => email}) do
      case Auth.get_user_by_email(email) do
        nil ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "not_found",
              message: "No user found with email: #{email}"
            }
          })

        user ->
          # Always generate a new token for development testing
          # (we can't retrieve the original unhashed token from the DB)
          case generate_new_confirmation_token(user) do
            {:ok, token, expires_at} ->
              conn
              |> put_status(:ok)
              |> JsonUtils.safe_json(%{
                confirmation_token: token,
                expires_at: DateTime.to_iso8601(expires_at),
                message: "New confirmation token generated",
                confirmation_url: url(~p"/api/v1/auth/confirm?token=#{token}")
              })

            {:error, reason} ->
              conn
              |> put_status(:internal_server_error)
              |> JsonUtils.safe_json(%{
                error: %{
                  code: "token_generation_failed",
                  message: "Failed to generate confirmation token: #{inspect(reason)}"
                }
              })
          end
      end
    end

    defp generate_new_confirmation_token(user) do
      if user.confirmed_at do
        {:error, :already_confirmed}
      else
        # Use the Auth module's built-in confirmation instruction delivery
        # but capture the token before it's sent
        {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")

        case Repo.insert(user_token) do
          {:ok, _inserted_token} ->
            expires_at = DateTime.add(DateTime.utc_now(), 7, :day)
            {:ok, encoded_token, expires_at}

          error ->
            error
        end
      end
    end

    operation(:get_reset_token,
      summary: "Get password reset token for development testing",
      description: """
      Retrieves or generates a password reset token for a user.

      **DEV ONLY** - This endpoint is completely removed from production builds.
      """,
      parameters: [
        email: [
          in: :query,
          type: :string,
          description: "Email address of the user",
          required: true,
          example: "test@example.com"
        ]
      ],
      responses: %{
        200 =>
          {"Token retrieved successfully", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevResetTokenResponse"}},
        404 =>
          {"User not found", "application/json",
           %OpenApiSpex.Reference{"$ref": "#/components/schemas/DevErrorResponse"}}
      },
      tags: ["Development"]
    )

    @doc """
    Retrieves or generates a password reset token for testing.

    DEV ONLY - Returns the actual reset token for Swagger UI testing.
    """
    def get_reset_token(conn, %{"email" => email}) do
      case Auth.get_user_by_email(email) do
        nil ->
          conn
          |> put_status(:not_found)
          |> JsonUtils.safe_json(%{
            error: %{
              code: "not_found",
              message: "No user found with email: #{email}"
            }
          })

        user ->
          # Generate a new reset token
          {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")

          case Repo.insert(user_token) do
            {:ok, _} ->
              expires_at = DateTime.add(DateTime.utc_now(), 1, :day)

              conn
              |> put_status(:ok)
              |> JsonUtils.safe_json(%{
                reset_token: encoded_token,
                expires_at: DateTime.to_iso8601(expires_at),
                message: "Password reset token generated",
                reset_url: url(~p"/api/v1/auth/reset_password?token=#{encoded_token}")
              })

            {:error, reason} ->
              conn
              |> put_status(:internal_server_error)
              |> JsonUtils.safe_json(%{
                error: %{
                  code: "token_generation_failed",
                  message: "Failed to generate reset token: #{inspect(reason)}"
                }
              })
          end
      end
    end
  else
    # Production build - endpoints return 404
    def get_test_jwt(conn, _params) do
      conn
      |> put_status(:not_found)
      |> JsonUtils.safe_json(%{error: %{code: "not_found", message: "Endpoint not available"}})
    end

    def get_confirmation_token(conn, _params) do
      conn
      |> put_status(:not_found)
      |> JsonUtils.safe_json(%{error: %{code: "not_found", message: "Endpoint not available"}})
    end

    def get_reset_token(conn, _params) do
      conn
      |> put_status(:not_found)
      |> JsonUtils.safe_json(%{error: %{code: "not_found", message: "Endpoint not available"}})
    end
  end
end
