defmodule SparklineWeb.Api.V1.AuthController do
  @moduledoc """
  Authentication API endpoints.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils

  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Auth.UserToken
  alias Sparkline.Repo
  alias Sparkline.Workspace

  # These aliases are used in OpenApiSpex operation specs as string references
  # They appear as references like {"$ref": "#/components/schemas/RegisterRequest"}
  # Dialyzer sees them as unused but they're actually referenced via OpenApiSpex macros
  # credo:disable-for-lines:14 Credo.Check.Warning.UnusedAliases
  alias SparklineWeb.Schemas.AuthApi.RegisterRequest
  alias SparklineWeb.Schemas.AuthApi.RegisterResponse
  alias SparklineWeb.Schemas.AuthApi.LoginRequest
  alias SparklineWeb.Schemas.AuthApi.LoginResponse
  alias SparklineWeb.Schemas.AuthApi.RefreshRequest
  alias SparklineWeb.Schemas.AuthApi.RefreshResponse
  alias SparklineWeb.Schemas.AuthApi.ForgotPasswordRequest
  alias SparklineWeb.Schemas.AuthApi.ResetPasswordRequest
  alias SparklineWeb.Schemas.AuthApi.MessageResponse
  alias SparklineWeb.Schemas.AuthApi.LogoutResponse
  alias SparklineWeb.Schemas.AuthApi.ErrorResponse
  alias SparklineWeb.Schemas.AuthApi.AccountLockedResponse

  @compile {:no_warn_unused,
            [
              RegisterRequest,
              RegisterResponse,
              LoginRequest,
              LoginResponse,
              RefreshRequest,
              RefreshResponse,
              ForgotPasswordRequest,
              ResetPasswordRequest,
              MessageResponse,
              LogoutResponse,
              ErrorResponse,
              AccountLockedResponse
            ]}

  action_fallback SparklineWeb.FallbackController

  # This function exists to mark OpenAPI schema aliases as used
  # These are referenced via strings in operation specs
  @compile {:inline, __used_openapi_schemas__: 0}
  @doc false
  def __used_openapi_schemas__ do
    [
      RegisterRequest,
      RegisterResponse,
      LoginRequest,
      LoginResponse,
      RefreshRequest,
      RefreshResponse,
      ForgotPasswordRequest,
      ResetPasswordRequest,
      MessageResponse,
      LogoutResponse,
      ErrorResponse,
      AccountLockedResponse
    ]
  end

  # Operation specs for OpenAPI
  operation(:register,
    summary: "Register a new user",
    description: "Creates a new user account with an initial workspace",
    request_body:
      {"User registration data", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/RegisterRequest"}},
    responses: %{
      201 =>
        {"Registration successful", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/RegisterResponse"}},
      422 =>
        {"Validation failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Register a new user.
  POST /api/v1/auth/register

  Accepts both nested format ({"user": {...}}) and flat format ({email, password})
  for better API compatibility with different frontend frameworks.
  """
  def register(conn, %{"user" => user_params}) do
    with {:ok, user} <- Auth.register_user(user_params),
         {:ok, _workspace} <- create_default_workspace(user),
         # Send confirmation email to new user with graceful error handling
         _ <- send_confirmation_email_safe(user, conn),
         {:ok, access_token, refresh_token} <- Guardian.generate_tokens(user) do
      conn
      |> put_status(:created)
      |> render(:register, %{
        user: user,
        access_token: access_token,
        refresh_token: refresh_token
      })
    end
  end

  # Alternative clause for flat params format (Lovable compatibility)
  def register(conn, params) when is_map(params) do
    # Check if this looks like a flat registration request
    if Map.has_key?(params, "email") or Map.has_key?(params, "password") do
      # Wrap flat params in "user" key and delegate
      register(conn, %{"user" => params})
    else
      # Invalid format - return JSON directly
      conn
      |> put_status(:unprocessable_entity)
      |> SparklineWeb.JsonUtils.safe_json(%{
        error: %{
          code: "invalid_format",
          message: "Invalid request format",
          details: "Registration data must include email and password"
        }
      })
    end
  end

  operation(:login,
    summary: "Login with credentials",
    description: "Authenticate a user with email and password",
    request_body:
      {"Login credentials", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/LoginRequest"}},
    responses: %{
      200 =>
        {"Login successful", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/LoginResponse"}},
      401 =>
        {"Invalid credentials", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}},
      locked:
        {"Account locked", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AccountLockedResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Login with email and password.
  POST /api/v1/auth/login
  """
  def login(conn, %{"email" => email, "password" => password}) do
    ip_address = get_ip_address(conn)

    case Auth.authenticate_user(email, password, ip_address) do
      {:ok, user, access_token, refresh_token} ->
        conn
        |> put_status(:ok)
        |> render(:login, %{
          user: user,
          access_token: access_token,
          refresh_token: refresh_token
        })

      {:error, :invalid_credentials} ->
        {:error, :invalid_credentials}

      {:error, :account_locked} ->
        {:error, :account_locked}

      {:error, :unconfirmed_account} ->
        {:error, :unconfirmed_account}
    end
  end

  operation(:refresh,
    summary: "Refresh access token",
    description: "Exchange a refresh token for a new access token",
    request_body:
      {"Refresh token", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/RefreshRequest"}},
    responses: %{
      200 =>
        {"Token refreshed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/RefreshResponse"}},
      401 =>
        {"Invalid refresh token", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Refresh access token using refresh token.
  POST /api/v1/auth/refresh
  """
  def refresh(conn, %{"refresh_token" => refresh_token}) do
    case Guardian.refresh_access_token(refresh_token) do
      {:ok, access_token, new_refresh_token} ->
        conn
        |> put_status(:ok)
        |> render(:refresh, %{
          access_token: access_token,
          refresh_token: new_refresh_token
        })

      {:error, _reason} ->
        {:error, :invalid_token}
    end
  end

  operation(:logout,
    summary: "Logout user",
    description: "Revoke current access token and logout",
    responses: %{
      200 =>
        {"Logout successful", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/LogoutResponse"}},
      401 =>
        {"Not authenticated", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Authentication"]
  )

  @doc """
  Logout and revoke tokens.
  POST /api/v1/auth/logout
  """
  def logout(conn, _params) do
    token = Guardian.Plug.current_token(conn)

    with {:ok, _} <- Guardian.revoke_token(token) do
      conn
      |> put_status(:ok)
      |> JsonUtils.safe_json(%{message: "Successfully logged out"})
    end
  end

  operation(:forgot_password,
    summary: "Request password reset",
    description: "Send password reset instructions to email",
    request_body:
      {"Email address", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/ForgotPasswordRequest"}},
    responses: %{
      200 =>
        {"Instructions sent", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/MessageResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Request password reset.
  POST /api/v1/auth/forgot_password

  FIX #10: Enhanced with config-gated dev token exposure
  - Always returns 200 for anti-enumeration
  - Sends password reset email via Mailgun if user exists
  - In dev/test environments, includes reset_password_token in response (if dev_routes enabled)
  """
  def forgot_password(conn, %{"email" => email}) do
    # Generate token for valid user, but always return success for anti-enumeration
    reset_token =
      if user = Auth.get_user_by_email(email) do
        # Generate reset token
        {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")

        case Repo.insert(user_token) do
          {:ok, _} ->
            # Send password reset email via Mailgun with graceful error handling
            # Link to Lovable frontend reset password page
            reset_url =
              "https://sparkline-five.lovable.app/auth/reset-password?token=#{encoded_token}"

            # Use safe email delivery with error handling
            try do
              Sparkline.Mailer.deliver_reset_password_instructions(user, reset_url)
            rescue
              error ->
                require Logger
                Logger.error("Failed to send password reset email: #{inspect(error)}")
                # Continue silently - user doesn't need to know email failed
            end

            encoded_token

          {:error, _} ->
            nil
        end
      else
        nil
      end

    # Base response (production-safe)
    base_response = %{
      message:
        "If your email is in our system, you will receive password reset instructions shortly"
    }

    # Add dev token exposure if configured (FIX #10 - config-gated)
    response =
      if Application.get_env(:sparkline, :dev_routes, false) && reset_token do
        Map.merge(base_response, %{
          reset_password_token: reset_token,
          reset_url: url(~p"/api/v1/auth/reset_password?token=#{reset_token}"),
          dev_notice: "Token exposed for development testing only"
        })
      else
        base_response
      end

    # Always return success to prevent email enumeration
    conn
    |> put_status(:ok)
    |> JsonUtils.safe_json(response)
  end

  operation(:reset_password,
    summary: "Reset password",
    description: "Reset password using token from email",
    request_body:
      {"Reset token and new password", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/ResetPasswordRequest"}},
    responses: %{
      200 =>
        {"Password reset successful", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/MessageResponse"}},
      404 =>
        {"Invalid token", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}},
      422 =>
        {"Validation failed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Reset password with token.
  POST /api/v1/auth/reset_password

  FIX #10: Uses existing token validation and password reset logic
  - Validates token via Auth.get_user_by_reset_password_token/1
  - Updates password via Auth.reset_user_password/2 (includes token cleanup)
  - Returns canonical errors via FallbackController
  """
  def reset_password(conn, %{"token" => token, "password" => password}) do
    if user = Auth.get_user_by_reset_password_token(token) do
      case Auth.reset_user_password(user, %{password: password}) do
        {:ok, _} ->
          conn
          |> put_status(:ok)
          |> JsonUtils.safe_json(%{message: "Password reset successfully"})

        {:error, changeset} ->
          {:error, changeset}
      end
    else
      # Canonical error via FallbackController (FIX #7)
      {:error, :not_found}
    end
  end

  operation(:request_confirmation,
    summary: "Request email confirmation",
    description: "Send email confirmation instructions",
    request_body:
      {"Email address", "application/json",
       %OpenApiSpex.Reference{"$ref": "#/components/schemas/ForgotPasswordRequest"}},
    responses: %{
      200 =>
        {"Instructions sent", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/MessageResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Request email confirmation.
  POST /api/v1/auth/confirm_email
  """
  def request_confirmation(conn, %{"email" => email}) do
    if user = Auth.get_user_by_email(email) do
      # Use safe email delivery with error handling
      try do
        Auth.deliver_user_confirmation_instructions(
          user,
          &url(~p"/api/v1/auth/confirm?token=#{&1}")
        )
      rescue
        error ->
          require Logger

          Logger.error("""
          Failed to send confirmation email to #{email}: #{inspect(error)}
          This is likely due to missing email configuration in staging environment.
          User can still be confirmed manually if needed.
          """)

          # Continue silently - don't expose email sending failure to client
      end
    end

    conn
    |> put_status(:ok)
    |> JsonUtils.safe_json(%{
      message: "If your email is in our system, you will receive confirmation instructions"
    })
  end

  operation(:confirm_email,
    summary: "Confirm email address",
    description: "Confirm email address using token from email",
    parameters: [
      token: [
        in: :query,
        type: :string,
        description: "Email confirmation token",
        required: true
      ]
    ],
    responses: %{
      200 =>
        {"Email confirmed", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/MessageResponse"}},
      404 =>
        {"Invalid token", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/AuthErrorResponse"}}
    },
    tags: ["Authentication"]
  )

  @doc """
  Confirm email with token.
  GET /api/v1/auth/confirm
  """
  def confirm_email(conn, %{"token" => token}) do
    case Auth.confirm_user(token) do
      {:ok, _} ->
        conn
        |> put_status(:ok)
        |> JsonUtils.safe_json(%{message: "Email confirmed successfully"})

      :error ->
        {:error, :not_found}
    end
  end

  # Private functions

  defp create_default_workspace(user) do
    # Create a default workspace for the new user
    Workspace.create_workspace(user, %{
      name: "#{user.email}'s Workspace",
      subscription_plan: "free",
      trial_ends_at: DateTime.add(DateTime.utc_now(), 14, :day)
    })
  end

  defp send_confirmation_email_safe(user, _conn) do
    # Send confirmation email with graceful error handling
    # Using hardcoded URL for production environment
    base_url =
      Application.get_env(:sparkline, SparklineWeb.Endpoint)[:url][:host] || "sparkline.fly.dev"

    try do
      Auth.deliver_user_confirmation_instructions(
        user,
        fn token -> "https://#{base_url}/api/v1/auth/confirm?token=#{token}" end
      )
    rescue
      error ->
        require Logger

        Logger.error("""
        Failed to send confirmation email during registration for #{user.email}: #{inspect(error)}
        This is likely due to missing email configuration in staging environment.
        User has been created successfully but will need manual confirmation if email sending is required.
        """)

        # Return :ok to allow registration to continue
        # In staging/development, users can still use the API without email confirmation
        :ok
    end
  end

  defp get_ip_address(conn) do
    SparklineWeb.RemoteIP.client_ip(conn)
  end
end