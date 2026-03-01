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
    # Use HTTPS URLs - CSP doesn't support protocol-relative URLs.
    # Sanitize the host to prevent CSP directive injection via PHX_HOST.
    raw_host = System.get_env("PHX_HOST", "prismatic-reality.com")
    host = sanitize_csp_host(raw_host)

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

  # Sanitizes a PHX_HOST value for safe interpolation into CSP header values.
  # Strips characters that would allow directive injection (semicolons, newlines,
  # carriage returns, null bytes, quotes, spaces) and falls back to the default
  # host when the result is not a valid hostname.
  @spec sanitize_csp_host(String.t()) :: String.t()
  defp sanitize_csp_host(host) do
    sanitized =
      host
      |> String.replace(~r/[\s\n\r\t\0;'"<>\\]/, "")

    if valid_hostname?(sanitized) do
      sanitized
    else
      "prismatic-reality.com"
    end
  end

  # Validates that a string looks like a safe hostname (optionally with a port).
  # Accepts: labels of [a-z0-9-], separated by dots, optional :<port>.
  # Rejects anything containing injection characters or not matching the pattern.
  @spec valid_hostname?(String.t()) :: boolean()
  defp valid_hostname?(host) when is_binary(host) and byte_size(host) > 0 do
    host =~ ~r/\A[a-zA-Z0-9][a-zA-Z0-9\-\.]*[a-zA-Z0-9](:\d+)?\z/
  end

  defp valid_hostname?(_), do: false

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
