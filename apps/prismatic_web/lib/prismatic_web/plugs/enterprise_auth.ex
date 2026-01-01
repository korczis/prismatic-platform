defmodule PrismaticWeb.Plugs.EnterpriseAuth do
  @moduledoc """
  Enterprise authentication and authorization middleware.

  Provides multi-layered security:
  1. Token validation (JWT signature and expiry)
  2. User verification (account active, not locked)
  3. Tenant isolation enforcement
  4. Permission/scope verification
  5. Rate limiting per token
  6. Audit logging

  ## Usage

      # In router
      pipeline :api_auth do
        plug PrismaticWeb.Plugs.EnterpriseAuth, tenant_required: true
      end

      # In controller with permission check
      plug PrismaticWeb.Plugs.EnterpriseAuth,
        tenant_required: true,
        permissions: ["read:cases", "write:evidence"]
  """

  import Plug.Conn
  import Phoenix.Controller

  alias PrismaticWeb.Auth.EnterpriseGuardian
  alias PrismaticWeb.Accounts

  require Logger

  @type opts :: [
          tenant_required: boolean(),
          permissions: [String.t()],
          rate_limit: integer()
        ]

  def init(opts), do: opts

  def call(conn, opts) do
    with {:ok, token} <- extract_token(conn),
         {:ok, claims} <- EnterpriseGuardian.decode_and_verify(token),
         {:ok, user} <- EnterpriseGuardian.resource_from_claims(claims),
         :ok <- verify_user_active(user),
         :ok <- verify_tenant_access(conn, claims, opts),
         :ok <- verify_permissions(claims, opts),
         :ok <- check_rate_limit(token, opts) do

      conn
      |> assign(:current_user, user)
      |> assign(:current_tenant_id, claims["tenant_id"])
      |> assign(:token_claims, claims)
      |> log_auth_success(user, claims)
    else
      {:error, :no_token} ->
        conn |> unauthorized("Missing authorization token")

      {:error, :token_expired} ->
        conn |> unauthorized("Token expired")

      {:error, :invalid_token} ->
        conn |> unauthorized("Invalid token")

      {:error, :user_not_found} ->
        conn |> unauthorized("User not found")

      {:error, :user_inactive} ->
        conn |> forbidden("User account inactive")

      {:error, :user_locked} ->
        conn |> forbidden("User account locked")

      {:error, :access_denied} ->
        conn |> forbidden("Access denied to this workspace")

      {:error, :insufficient_permissions} ->
        conn |> forbidden("Insufficient permissions")

      {:error, :rate_limit_exceeded} ->
        conn |> rate_limited("Rate limit exceeded")

      {:error, reason} ->
        Logger.error("[Auth] Authentication failed: #{inspect(reason)}")
        conn |> unauthorized("Authentication failed")
    end
  end

  ## Private Helpers

  defp extract_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] -> {:ok, token}
      _ -> {:error, :no_token}
    end
  end

  defp verify_user_active(%{confirmed_at: nil}), do: {:error, :user_inactive}
  defp verify_user_active(%{locked_at: locked}) when not is_nil(locked), do: {:error, :user_locked}
  defp verify_user_active(_user), do: :ok

  defp verify_tenant_access(conn, claims, opts) do
    if opts[:tenant_required] do
      case get_tenant_from_request(conn) do
        {:ok, tenant_id} ->
          EnterpriseGuardian.verify_workspace_access(claims, tenant_id)

        {:error, _} ->
          {:error, :tenant_not_specified}
      end
    else
      :ok
    end
  end

  defp get_tenant_from_request(conn) do
    # Try multiple sources: path params, query params, headers
    cond do
      conn.path_params["workspace_id"] ->
        {:ok, conn.path_params["workspace_id"]}

      conn.query_params["workspace_id"] ->
        {:ok, conn.query_params["workspace_id"]}

      tenant_id = get_req_header(conn, "x-tenant-id") |> List.first() ->
        {:ok, tenant_id}

      true ->
        {:error, :tenant_not_found}
    end
  end

  defp verify_permissions(claims, opts) do
    required_permissions = opts[:permissions] || []

    if Enum.empty?(required_permissions) do
      :ok
    else
      Enum.reduce_while(required_permissions, :ok, fn perm, acc ->
        case EnterpriseGuardian.verify_permission(claims, perm) do
          :ok -> {:cont, acc}
          error -> {:halt, error}
        end
      end)
    end
  end

  defp check_rate_limit(token, opts) do
    rate_limit = opts[:rate_limit] || 1000

    # Simple in-memory rate limiting (use Redis in production)
    token_hash = :crypto.hash(:sha256, token) |> Base.encode16(case: :lower)

    case PrismaticWeb.RateLimiter.check_limit(token_hash, rate_limit) do
      :ok -> :ok
      {:error, :rate_limit_exceeded} -> {:error, :rate_limit_exceeded}
    end
  rescue
    _ -> :ok  # Fallback if rate limiter not available
  end

  defp log_auth_success(conn, user, claims) do
    Logger.debug("[Auth] Authenticated: user=#{user.id} tenant=#{claims["tenant_id"]}")
    conn
  end

  defp unauthorized(conn, message) do
    conn
    |> put_status(401)
    |> json(%{error: "Unauthorized", message: message})
    |> halt()
  end

  defp forbidden(conn, message) do
    conn
    |> put_status(403)
    |> json(%{error: "Forbidden", message: message})
    |> halt()
  end

  defp rate_limited(conn, message) do
    conn
    |> put_status(429)
    |> json(%{error: "Too Many Requests", message: message})
    |> halt()
  end
end
