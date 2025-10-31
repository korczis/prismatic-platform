defmodule PrismaticWeb.Auth do
  @moduledoc """
  Authentication and authorization module for Prismatic Platform.

  Provides JWT-based authentication, role-based access control (RBAC),
  and session management for both web and API access.

  ## Roles

  - `:admin` - Full system access, user management, configuration
  - `:agent` - Agent operations, monitoring access
  - `:viewer` - Read-only access to dashboards and reports

  ## Usage

  ### JWT Authentication

      # Generate JWT token
      {:ok, token} = Auth.generate_jwt(%{user_id: 1, role: :admin})

      # Verify JWT token
      {:ok, claims} = Auth.verify_jwt(token)

  ### Role Checking

      # Check if user has required role
      Auth.has_role?(user, :admin)
      Auth.can_access?(user, :dashboard, :read)

  ### Session Management

      # Create session
      {:ok, session} = Auth.create_session(user, request_info)

      # Validate session
      {:ok, user} = Auth.get_current_user(session_token)

  ## Configuration

      config :prismatic_web, PrismaticWeb.Auth,
        jwt_secret: "***REMOVED***",
        jwt_ttl: 3600,  # 1 hour
        session_ttl: 86400  # 24 hours
  """

  alias PrismaticWeb.Auth.JWT
  alias PrismaticWeb.Auth.Session
  alias PrismaticWeb.Auth.User

  require Logger

  @type role :: :admin | :agent | :viewer
  @type permission :: :read | :write | :delete | :admin
  @type resource :: :dashboard | :agents | :storage | :users | :config

  @doc """
  Generates a JWT token for the given user claims.

  ## Examples

      iex> PrismaticWeb.Auth.generate_jwt(%{user_id: 1, role: :admin})
      {:ok, "***REMOVED***"}

      iex> PrismaticWeb.Auth.generate_jwt(%{invalid: :claims})
      {:error, :invalid_claims}
  """
  @spec generate_jwt(map()) :: {:ok, String.t()} | {:error, term()}
  def generate_jwt(claims) do
    JWT.generate_token(claims)
  end

  @doc """
  Verifies a JWT token and returns the claims.

  ## Examples

      iex> PrismaticWeb.Auth.verify_jwt(valid_token)
      {:ok, %{"user_id" => 1, "role" => "admin"}}

      iex> PrismaticWeb.Auth.verify_jwt("invalid.token")
      {:error, :invalid_token}
  """
  @spec verify_jwt(String.t()) :: {:ok, map()} | {:error, term()}
  def verify_jwt(token) do
    JWT.verify_token(token)
  end

  @doc """
  Authenticates a user with username and password.

  ## Examples

      iex> PrismaticWeb.Auth.authenticate("admin", "correct_password")
      {:ok, %User{id: 1, username: "admin", role: :admin}}

      iex> PrismaticWeb.Auth.authenticate("admin", "wrong_password")
      {:error, :invalid_credentials}
  """
  @spec authenticate(String.t(), String.t()) :: {:ok, User.t()} | {:error, term()}
  def authenticate(username, _password) do
    # TODO(PLAT-AUTH-001): Uncomment when User.get_by_username/1 is fully implemented
    # {:ok, user} ->
    #   if User.verify_password(user, password) do
    #     {:ok, user}
    #   else
    #     {:error, :invalid_credentials}
    #   end
    # TODO(PLAT-AUTH-001): Uncomment when User.get_by_username/1 is fully implemented
    # {:error, :not_found} ->
    #   # Prevent timing attacks by still hashing
    #   Bcrypt.no_user_verify()
    #   {:error, :invalid_credentials}
    {:error, :not_implemented} = User.get_by_username(username)
    {:error, :not_implemented}
  end

  @doc """
  Creates a session for an authenticated user.

  ## Examples

      iex> user = %User{id: 1, username: "admin", role: :admin}
      iex> request_info = %{ip: "127.0.0.1", user_agent: "Browser"}
      iex> PrismaticWeb.Auth.create_session(user, request_info)
      {:ok, %Session{id: "session_123", user_id: 1}}
  """
  @spec create_session(User.t(), map()) :: {:ok, Session.t()} | {:error, term()}
  def create_session(user, request_info \\ %{}) do
    Session.create(user, request_info)
  end

  @doc """
  Gets the current user from a session token.

  ## Examples

      iex> PrismaticWeb.Auth.get_current_user("valid_session_token")
      {:ok, %User{id: 1, username: "admin"}}

      iex> PrismaticWeb.Auth.get_current_user("invalid_token")
      {:error, :session_not_found}
  """
  @spec get_current_user(String.t()) :: {:ok, User.t()} | {:error, term()}
  def get_current_user(session_token) do
    case Session.get_by_token(session_token) do
      # TODO(PLAT-AUTH-001): Uncomment when Session.get_by_token/1 is fully implemented
      # {:ok, session} ->
      #   if Session.valid?(session) do
      #     User.get_by_id(session.user_id)
      #   else
      #     {:error, :session_expired}
      #   end

      {:error, :not_implemented} ->
        {:error, :not_implemented}

      error ->
        error
    end
  end

  @doc """
  Checks if a user has the specified role.

  ## Examples

      iex> user = %User{role: :admin}
      iex> PrismaticWeb.Auth.has_role?(user, :admin)
      true

      iex> user = %User{role: :viewer}
      iex> PrismaticWeb.Auth.has_role?(user, :admin)
      false
  """
  @spec has_role?(map(), role()) :: boolean()
  def has_role?(%{role: user_role}, required_role) do
    role_hierarchy(user_role) >= role_hierarchy(required_role)
  end

  @doc """
  Checks if a user can access a resource with the given permission.

  ## Examples

      iex> user = %User{role: :admin}
      iex> PrismaticWeb.Auth.can_access?(user, :dashboard, :read)
      true

      iex> user = %User{role: :viewer}
      iex> PrismaticWeb.Auth.can_access?(user, :config, :write)
      false
  """
  @spec can_access?(User.t(), resource(), permission()) :: boolean()
  def can_access?(user, resource, permission) do
    required_role = required_role_for(resource, permission)
    has_role?(user, required_role)
  end

  @doc """
  Invalidates a session.

  ## Examples

      iex> PrismaticWeb.Auth.logout("session_token")
      :ok
  """
  @spec logout(String.t()) :: :ok | {:error, term()}
  def logout(session_token) do
    Session.invalidate(session_token)
  end

  @doc """
  Generates a secure secret key for JWT signing.

  ## Examples

      iex> PrismaticWeb.Auth.generate_secret()
      "a1b2c3d4e5f6..."
  """
  @spec generate_secret() :: String.t()
  def generate_secret do
    64 |> :crypto.strong_rand_bytes() |> Base.encode64()
  end

  # Private functions

  defp role_hierarchy(:viewer), do: 1
  defp role_hierarchy(:agent), do: 2
  defp role_hierarchy(:admin), do: 3

  defp required_role_for(:dashboard, :read), do: :viewer
  defp required_role_for(:dashboard, :write), do: :agent
  defp required_role_for(:agents, :read), do: :agent
  defp required_role_for(:agents, :write), do: :admin
  defp required_role_for(:storage, :read), do: :viewer
  defp required_role_for(:storage, :write), do: :agent
  defp required_role_for(:users, _), do: :admin
  defp required_role_for(:config, _), do: :admin
  defp required_role_for(_, _), do: :admin
end
