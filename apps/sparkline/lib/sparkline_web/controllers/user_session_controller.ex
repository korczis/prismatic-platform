# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.UserSessionController do
  @moduledoc """
  Handles user session lifecycle: registration, login, and logout.
  """
  use SparklineWeb, :controller
  alias Sparkline.Auth

  @doc """
  Registers a new user and logs them in.
  """
  def register(conn, params) do
    case Auth.register_user(params) do
      {:ok, user} ->
        token = Auth.generate_user_session_token(user)

        conn
        |> put_session(:user_token, token)
        |> put_session(:live_socket_id, "users_sessions:#{Base.url_encode64(token)}")
        |> put_flash(:info, "Account created successfully!")
        |> redirect(to: "/app")

      {:error, _changeset} ->
        conn
        |> put_flash(:error, "Failed to create account. Please check your information.")
        |> redirect(to: "/auth/sign-up")
    end
  end

  @doc """
  Creates a new user session.
  Called from the LiveView login form via a regular HTTP POST.
  """
  def create(conn, %{"email" => email, "password" => password}) do
    case Auth.get_user_by_email_and_password(email, password) do
      nil ->
        # Re-render the login page with an error
        conn
        |> put_flash(:error, "Invalid email or password")
        |> redirect(to: "/auth/log-in")

      user ->
        # Check if user is confirmed (if using email confirmation)
        # For now, we'll skip this check and log them in directly
        token = Auth.generate_user_session_token(user)

        conn
        |> put_session(:user_token, token)
        |> put_session(:live_socket_id, "users_sessions:#{Base.url_encode64(token)}")
        |> put_flash(:info, "Welcome back!")
        |> redirect(to: "/app")
    end
  end

  @doc """
  Deletes the user session.
  """
  def delete(conn, _params) do
    if user_token = get_session(conn, :user_token) do
      Auth.delete_user_session_token(user_token)
    end

    conn
    |> clear_session()
    |> put_flash(:info, "Logged out successfully")
    |> redirect(to: "/")
  end
end
