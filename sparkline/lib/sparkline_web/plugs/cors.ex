defmodule SparklineWeb.Plugs.CORS do
  @moduledoc """
  CORS plug for allowing cross-origin requests from Lovable frontend.

  This plug handles CORS headers to enable the Sparkline API to be consumed
  by external frontend applications, particularly Lovable.

  Supports:
  - Lovable production domains (*.lovable.dev)
  - Lovable app domains (*.lovable.app)
  - Lovable preview/project domains (*.lovableproject.com)
  - Localhost for development
  - Custom origins via CORS_ALLOWED_ORIGINS env var
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    origin = get_req_header(conn, "origin") |> List.first()

    conn
    |> put_cors_headers(origin)
    |> handle_preflight(conn.method)
  end

  defp put_cors_headers(conn, origin) do
    allowed_origins = get_allowed_origins()

    # First check exact match
    if origin in allowed_origins do
      conn
      |> put_resp_header("access-control-allow-origin", origin)
    else
      # Then check pattern matching for wildcards (secure implementation)
      if origin && is_origin_allowed?(origin) do
        conn
        |> put_resp_header("access-control-allow-origin", origin)
      else
        conn
      end
    end
    |> put_resp_header("access-control-allow-methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
    |> put_resp_header(
      "access-control-allow-headers",
      "authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with, x-workspace-id"
    )
    |> put_resp_header(
      "access-control-expose-headers",
      "content-disposition, content-length, content-type"
    )
    |> put_resp_header("access-control-max-age", "3600")
  end

  defp handle_preflight(conn, "OPTIONS") do
    conn
    |> send_resp(200, "")
    |> halt()
  end

  defp handle_preflight(conn, _), do: conn

  defp get_allowed_origins do
    base_origins = [
      "https://sparkline.fly.dev",
      "https://sparkline-staging.fly.dev"
    ]

    # Add staging-specific custom domain
    staging_origins =
      if is_staging_environment?() do
        ["https://api.viral.expert"]
      else
        []
      end

    # Add Lovable-specific origins (exact matches only)
    lovable_origins = [
      # Lovable main domains
      "https://lovable.dev",
      "https://app.lovable.dev",
      "https://preview.lovable.dev",
      # Lovable app domains (for ID/registration services)
      "https://lovable.app",
      "https://id-preview.lovable.app",
      # Specific domain for immediate fix
      "https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com"
    ]

    # Add environment-specific origins
    env_origins =
      case System.get_env("CORS_ALLOWED_ORIGINS") do
        nil -> []
        origins -> String.split(origins, ",", trim: true)
      end

    # Development-only origins
    dev_origins =
      if Application.get_env(:sparkline, :environment) == :dev do
        ["http://localhost:3000", "http://localhost:5173", "http://127.0.0.1:3000"]
      else
        []
      end

    base_origins ++ staging_origins ++ lovable_origins ++ env_origins ++ dev_origins
  end

  @doc """
  Securely check if an origin matches allowed patterns.

  This prevents subdomain takeover attacks by ensuring that:
  - Domains match exactly or follow valid subdomain patterns
  - No malicious suffixes can bypass the check (e.g., lovable.dev.attacker.com)
  """
  def is_origin_allowed?(origin) when is_binary(origin) do
    uri = URI.parse(origin)

    # Reject if no host or scheme
    if is_nil(uri.host) or is_nil(uri.scheme) do
      false
    else
      # Normalize to lowercase for comparison
      host = String.downcase(uri.host)

      # Check allowed domain patterns (secure subdomain matching)
      cond do
        # Exact lovable.dev domains
        host in ["lovable.dev", "app.lovable.dev", "preview.lovable.dev"] ->
          true

        # Subdomains of lovable.dev (but not suffixes!)
        String.match?(host, ~r/^[a-z0-9\-]+\.lovable\.dev$/) ->
          true

        # Lovable.app domains
        host in ["lovable.app", "id-preview.lovable.app"] ->
          true

        # Subdomains of lovable.app
        String.match?(host, ~r/^[a-z0-9\-]+\.lovable\.app$/) ->
          true

        # Lovableproject.com subdomains (for project previews)
        String.match?(host, ~r/^[a-z0-9\-]+\.lovableproject\.com$/) ->
          true

        # Development localhost (only in dev/test environment)
        Application.get_env(:sparkline, :environment) in [:dev, :test] and
            host in ["localhost", "127.0.0.1"] ->
          true

        true ->
          false
      end
    end
  end

  def is_origin_allowed?(_), do: false

  defp is_staging_environment? do
    System.get_env("ENVIRONMENT") == "staging" ||
      System.get_env("FLY_APP_NAME") == "sparkline-staging" ||
      System.get_env("PHX_HOST") == "sparkline-staging.fly.dev"
  end
end
