defmodule PrismaticWeb.AuthController do
  @moduledoc """
  OAuth/SSO authentication controller for Google, GitHub, and Microsoft providers.
  Also handles traditional logout functionality and MFA verification.
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Plugs.RequireMfa

  require Logger

  @doc """
  Renders the user registration page.
  """
  @spec register(term(), term()) :: term()
  def register(conn, _params) do
    render(conn, "register.html")
  end

  @doc """
  Renders the login page.
  Controller-based authentication for HAWKEYE.
  """
  @spec new_session(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def new_session(conn, _params) do
    render(conn, "login.html")
  end

  @doc """
  Renders the registration page.
  Controller-based registration for HAWKEYE.
  """
  @spec new_register(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def new_register(conn, _params) do
    render(conn, "register.html")
  end

  @doc """
  Handles user registration form submission.
  Creates a new user account and sends confirmation email.
  """
  @spec register_user(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def register_user(conn, %{"user" => user_params}) do
    # NOTE: Accounts.register_user is a stub that returns {:error, :not_implemented}
    case Accounts.register_user(user_params) do
      {:error, :not_implemented} ->
        conn
        |> put_flash(:error, "User registration is not yet implemented.")
        |> redirect(to: ~p"/")

      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_flash(:error, "Please fix the errors below.")
        |> render("register.html", changeset: changeset)

      {:error, _reason} ->
        conn
        |> put_flash(:error, "Registration failed.")
        |> redirect(to: ~p"/")

      {:ok, user} ->
        {:ok, _} =
          Accounts.deliver_user_confirmation_instructions(
            user,
            &url(~p"/users/confirm/#{&1}")
          )

        conn
        |> put_flash(
          :info,
          "User created successfully. Please check your email to confirm your account."
        )
        |> redirect(to: ~p"/users/log_in")
    end
  end

  @doc """
  Confirms a user's email address.
  Marks the user as confirmed and allows login.
  """
  @spec confirm_user(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def confirm_user(conn, %{"token" => token}) do
    # NOTE: Accounts.confirm_user is a stub that always returns :error
    case Accounts.confirm_user(token) do
      :error ->
        conn
        |> put_flash(:error, "User confirmation is not yet implemented.")
        |> redirect(to: ~p"/")

      {:ok, _user} ->
        conn
        |> put_flash(:success, "User confirmed successfully. You can now log in.")
        |> redirect(to: ~p"/users/log_in")

      {:error, :invalid_token} ->
        conn
        |> put_flash(:error, "User confirmation link is invalid or it has expired.")
        |> redirect(to: ~p"/")

      {:error, :already_confirmed} ->
        conn
        |> put_flash(:info, "User was already confirmed. Please log in.")
        |> redirect(to: ~p"/users/log_in")
    end
  end

  plug Ueberauth

  @doc """
  Initiates OAuth flow for the specified provider.
  GET /auth/:provider
  """
  @spec request(term(), term()) :: term()
  def request(conn, _params) do
    # Ueberauth handles redirecting to OAuth provider
    conn
  end

  @doc """
  Handles OAuth callback from provider.
  GET /auth/:provider/callback
  """
  @spec callback(term(), term()) :: term()
  def callback(%{assigns: %{ueberauth_failure: fails}} = conn, _params) do
    Logger.warning("OAuth authentication failed: #{inspect(fails)}")

    conn
    |> put_flash(:error, "Authentication failed. Please try again.")
    |> redirect(to: ~p"/login")
  end

  @spec callback(term(), term()) :: term()
  def callback(%{assigns: %{ueberauth_auth: auth}} = conn, _params) do
    case find_or_create_user(auth) do
      {:ok, user} ->
        # Check if MFA is required and enabled for this user
        if user.mfa_enabled do
          # Redirect to MFA verification
          conn
          |> put_session(:mfa_pending_user_id, user.id)
          |> put_session(:mfa_login_time, System.system_time(:second))
          |> configure_session(renew: true)
          |> put_flash(:info, "Please complete two-factor authentication.")
          |> redirect(to: ~p"/auth/mfa/verify")
        else
          # Complete login without MFA
          complete_login(conn, user)
        end

      {:error, reason} ->
        Logger.error("Failed to create user from OAuth: #{inspect(reason)}")

        conn
        |> put_flash(:error, "Failed to create your account. Please try again.")
        |> redirect(to: ~p"/login")
    end
  end

  @doc """
  Completes MFA verification by marking session as verified and redirecting to dashboard.
  This is called after successful MFA code verification in the LiveView.
  """
  @spec mfa_complete(term(), term()) :: term()
  def mfa_complete(conn, _params) do
    pending_user_id = get_session(conn, :mfa_pending_user_id)
    login_time = get_session(conn, :mfa_login_time)

    cond do
      is_nil(pending_user_id) ->
        conn
        |> put_flash(:error, "Invalid MFA session. Please log in again.")
        |> redirect(to: ~p"/login")

      is_nil(login_time) or mfa_session_expired?(login_time) ->
        conn
        |> put_flash(:error, "MFA verification session expired. Please log in again.")
        |> clear_session()
        |> redirect(to: ~p"/login")

      true ->
        user = Accounts.get_user!(pending_user_id)

        conn
        |> RequireMfa.mark_mfa_verified()
        |> complete_login(user)
    end
  end

  @doc """
  Handles traditional email/password login.
  Called from the login form submission.
  Supports both nested user params and flat params for flexibility.
  """
  @spec login(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def login(conn, %{"user" => %{"email" => email, "password" => password}}) do
    # Delegate to the actual login logic
    do_login(conn, email, password)
  end

  def login(conn, %{"email" => email, "password" => password}) do
    # Support flat params as fallback
    do_login(conn, email, password)
  end

  def login(conn, _params) do
    # Invalid params structure
    conn
    |> put_flash(:error, "Invalid login parameters")
    |> redirect(to: ~p"/users/log_in")
  end

  # Private helper for actual login logic
  # NOTE: Accounts.authenticate_user is a stub that returns {:error, :not_implemented}
  defp do_login(conn, email, password) do
    case Accounts.authenticate_user(email, password) do
      {:error, :not_implemented} ->
        conn
        |> put_flash(:error, "Login is not yet implemented.")
        |> redirect(to: ~p"/")

      {:error, :invalid_credentials} ->
        conn
        |> put_flash(:error, "Invalid email or password")
        |> redirect(to: ~p"/users/log_in")

      {:error, :account_locked} ->
        conn
        |> put_flash(
          :error,
          "Your account has been locked due to too many failed login attempts. Please try again later."
        )
        |> redirect(to: ~p"/users/log_in")

      {:error, _reason} ->
        conn
        |> put_flash(:error, "Login failed.")
        |> redirect(to: ~p"/users/log_in")

      {:ok, user} ->
        # Generate session token and complete login
        token = Accounts.generate_user_session_token(user)

        conn
        |> put_session(:user_token, token)
        |> put_session(:user_id, user.id)
        |> put_session(:user_email, user.email)
        |> configure_session(renew: true)
        |> put_flash(:info, "Successfully logged in!")
        |> redirect(to: ~p"/dashboard")
    end
  end

  @doc """
  Logs out the user by deleting the session token.
  """
  @spec logout(term(), term()) :: term()
  def logout(conn, _params) do
    token = get_session(conn, :user_token)

    if token do
      Accounts.delete_user_session_token(token)
    end

    conn
    |> put_flash(:info, "Logged out successfully.")
    |> clear_session()
    |> redirect(to: "/login")
  end

  # Private functions

  @spec complete_login(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp complete_login(conn, user) do
    conn
    |> put_flash(:success, "Successfully authenticated!")
    |> put_session(:user_id, user.id)
    |> put_session(:user_email, user.email)
    |> configure_session(renew: true)
    |> redirect(to: ~p"/dashboard")
  end

  defp mfa_session_expired?(login_time) when is_integer(login_time) do
    current_time = System.system_time(:second)
    # 5 minute timeout
    current_time - login_time > 300
  end

  defp mfa_session_expired?(_), do: true

  defp find_or_create_user(%Ueberauth.Auth{} = auth) do
    email = extract_email(auth)
    name = extract_name(auth)
    avatar_url = extract_avatar(auth)
    provider = Atom.to_string(auth.provider)

    case Accounts.get_user_by_email(email) do
      nil ->
        # Create new user
        Accounts.create_user(%{
          email: email,
          name: name,
          avatar_url: avatar_url,
          oauth_provider: provider,
          oauth_uid: auth.uid,
          confirmed_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

      user ->
        # Update existing user with OAuth info if needed
        Accounts.update_user(user, %{
          oauth_provider: provider,
          oauth_uid: auth.uid,
          avatar_url: avatar_url || user.avatar_url
        })

        {:ok, user}
    end
  end

  defp extract_email(%Ueberauth.Auth{info: %{email: email}}) when not is_nil(email), do: email

  defp extract_email(%Ueberauth.Auth{extra: %{raw_info: %{user: %{"email" => email}}}}) when not is_nil(email),
    do: email

  defp extract_email(_), do: nil

  defp extract_name(%Ueberauth.Auth{info: %{name: name}}) when not is_nil(name), do: name

  defp extract_name(%Ueberauth.Auth{info: %{first_name: first, last_name: last}})
       when not is_nil(first) and not is_nil(last), do: "#{first} #{last}"

  defp extract_name(%Ueberauth.Auth{info: %{nickname: nickname}}) when not is_nil(nickname), do: nickname

  defp extract_name(_), do: "User"

  defp extract_avatar(%Ueberauth.Auth{info: %{image: image}}) when not is_nil(image), do: image
  defp extract_avatar(_), do: nil
end
