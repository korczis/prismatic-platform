defmodule PrismaticWeb.AuthController do
  @moduledoc """
  OAuth/SSO authentication controller for Google, GitHub, and Microsoft providers.
  Also handles traditional logout functionality.
  """

  use PrismaticWeb, :controller
  plug Ueberauth

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User

  require Logger

  @doc """
  Initiates OAuth flow for the specified provider.
  GET /auth/:provider
  """
  def request(conn, _params) do
    # Ueberauth handles redirecting to OAuth provider
    conn
  end

  @doc """
  Handles OAuth callback from provider.
  GET /auth/:provider/callback
  """
  def callback(%{assigns: %{ueberauth_failure: fails}} = conn, _params) do
    Logger.warning("OAuth authentication failed: #{inspect(fails)}")

    conn
    |> put_flash(:error, "Authentication failed. Please try again.")
    |> redirect(to: ~p"/login")
  end

  def callback(%{assigns: %{ueberauth_auth: auth}} = conn, _params) do
    case find_or_create_user(auth) do
      {:ok, user} ->
        conn
        |> put_flash(:info, "Successfully authenticated!")
        |> put_session(:user_id, user.id)
        |> put_session(:user_email, user.email)
        |> configure_session(renew: true)
        |> redirect(to: ~p"/dashboard")

      {:error, reason} ->
        Logger.error("Failed to create user from OAuth: #{inspect(reason)}")

        conn
        |> put_flash(:error, "Failed to create your account. Please try again.")
        |> redirect(to: ~p"/login")
    end
  end

  @doc """
  Logs out the user by deleting the session token.
  """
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
          confirmed_at: DateTime.utc_now()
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
  defp extract_email(%Ueberauth.Auth{extra: %{raw_info: %{user: %{"email" => email}}}})
       when not is_nil(email),
       do: email

  defp extract_email(_), do: nil

  defp extract_name(%Ueberauth.Auth{info: %{name: name}}) when not is_nil(name), do: name

  defp extract_name(%Ueberauth.Auth{info: %{first_name: first, last_name: last}})
       when not is_nil(first) and not is_nil(last),
       do: "#{first} #{last}"

  defp extract_name(%Ueberauth.Auth{info: %{nickname: nickname}}) when not is_nil(nickname),
    do: nickname

  defp extract_name(_), do: "User"

  defp extract_avatar(%Ueberauth.Auth{info: %{image: image}}) when not is_nil(image), do: image
  defp extract_avatar(_), do: nil
end
