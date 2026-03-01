defmodule PrismaticWeb.Plugs.SecurityHeaders do
  @moduledoc """
  Adds security headers to all responses.

  Headers include:
  - Content-Security-Policy (CSP)
  - Strict-Transport-Security (HSTS)
  - X-Frame-Options
  - X-Content-Type-Options
  - X-XSS-Protection
  - Referrer-Policy
  - Permissions-Policy

  ## Usage

  Add to endpoint.ex:

      plug PrismaticWeb.Plugs.SecurityHeaders

  ## Configuration

  Security headers can be configured in config/runtime.exs:

      config :prismatic_web, :security,
        force_ssl: true,
        hsts_max_age: 31_536_000,
        csp_enabled: true
  """

  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, _opts) do
    config = Application.get_env(:prismatic_web, :security, [])

    conn
    |> maybe_add_csp(config)
    |> maybe_add_hsts(config)
    |> put_resp_header("x-frame-options", "SAMEORIGIN")
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("x-xss-protection", "1; mode=block")
    |> put_resp_header("referrer-policy", "strict-origin-when-cross-origin")
    |> put_resp_header("permissions-policy", permissions_policy())
  end

  defp maybe_add_csp(conn, config) do
    if Keyword.get(config, :csp_enabled, true) do
      put_resp_header(conn, "content-security-policy", csp_header())
    else
      conn
    end
  end

  defp maybe_add_hsts(conn, config) do
    env = System.get_env("MIX_ENV") || "dev"
    force_ssl = Keyword.get(config, :force_ssl, env != "dev")

    if force_ssl do
      max_age = Keyword.get(config, :hsts_max_age, 31_536_000)
      put_resp_header(conn, "strict-transport-security", "max-age=#{max_age}; includeSubDomains")
    else
      conn
    end
  end

  defp csp_header do
    # Use HTTPS URLs - CSP doesn't support protocol-relative URLs
    host = System.get_env("PHX_HOST", "prismatic-reality.com")

    """
    default-src 'self';
    script-src 'self' 'unsafe-inline' 'unsafe-eval' https://#{host} https://cdn.jsdelivr.net https://d3js.org https://unpkg.com https://cdnjs.cloudflare.com;
    style-src 'self' 'unsafe-inline' https://#{host} https://cdn.jsdelivr.net https://unpkg.com https://cdnjs.cloudflare.com https://fonts.googleapis.com;
    img-src 'self' data: https: https://#{host};
    font-src 'self' data: https://#{host} https://cdn.jsdelivr.net https://fonts.gstatic.com;
    connect-src 'self' ws: wss: https://#{host};
    worker-src 'self' blob:;
    object-src 'none';
    media-src 'self';
    manifest-src 'self';
    frame-ancestors 'self';
    form-action 'self';
    base-uri 'self'
    """
    |> String.replace("\n", " ")
    |> String.trim()
  end

  defp permissions_policy do
    Enum.join(
      [
        "geolocation=()",
        "microphone=()",
        "camera=()",
        "payment=()",
        "usb=()",
        "magnetometer=()",
        "gyroscope=()",
        "accelerometer=()"
      ],
      ", "
    )
  end
end
