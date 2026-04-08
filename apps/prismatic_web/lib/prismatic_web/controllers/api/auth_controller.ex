defmodule PrismaticWeb.API.AuthController do
  @moduledoc """
  API authentication controller for Cheetah iOS app.
  Provides JWT-based authentication with token refresh.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.Accounts
  alias PrismaticWeb.Auth.Guardian

  require Logger

  tags(["Authentication"])

  operation(:login,
    summary: "Authenticate user with credentials",
    description: "Authenticate user with email and password. Returns JWT token and refresh token.",
    tags: ["Authentication"],
    request_body:
      {"Login credentials", "application/json",
       %Schema{
         type: :object,
         required: [:email, :password],
         properties: %{
           email: %Schema{type: :string, description: "User email address"},
           password: %Schema{type: :string, description: "User password"}
         }
       }},
    responses: [
      ok:
        {"Successful authentication", "application/json",
         %Schema{
           type: :object,
           properties: %{
             token: %Schema{type: :string, description: "JWT access token"},
             refresh_token: %Schema{type: :string, description: "JWT refresh token"},
             user: %Schema{
               type: :object,
               properties: %{
                 id: %Schema{type: :string},
                 email: %Schema{type: :string},
                 name: %Schema{type: :string},
                 role: %Schema{type: :string}
               }
             }
           }
         }},
      unauthorized:
        {"Invalid credentials", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Missing parameters", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Authenticate user with email and password.
  Returns JWT token and refresh token.

  ## Request body
  ```json
  {
    "email": "investigator@prismatic.com",
    "password": "password"
  }
  ```

  ## Response (200 OK)
  ```json
  {
    "token": "eyJ...",
    "refresh_token": "eyJ...",
    "user": {
      "id": "uuid",
      "email": "investigator@prismatic.com",
      "name": "Investigator",
      "role": "admin"
    }
  }
  ```

  ## Response (401 Unauthorized)
  ```json
  {
    "error": "Invalid credentials"
  }
  ```
  """
  @spec login(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def login(conn, %{"email" => email, "password" => password}) do
    Logger.info("API login attempt for email: #{email}")

    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        # Generate JWT token
        {:ok, token, _claims} = Guardian.encode_and_sign(user, %{}, ttl: {1, :hour})

        # Generate refresh token (longer TTL)
        {:ok, refresh_token, _claims} =
          Guardian.encode_and_sign(user, %{"typ" => "refresh"}, ttl: {7, :day})

        Logger.info("API login successful for user: #{user.id}")

        json(conn, %{
          token: token,
          refresh_token: refresh_token,
          user: %{
            id: user.id,
            email: user.email,
            name: user.name || "User",
            role: user.role || "user"
          }
        })

      {:error, :invalid_credentials} ->
        Logger.warning("API login failed - invalid credentials for email: #{email}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid credentials"})

      {:error, reason} ->
        Logger.error("API login error: #{classify_auth_error(reason)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Authentication failed"})
    end
  end

  @spec login(term(), term()) :: term()
  def login(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Email and password required"})
  end

  operation(:refresh,
    summary: "Refresh JWT access token",
    description: "Exchange a valid refresh token for a new access token.",
    tags: ["Authentication"],
    request_body:
      {"Refresh token", "application/json",
       %Schema{
         type: :object,
         required: [:refresh_token],
         properties: %{
           refresh_token: %Schema{type: :string, description: "JWT refresh token"}
         }
       }},
    responses: [
      ok:
        {"New access token", "application/json",
         %Schema{
           type: :object,
           properties: %{
             token: %Schema{type: :string, description: "New JWT access token"}
           }
         }},
      unauthorized:
        {"Invalid refresh token", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Missing refresh token", "application/json",
         %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Refresh JWT token using refresh token.

  ## Request body
  ```json
  {
    "refresh_token": "eyJ..."
  }
  ```

  ## Response (200 OK)
  ```json
  {
    "token": "eyJ..."
  }
  ```

  ## Response (401 Unauthorized)
  ```json
  {
    "error": "Invalid refresh token"
  }
  ```
  """
  @spec refresh(term(), term()) :: term()
  def refresh(conn, %{"refresh_token" => refresh_token}) do
    Logger.info("API token refresh attempt")

    case Guardian.decode_and_verify(refresh_token, %{"typ" => "refresh"}) do
      {:ok, claims} ->
        {:ok, user} = Guardian.resource_from_claims(claims)
        # Generate new access token
        {:ok, new_token, _claims} = Guardian.encode_and_sign(user, %{}, ttl: {1, :hour})

        Logger.info("API token refresh successful for user: #{user.id}")

        json(conn, %{
          token: new_token
        })

      {:error, reason} ->
        Logger.warning("API token refresh failed: #{classify_auth_error(reason)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid refresh token"})
    end
  end

  @spec refresh(term(), term()) :: term()
  def refresh(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Refresh token required"})
  end

  operation(:logout,
    summary: "Logout and revoke token",
    description:
      "Logout user by revoking the JWT token. Extracts token from Authorization header and adds it to blacklist.",
    tags: ["Authentication"],
    parameters: [
      authorization: [
        in: :header,
        type: :string,
        description: "Bearer token (Authorization: Bearer <token>)",
        required: false
      ]
    ],
    responses: [
      ok:
        {"Logout confirmation", "application/json",
         %Schema{
           type: :object,
           properties: %{
             message: %Schema{type: :string},
             token_revoked: %Schema{type: :boolean}
           }
         }}
    ]
  )

  @doc """
  Logout user by invalidating token.

  Extracts token from Authorization header, adds it to blacklist, and confirms logout.
  Client should still discard tokens on logout for defense in depth.

  PLAT-2001: ✅ IMPLEMENTED - Token blacklist integration
  """
  @spec logout(term(), term()) :: term()
  def logout(conn, _params) do
    Logger.info("API logout with token revocation")

    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        # Extract expiration from token claims (if available)
        expires_at = extract_token_expiration(token)

        # Revoke token via blacklist
        PrismaticWeb.Auth.TokenBlacklist.revoke_token(token, expires_at)

        Logger.info("Token successfully revoked and blacklisted")

        json(conn, %{
          message: "Logged out successfully",
          token_revoked: true
        })

      _ ->
        # No token provided, but still return success
        # (client-side token disposal is sufficient)
        json(conn, %{
          message: "Logged out successfully",
          token_revoked: false
        })
    end
  end

  # Extract expiration timestamp from JWT claims
  defp extract_token_expiration(token) do
    case Joken.peek_claims(token) do
      {:ok, %{"exp" => exp}} when is_integer(exp) ->
        DateTime.from_unix!(exp)

      _ ->
        # Default to 1 hour from now if we can't extract expiration
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(3600, :second)
    end
  rescue
    _ ->
      # Fallback expiration
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(3600, :second)
  end

  defp classify_auth_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_auth_error(_reason), do: "unknown_auth_error"
end
