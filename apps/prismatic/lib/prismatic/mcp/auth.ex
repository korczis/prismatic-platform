defmodule Prismatic.MCP.Auth do
  @moduledoc """
  MCP Authentication and Authorization module.

  Provides authentication and authorization for MCP endpoints including:
  - Bearer token authentication
  - Role-based access control (RBAC)
  - Permission validation
  - Token validation
  - User context extraction

  ## Permissions

  - `mcp.read` - Read access to describe, state, tools endpoints
  - `mcp.exec` - Execute operations via /exec endpoint
  - `mcp.admin` - Full administrative access

  ## Configuration

      config :prismatic, :mcp,
        require_auth: true,
        auth_tokens: %{
          "token123" => %{user: "admin", roles: ["mcp.read", "mcp.exec", "mcp.admin"]},
          "token456" => %{user: "viewer", roles: ["mcp.read"]}
        }
  """

  require Logger

  @type user_info :: %{
          user: String.t(),
          roles: [String.t()],
          token: String.t()
        }

  @doc """
  Authenticate a connection using Bearer token.

  ## Examples

      # With valid token in Authorization header
      {:ok, user_info} = Auth.authenticate(conn)

      # Without auth or invalid token
      {:error, :unauthorized}
  """
  @spec authenticate(Plug.Conn.t()) :: {:ok, user_info()} | {:error, :unauthorized}
  def authenticate(conn) do
    case get_bearer_token(conn) do
      {:ok, token} ->
        validate_token(token)

      :error ->
        Logger.debug("No bearer token found in request")
        {:error, :unauthorized}
    end
  end

  @doc """
  Authorize exec permission for a user.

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
    if has_permission?(user_info, "mcp.exec") do
      :ok
    else
      Logger.warning("User #{user_info.user} lacks mcp.exec permission")
      {:error, :forbidden}
    end
  end

  @doc """
  Check if user has a specific permission.

  ## Examples

      iex> has_permission?(user_info, "mcp.read")
      true

      iex> has_permission?(user_info, "mcp.admin")
      false
  """
  @spec has_permission?(user_info(), String.t()) :: boolean()
  def has_permission?(user_info, permission) do
    permission in user_info.roles or "mcp.admin" in user_info.roles
  end

  @doc """
  Validate authentication token.

  ## Examples

      {:ok, user_info} = validate_token("valid_token")
      {:error, :invalid_token} = validate_token("invalid_token")
  """
  @spec validate_token(String.t()) :: {:ok, user_info()} | {:error, :invalid_token}
  def validate_token(token) do
    auth_tokens = get_auth_tokens()

    case Map.get(auth_tokens, token) do
      nil ->
        Logger.warning("Invalid authentication token attempted")
        {:error, :invalid_token}

      user_data ->
        user_info = %{
          user: user_data.user,
          roles: user_data.roles || ["mcp.read"],
          token: token
        }

        Logger.debug("Authenticated user: #{user_info.user}")
        {:ok, user_info}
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

  defp get_auth_tokens do
    Application.get_env(:prismatic, :mcp)[:auth_tokens] || %{
      # Default development token - CHANGE IN PRODUCTION
      "dev_token_change_me" => %{
        user: "dev_user",
        roles: ["mcp.read", "mcp.exec", "mcp.admin"]
      }
    }
  end
end
