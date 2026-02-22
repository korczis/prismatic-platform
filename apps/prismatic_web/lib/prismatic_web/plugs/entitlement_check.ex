defmodule PrismaticWeb.Plugs.EntitlementCheck do
  @moduledoc """
  Plug for enforcing entitlements on API endpoints.

  Checks subscription status and usage limits before allowing enrichment API calls.
  Returns proper HTTP status codes (402/403) for denied requests.

  ## Usage

      # In router or controller
      plug PrismaticWeb.Plugs.EntitlementCheck, enrichment_type: :ip_info

      # Or with dynamic enrichment type
      plug PrismaticWeb.Plugs.EntitlementCheck when action in [:enrich_ip, :enrich_email]
  """

  @behaviour Plug

  import Plug.Conn

  alias Hawkeye.Billing.EntitlementEnforcer

  require Logger

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, opts) do
    enrichment_type = get_enrichment_type(conn, opts)
    workspace_id = get_workspace_id(conn)

    case EntitlementEnforcer.enforce_with_response(workspace_id, enrichment_type) do
      {:ok, :proceed} ->
        # Entitlement check passed, continue with request
        conn

      {:error, error_response} ->
        # Entitlement check failed, return error response
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(error_response.status, Jason.encode!(error_response))
        |> halt()
    end
  end

  # Private functions

  defp get_enrichment_type(conn, opts) do
    # Check if enrichment type is specified in opts
    case Keyword.get(opts, :enrichment_type) do
      nil ->
        # Try to infer from the route/action
        infer_enrichment_type(conn)

      type ->
        type
    end
  end

  defp infer_enrichment_type(conn) do
    # Infer enrichment type from the request path or action
    cond do
      String.contains?(conn.request_path, "/ip") ->
        :ip_info

      String.contains?(conn.request_path, "/email") ->
        :email

      String.contains?(conn.request_path, "/domain") ->
        :domain

      String.contains?(conn.request_path, "/social") ->
        :social

      # Check action if available
      Map.get(conn.private, :phoenix_action) == :enrich_ip ->
        :ip_info

      Map.get(conn.private, :phoenix_action) == :enrich_email ->
        :email

      true ->
        # Default to most common type
        :ip_info
    end
  end

  defp get_workspace_id(conn) do
    # Try multiple sources for workspace ID
    # 1. From authenticated user's workspace
    # 2. From request params
    # 3. From headers (API key based auth)
    workspace_id =
      get_workspace_from_auth(conn) ||
        get_workspace_from_params(conn) ||
        get_workspace_from_headers(conn)

    if is_nil(workspace_id) do
      Logger.warning("[EntitlementCheck] No workspace_id found in request",
        path: conn.request_path,
        method: conn.method
      )
    end

    workspace_id
  end

  defp get_workspace_from_auth(conn) do
    case Map.get(conn.assigns, :current_user) do
      %{workspace_id: workspace_id} when not is_nil(workspace_id) ->
        workspace_id

      %{tenant_id: tenant_id} when not is_nil(tenant_id) ->
        # Some systems use tenant_id instead of workspace_id
        tenant_id

      _ ->
        nil
    end
  end

  defp get_workspace_from_params(conn) do
    params = conn.params || %{}

    # Check various parameter names
    params["workspace_id"] ||
      params["tenant_id"] ||
      params["organization_id"] ||
      get_in(params, ["data", "workspace_id"]) ||
      get_in(params, ["data", "tenant_id"])
  end

  defp get_workspace_from_headers(conn) do
    # Check for workspace ID in headers (for API key auth)
    case get_req_header(conn, "x-workspace-id") do
      [workspace_id | _] ->
        workspace_id

      [] ->
        # Try tenant ID header
        case get_req_header(conn, "x-tenant-id") do
          [tenant_id | _] -> tenant_id
          [] -> nil
        end
    end
  end
end
