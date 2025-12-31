defmodule SparklineWeb.Api.V1.AuthController do
  @moduledoc """
  Authentication API endpoints.
  """
  use SparklineWeb, :controller

  alias Sparkline.Auth
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  action_fallback SparklineWeb.FallbackController

  @doc """
  Register a new user.
  POST /api/v1/auth/register
  """
  def register(conn, %{"user" => user_params}) do
    with {:ok, user} <- Auth.register_user(user_params),
         {:ok, workspace} <- create_default_workspace(user),
         {:ok, access_token, refresh_token} <- Guardian.generate_tokens(user) do
      conn
      |> put_status(:created)
      |> render(:register, %{
        user: user,
        workspace: workspace,
        access_token: access_token,
        refresh_token: refresh_token
      })
    end
  end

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
        {:error, :unauthorized}

      {:error, :account_locked} ->
        conn
        |> put_status(:locked)
        |> put_view(json: SparklineWeb.ErrorJSON)
        |> render(:"423", message: "Account is locked due to too many failed attempts")
    end
  end

  @doc """
  Refresh access token using refresh token.
  POST /api/v1/auth/refresh
  """
  def refresh(conn, %{"refresh_token" => refresh_token}) do
    case Guardian.refresh_access_token(refresh_token) do
      {:ok, access_token} ->
        conn
        |> put_status(:ok)
        |> render(:refresh, %{access_token: access_token})

      {:error, _reason} ->
        {:error, :unauthorized}
    end
  end

  @doc """
  Logout and revoke tokens.
  POST /api/v1/auth/logout
  """
  def logout(conn, _params) do
    token = Guardian.Plug.current_token(conn)

    with {:ok, _} <- Guardian.revoke_token(token) do
      conn
      |> put_status(:ok)
      |> json(%{message: "Successfully logged out"})
    end
  end

  @doc """
  Request password reset.
  POST /api/v1/auth/forgot_password
  """
  def forgot_password(conn, %{"email" => email}) do
    if user = Auth.get_user_by_email(email) do
      Auth.deliver_user_reset_password_instructions(
        user,
        &url(~p"/api/v1/auth/reset_password?token=#{&1}")
      )
    end

    # Always return success to prevent email enumeration
    conn
    |> put_status(:ok)
    |> json(%{
      message:
        "If your email is in our system, you will receive password reset instructions shortly"
    })
  end

  @doc """
  Reset password with token.
  POST /api/v1/auth/reset_password
  """
  def reset_password(conn, %{"token" => token, "password" => password}) do
    if user = Auth.get_user_by_reset_password_token(token) do
      case Auth.reset_user_password(user, %{password: password}) do
        {:ok, _} ->
          conn
          |> put_status(:ok)
          |> json(%{message: "Password reset successfully"})

        {:error, changeset} ->
          {:error, changeset}
      end
    else
      {:error, :not_found}
    end
  end

  @doc """
  Request email confirmation.
  POST /api/v1/auth/confirm_email
  """
  def request_confirmation(conn, %{"email" => email}) do
    if user = Auth.get_user_by_email(email) do
      Auth.deliver_user_confirmation_instructions(
        user,
        &url(~p"/api/v1/auth/confirm?token=#{&1}")
      )
    end

    conn
    |> put_status(:ok)
    |> json(%{
      message: "If your email is in our system, you will receive confirmation instructions"
    })
  end

  @doc """
  Confirm email with token.
  GET /api/v1/auth/confirm
  """
  def confirm_email(conn, %{"token" => token}) do
    case Auth.confirm_user(token) do
      {:ok, _} ->
        conn
        |> put_status(:ok)
        |> json(%{message: "Email confirmed successfully"})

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

  defp get_ip_address(conn) do
    forwarded_for = get_req_header(conn, "x-forwarded-for")

    case forwarded_for do
      [h | _] -> h |> String.split(",") |> List.first() |> String.trim()
      [] -> to_string(:inet.ntoa(conn.remote_ip))
    end
  end
end
