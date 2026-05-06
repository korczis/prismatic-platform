defmodule PrismaticHawkeyeWeb.HawkeyeAuthController do
  @moduledoc """
  Authentication controller for Hawkeye isolated authentication system.

  Handles user registration, login, and session management using
  PrismaticHawkeye.Accounts context functions exclusively.

  Session key: :hawkeye_user_id
  """

  use PrismaticHawkeyeWeb, :controller

  alias PrismaticHawkeye.Accounts
  alias PrismaticHawkeye.Accounts.User

  @doc """
  GET /login — renders the Hawkeye login form.
  """
  @spec login(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def login(conn, _params) do
    render(conn, :login, error_message: nil)
  end

  @doc """
  POST /login — authenticates the supplied credentials and starts a
  Hawkeye session, or re-renders the login form with an error message
  when the credentials are missing or invalid.
  """
  @spec create_session(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_session(conn, %{"user" => %{"email" => email, "password" => password}}) do
    case Accounts.get_user_by_email_and_password(email, password) do
      {:ok, user} ->
        conn
        # Regenerate session ID to prevent fixation attacks
        |> configure_session(renew: true)
        |> put_session(:hawkeye_user_id, user.id)
        |> put_flash(:info, "Welcome back!")
        |> redirect(to: ~p"/dashboard")

      {:error, :invalid_credentials} ->
        conn
        |> put_flash(:error, "Invalid email or password")
        |> render(:login, error_message: "Invalid email or password")
    end
  end

  def create_session(conn, _params) do
    conn
    |> put_flash(:error, "Email and password are required")
    |> render(:login, error_message: "Email and password are required")
  end

  @doc """
  GET /register — renders the Hawkeye user registration form.
  """
  @spec register(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def register(conn, _params) do
    changeset = Accounts.change_user_registration(%User{})
    render(conn, :register, changeset: changeset, error_message: nil)
  end

  @doc """
  POST /register — registers a new Hawkeye user, or re-renders the
  registration form with validation errors.
  """
  @spec create_register(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create_register(conn, %{"user" => user_params}) do
    case Accounts.register_user(user_params) do
      {:ok, _user} ->
        conn
        |> put_flash(:info, "Registration successful! Please log in.")
        |> redirect(to: ~p"/login")

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, :register, changeset: changeset, error_message: "Please fix the errors below")
    end
  end

  def create_register(conn, _params) do
    changeset = Accounts.change_user_registration(%User{})

    conn
    |> put_flash(:error, "Registration data is required")
    |> render(:register, changeset: changeset, error_message: "Registration data is required")
  end

  @doc """
  GET/POST /logout — destroys the Hawkeye session and redirects to /login.
  """
  @spec logout(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def logout(conn, _params) do
    conn
    # Completely destroy session for clean logout
    |> configure_session(drop: true)
    |> put_flash(:info, "Logged out successfully")
    |> redirect(to: ~p"/login")
  end

  ## Plug functions for pipeline use

  @doc """
  Fetches the current Hawkeye user from session.

  Adds current_hawkeye_user to assigns if user_id exists in session.
  """
  @spec fetch_current_hawkeye_user(Plug.Conn.t(), term()) :: Plug.Conn.t()
  def fetch_current_hawkeye_user(conn, _opts) do
    user_id = get_session(conn, :hawkeye_user_id)

    if user_id do
      try do
        user = Accounts.get_user!(user_id)
        assign(conn, :current_hawkeye_user, user)
      rescue
        Ecto.NoResultsError ->
          # User doesn't exist anymore, destroy session completely
          conn
          |> configure_session(drop: true)
          |> assign(:current_hawkeye_user, nil)
      end
    else
      assign(conn, :current_hawkeye_user, nil)
    end
  end

  @doc """
  Requires authenticated Hawkeye user.

  Redirects to login page if no current_hawkeye_user in assigns.
  """
  @spec require_hawkeye_user_auth(Plug.Conn.t(), term()) :: Plug.Conn.t()
  def require_hawkeye_user_auth(conn, _opts) do
    if conn.assigns[:current_hawkeye_user] do
      conn
    else
      conn
      |> put_flash(:error, "You must be logged in to access this page")
      |> redirect(to: ~p"/login")
      |> halt()
    end
  end

  @doc """
  Redirects if Hawkeye user is already authenticated.

  Used for login/register pages to redirect authenticated users to dashboard.
  """
  @spec redirect_if_hawkeye_user_is_authenticated(Plug.Conn.t(), term()) :: Plug.Conn.t()
  def redirect_if_hawkeye_user_is_authenticated(conn, _opts) do
    if conn.assigns[:current_hawkeye_user] do
      conn
      |> redirect(to: ~p"/dashboard")
      |> halt()
    else
      conn
    end
  end
end
