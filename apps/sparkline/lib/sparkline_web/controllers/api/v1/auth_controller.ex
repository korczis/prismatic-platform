defmodule SparklineWeb.Api.V1.AuthController do
  @moduledoc """
  Authentication API endpoints.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs
  alias SparklineWeb.JsonUtils
  require Logger

  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Auth.UserToken
  alias Sparkline.Billing.WelcomeCredits
  alias Sparkline.Repo
  alias Sparkline.Workspace

  # These aliases are used in OpenApiSpex operation specs as string references
  # They appear as references like {"$ref": "#/components/schemas/RegisterRequest"}
  # Dialyzer sees them as unused but they're actually referenced via OpenApiSpex macros
  # credo:disable-for-lines:14 Credo.Check.Warning.UnusedAliases
  alias SparklineWeb.Schemas.AuthApi.AccountLockedResponse
  alias SparklineWeb.Schemas.AuthApi.ErrorResponse
  alias SparklineWeb.Schemas.AuthApi.ForgotPasswordRequest
  alias SparklineWeb.Schemas.AuthApi.LoginRequest
  alias SparklineWeb.Schemas.AuthApi.LoginResponse
  alias SparklineWeb.Schemas.AuthApi.LogoutResponse
  alias SparklineWeb.Schemas.AuthApi.MessageResponse
  alias SparklineWeb.Schemas.AuthApi.RefreshRequest
  alias SparklineWeb.Schemas.AuthApi.RefreshResponse
  alias SparklineWeb.Schemas.AuthApi.RegisterRequest
  alias SparklineWeb.Schemas.AuthApi.RegisterResponse
  alias SparklineWeb.Schemas.AuthApi.ResetPasswordRequest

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

  STAGING ENVIRONMENT HARD GATE:
  - Only emails with @futuretics.com domain can register on staging
  - Returns 403 Forbidden for non-futuretics emails on staging
  - Production remains unrestricted
  """
  def register(conn, %{"user" => user_params}) do
    # STAGING HARD GATE: Validate email domain before proceeding
    with :ok <-
           validate_registration_allowed(user_params["email"] || Map.get(user_params, :email)),
         {:ok, user} <- Auth.register_user(user_params),
         {:ok, workspace} <- create_default_workspace(user),
         # Send confirmation email to new user with graceful error handling
         _ <- send_confirmation_email_safe(user, conn),
         # Allocate welcome credits with graceful error handling
         _ <- allocate_welcome_credits_safe(workspace, user, conn),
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
      # STAGING HARD GATE: Validate email domain before proceeding
      email = params["email"] || Map.get(params, :email)

      case validate_registration_allowed(email) do
        :ok ->
          # Wrap flat params in "user" key and delegate
          register(conn, %{"user" => params})

        error ->
          # Return the error from validation
          error
      end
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
            # Use configurable frontend URL with fallback
            frontend_url = get_frontend_url()
            reset_url = "#{frontend_url}/auth/reset-password?token=#{encoded_token}"

            # Use staging wrapper for safe email delivery
            email_module = email_delivery_module()

            try do
              email_module.deliver_reset_password_instructions(user, reset_url)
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
      # Use staging wrapper for safe email delivery
      email_module = email_delivery_module()

      try do
        # Generate confirmation token
        {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")

        case Repo.insert(user_token) do
          {:ok, _} ->
            # Build confirmation URL with proper branding
            base_url = get_public_api_url()
            confirmation_url = "#{base_url}/api/v1/auth/confirm?token=#{encoded_token}"

            # Send via staging wrapper
            email_module.deliver_confirmation_instructions(user, confirmation_url)

          {:error, error} ->
            require Logger
            Logger.error("Failed to generate confirmation token: #{inspect(error)}")
        end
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

  Returns HTML for browser requests and JSON for API requests.
  """
  def confirm_email(conn, %{"token" => token}) do
    case Auth.confirm_user(token) do
      {:ok, _} ->
        # Check if this is a browser request (HTML) or API request (JSON)
        if accepts_html?(conn) do
          # Render HTML for browser users
          frontend_url = get_frontend_url()

          conn
          |> put_status(:ok)
          |> put_resp_content_type("text/html")
          |> put_root_layout(html: {SparklineWeb.Layouts, :root})
          |> put_view(SparklineWeb.Api.V1.AuthHTML)
          |> render(:email_confirmed, %{
            frontend_url: frontend_url
          })
        else
          # Return JSON for API clients
          conn
          |> put_status(:ok)
          |> JsonUtils.safe_json(%{message: "Email confirmed successfully"})
        end

      :error ->
        # Check if this is a browser request (HTML) or API request (JSON)
        if accepts_html?(conn) do
          # Render HTML error page for browser users
          frontend_url = get_frontend_url()

          conn
          |> put_status(:not_found)
          |> put_resp_content_type("text/html")
          |> put_root_layout(html: {SparklineWeb.Layouts, :root})
          |> put_view(SparklineWeb.Api.V1.AuthHTML)
          |> render(:invalid_token, %{
            error_message: "This confirmation link is invalid or has expired.",
            frontend_url: frontend_url
          })
        else
          # Return JSON error for API clients
          {:error, :not_found}
        end
    end
  end

  # Helper function to check if client accepts HTML
  defp accepts_html?(conn) do
    # Check Accept header for HTML content type
    accept_header = get_req_header(conn, "accept") |> List.first() || ""

    # Browser requests typically have text/html in their Accept header
    # API clients typically only have application/json
    String.contains?(accept_header, "text/html") ||
      String.contains?(accept_header, "*/*")
  end

  # Private functions

  defp allocate_welcome_credits_safe(workspace, user, conn) do
    # Safely allocate welcome credits without failing registration
    # Extract request_id from conn for logging correlation
    request_id = get_req_header(conn, "x-request-id") |> List.first()

    case WelcomeCredits.allocate_welcome_credits(workspace.id, user.id) do
      {:ok, :disabled} ->
        Logger.info("Welcome credits allocation skipped - feature disabled",
          request_id: request_id,
          user_id: user.id,
          workspace_id: workspace.id,
          email: user.email
        )

        :ok

      {:ok, balance} ->
        Logger.info("Welcome credits allocated successfully during registration",
          request_id: request_id,
          user_id: user.id,
          workspace_id: workspace.id,
          email: user.email,
          new_balance: balance
        )

        :ok

      {:error, :already_allocated} ->
        Logger.info("Welcome credits already allocated - this is expected for existing users",
          request_id: request_id,
          user_id: user.id,
          workspace_id: workspace.id,
          email: user.email
        )

        :ok

      {:error, reason} ->
        # Log the error but don't fail registration
        Logger.error(
          "Failed to allocate welcome credits during registration - registration will proceed",
          request_id: request_id,
          user_id: user.id,
          workspace_id: workspace.id,
          email: user.email,
          error: inspect(reason)
        )

        # Return :ok to allow registration to continue
        # Users can be manually credited or retry logic can be implemented later
        :ok
    end
  end

  defp email_delivery_module do
    # Use staging wrapper if configured (check both MIX_ENV and ENVIRONMENT)
    if System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" do
      Sparkline.Email.StagingWrapper
    else
      Sparkline.Mailer
    end
  end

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
    # Using proper branded URL for all emails
    base_url = get_public_api_url()
    confirmation_url = fn token -> "#{base_url}/api/v1/auth/confirm?token=#{token}" end
    email_module = email_delivery_module()

    try do
      # Generate token and URL
      {encoded_token, user_token} = Sparkline.Auth.UserToken.build_email_token(user, "confirm")

      case Sparkline.Repo.insert(user_token) do
        {:ok, _} ->
          url = confirmation_url.(encoded_token)
          email_module.deliver_confirmation_instructions(user, url)
          :ok

        {:error, error} ->
          require Logger
          Logger.error("Failed to generate confirmation token: #{inspect(error)}")
          # Still return :ok to allow registration
          :ok
      end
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

  defp get_frontend_url do
    # First check the Application config
    configured_url = Application.get_env(:sparkline, :frontend_url)

    # If config is nil or empty, check environment variable directly
    url =
      if configured_url && configured_url != "" do
        configured_url
      else
        System.get_env("FRONTEND_URL")
      end

    # Final fallback if neither config nor env var is set
    if url && url != "" do
      url
    else
      # Fallback to default Lovable URL
      # This ensures backward compatibility if FRONTEND_URL is not set
      "https://sparkline-five.lovable.app"
    end
  end

  @doc false
  @spec get_public_api_url() :: String.t()
  defp get_public_api_url do
    # Use proper branded domain for all user-facing URLs
    # This ensures emails show api.viral.expert instead of internal infrastructure domains
    cond do
      # First check for explicit PUBLIC_API_URL environment variable
      public_url = System.get_env("PUBLIC_API_URL") ->
        public_url

      # Staging environment uses api.viral.expert
      System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" ->
        "https://api.viral.expert"

      # Production environment also uses api.viral.expert for consistent branding
      System.get_env("MIX_ENV") in ["prod", "production"] ||
          System.get_env("ENVIRONMENT") == "production" ->
        "https://api.viral.expert"

      # Local development
      true ->
        "http://localhost:4002"
    end
  end

  # STAGING REGISTRATION HARD GATE IMPLEMENTATION
  @doc false
  @spec staging_environment?() :: boolean()
  defp staging_environment? do
    # Check both MIX_ENV and ENVIRONMENT variables for staging detection
    System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging"
  end

  @doc false
  @spec validate_registration_allowed(String.t() | nil) ::
          :ok | {:error, :registration_not_allowed}
  defp validate_registration_allowed(nil), do: :ok

  defp validate_registration_allowed(email) when is_binary(email) do
    if staging_environment?() do
      # Extract domain from email (case-insensitive)
      domain =
        email
        |> String.downcase()
        |> String.split("@")
        |> List.last()

      if domain == "futuretics.com" do
        :ok
      else
        {:error, :registration_not_allowed}
      end
    else
      # Production and other environments - no restrictions
      :ok
    end
  end

  defp validate_registration_allowed(_), do: :ok
end
