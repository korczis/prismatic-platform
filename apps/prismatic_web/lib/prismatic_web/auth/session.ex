defmodule PrismaticWeb.Auth.Session do
  @moduledoc """
  Session management for authenticated users in Prismatic Platform.

  Provides session creation, validation, and invalidation for the authentication
  system. Sessions are used to maintain user authentication state across requests.
  Delegates to PrismaticWeb.Accounts.Sessions for database operations.

  ## Usage

      # Create session
      {:ok, session} = Auth.Session.create(user, %{ip: "127.0.0.1"})

      # Get session by token
      {:ok, user} = Auth.Session.get_by_token("session_token_123")

      # Validate session
      if Auth.Session.valid?(token) do
        # Session is valid
      end

      # Invalidate session
      :ok = Auth.Session.invalidate("session_token_123")
  """

  alias PrismaticWeb.Accounts.Sessions
  alias PrismaticWeb.Accounts.User, as: AccountsUser

  require Logger

  @type t :: AccountsUser.t()

  @doc """
  Creates a new session for an authenticated user.

  ## Parameters

  - `user` - The authenticated user struct
  - `request_info` - Map containing request metadata (ip, user_agent, etc.)

  ## Examples

      iex> user = %User{id: "550e8400-e29b-41d4-a716-446655440000"}
      iex> request_info = %{ip: "127.0.0.1", user_agent: "Mozilla/5.0"}
      iex> Auth.Session.create(user, request_info)
      {:ok, %Session{user_id: "550e8400-e29b-41d4-a716-446655440000", token: "..."}}
  """
  @spec create(AccountsUser.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def create(user, request_info \\ %{})

  @spec create(term(), term()) :: term()
  def create(%AccountsUser{} = user, request_info) when is_map(request_info) do
    Logger.debug("Auth.Session.create/2 called",
      user_id: user.id,
      ip: Map.get(request_info, :ip)
    )

    case Sessions.create_session(user) do
      {:ok, session} -> {:ok, session.token}
      {:error, _changeset} = error -> error
    end
  end

  @doc """
  Retrieves a user by session token.

  ## Examples

      iex> Auth.Session.get_by_token("valid_token_123")
      {:ok, %User{}}

      iex> Auth.Session.get_by_token("invalid_token")
      {:error, :not_found}
  """
  @spec get_by_token(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_by_token(token) when is_binary(token) do
    Logger.debug("Auth.Session.get_by_token/1 called", token: String.slice(token, 0, 8) <> "...")

    case Sessions.get_user_by_session(token) do
      nil -> {:error, :not_found}
      %AccountsUser{} = user -> {:ok, user}
    end
  end

  @doc """
  Validates whether a session token is still valid.

  Checks if the session exists and has not expired.

  ## Examples

      iex> Auth.Session.valid?("valid_token_123")
      true

      iex> Auth.Session.valid?("expired_token")
      false
  """
  @spec valid?(String.t()) :: boolean()
  def valid?(token) when is_binary(token) do
    Logger.debug("Auth.Session.valid?/1 called")

    case Sessions.get_user_by_session(token) do
      nil -> false
      %AccountsUser{} -> true
    end
  end

  @doc """
  Invalidates a session, preventing further use.

  This is typically called during logout or when a session needs to be
  forcefully terminated.

  ## Examples

      iex> Auth.Session.invalidate("session_token_123")
      :ok

      iex> Auth.Session.invalidate("nonexistent_token")
      :ok
  """
  @spec invalidate(String.t()) :: :ok
  def invalidate(token) when is_binary(token) do
    Logger.debug("Auth.Session.invalidate/1 called", token: String.slice(token, 0, 8) <> "...")

    {_count, _} = Sessions.expire_session(token)
    :ok
  end
end
