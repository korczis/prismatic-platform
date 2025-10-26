defmodule PrismaticWeb.API.AuthController do
  @moduledoc """
  API authentication controller for Cheetah iOS app.
  Provides JWT-based authentication with token refresh.
  """

  use PrismaticWeb, :controller

  alias Prismatic.Accounts
  alias PrismaticWeb.Auth.Guardian

  require Logger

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
        Logger.error("API login error: #{inspect(reason)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Authentication failed"})
    end
  end

  def login(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Email and password required"})
  end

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
  def refresh(conn, %{"refresh_token" => refresh_token}) do
    Logger.info("API token refresh attempt")

    case Guardian.decode_and_verify(refresh_token, %{"typ" => "refresh"}) do
      {:ok, claims} ->
        case Guardian.resource_from_claims(claims) do
          {:ok, user} ->
            # Generate new access token
            {:ok, new_token, _claims} = Guardian.encode_and_sign(user, %{}, ttl: {1, :hour})

            Logger.info("API token refresh successful for user: #{user.id}")

            json(conn, %{
              token: new_token
            })

          {:error, reason} ->
            Logger.error("API token refresh error - user not found: #{inspect(reason)}")

            conn
            |> put_status(:unauthorized)
            |> json(%{error: "Invalid refresh token"})
        end

      {:error, reason} ->
        Logger.warning("API token refresh failed: #{inspect(reason)}")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid refresh token"})
    end
  end

  def refresh(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Refresh token required"})
  end

  @doc """
  Logout user by invalidating token (optional endpoint).
  Client should discard tokens on logout.
  """
  def logout(conn, _params) do
    # TODO: Implement token blacklist if needed
    Logger.info("API logout")

    json(conn, %{message: "Logged out successfully"})
  end
end
