defmodule Prismatic.MCP.Auth do
  @moduledoc """
  MCP Authentication and Authorization module.

  Provides authentication and authorization for MCP endpoints including:
  - JWT Bearer token authentication via PrismaticCore.Auth.JWT
  - Role-based access control (RBAC) via PrismaticCore.Auth.RBAC
  - Permission validation
  - Token validation and claims extraction
  - User context extraction

  ## Permissions

  - `mcp:read` - Read access to describe, state, tools endpoints
  - `mcp:exec` - Execute operations via /exec endpoint
  - `mcp:admin` - Full administrative access

  ## Integration

  This module integrates with:
  - **PrismaticCore.Auth.JWT** - JWT token verification and validation
  - **PrismaticCore.Auth.RBAC** - Role-based permission checking

  ## Configuration

      config :prismatic, :mcp,
        require_auth: true,
        jwt_secret: System.get_env("JWT_SECRET")  # Or configure in PrismaticCore.Auth.JWT
  """

  require Logger

  alias PrismaticCore.Auth.JWT
  alias PrismaticCore.Auth.RBAC

  @type user_info :: %{
          user: String.t(),
          roles: [String.t()],
          permissions: [String.t()],
          claims: map(),
          token: String.t()
        }

  @doc """
  Authenticate a connection using JWT Bearer token.

  Validates the JWT token and extracts user information and claims.

  ## Examples

      # With valid JWT token in Authorization header
      {:ok, user_info} = Auth.authenticate(conn)

      # Without auth or invalid token
      {:error, :unauthorized}
  """
  @spec authenticate(Plug.Conn.t()) :: {:ok, user_info()} | {:error, :unauthorized | atom()}
  def authenticate(conn) do
    case get_bearer_token(conn) do
      {:ok, token} ->
        validate_jwt_token(token)

      :error ->
        Logger.debug("No bearer token found in request")
        {:error, :unauthorized}
    end
  end

  @doc """
  Authorize exec permission for a user using RBAC.

  Checks if the user has the `mcp:exec` permission via RBAC system.

  ## Examples

      # User with exec permission
      :ok = Auth.authorize_exec(user_info)

      # User without exec permission
      {:error, :forbidden}
  """
  @spec authorize_exec(user_info() | nil) :: :ok | {:error, :forbidden}
  def authorize_exec(nil) do
    Logger.warning("Authorization check for nil user")
    {:error, :forbidden}
  end

  def authorize_exec(user_info) do
    # Extract user ID from claims or use the user field
    user_id = get_user_id(user_info)

    # Check permission via RBAC system
    permissions = RBAC.get_user_permissions(user_id)

    if "mcp:exec" in permissions do
      :ok
    else
      Logger.warning("User #{user_info.user} lacks mcp:exec permission")
      {:error, :forbidden}
    end
  end

  @doc """
  Check if user has a specific permission using RBAC.

  ## Examples

      iex> has_permission?(user_info, "mcp:read")
      true

      iex> has_permission?(user_info, "mcp:admin")
      false
  """
  @spec has_permission?(user_info(), String.t()) :: boolean()
  def has_permission?(user_info, permission) do
    user_id = get_user_id(user_info)
    permissions = RBAC.get_user_permissions(user_id)
    permission in permissions
  end

  @doc """
  Validate JWT authentication token and extract claims.

  Uses PrismaticCore.Auth.JWT for secure token validation.

  ## Examples

      {:ok, user_info} = validate_jwt_token("valid_jwt_token")
      {:error, :invalid_token} = validate_jwt_token("invalid_token")
  """
  @spec validate_jwt_token(String.t()) ::
          {:ok, user_info()} | {:error, :invalid_token | :token_expired | :invalid_signature}
  def validate_jwt_token(token) do
    case JWT.verify_token(token) do
      {:ok, claims} ->
        # Extract user information from JWT claims
        user_id = Map.get(claims, "sub") || Map.get(claims, "user_id")
        username = Map.get(claims, "username") || user_id
        roles = Map.get(claims, "roles", [])

        # Get user permissions from RBAC
        permissions = get_user_permissions(user_id)

        user_info = %{
          user: username,
          user_id: user_id,
          roles: roles,
          permissions: permissions,
          claims: claims,
          token: token
        }

        Logger.debug("Authenticated user: #{user_info.user} with JWT")
        {:ok, user_info}

      {:error, :token_expired} ->
        Logger.warning("Expired JWT token attempted")
        {:error, :token_expired}

      {:error, :invalid_signature} ->
        Logger.warning("Invalid JWT signature attempted")
        {:error, :invalid_signature}

      {:error, reason} ->
        Logger.warning("JWT validation failed: #{classify_auth_error(reason)}")
        {:error, :invalid_token}
    end
  end

  # Private functions

  defp get_bearer_token(conn) do
    case Plug.Conn.get_req_header(conn, "authorization") do
      ["Bearer " <> token] -> {:ok, token}
      ["bearer " <> token] -> {:ok, token}
      _ -> :error
    end
  end

  defp get_user_id(user_info) do
    Map.get(user_info, :user_id) || Map.get(user_info, :user)
  end

  defp get_user_permissions(user_id) do
    # RBAC.get_user_permissions/1 already returns all permissions
    # (including inherited from roles and role hierarchy)
    RBAC.get_user_permissions(user_id)
  end

  defp classify_auth_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_auth_error(%{message: msg}) when is_binary(msg), do: "validation_error"
  defp classify_auth_error(_reason), do: "unknown_auth_error"
end
