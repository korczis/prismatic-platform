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
  def init(opts) do
    # Pre-compute static headers at init time instead of per-request
    # NOTE: CSP is computed at runtime in call/2 because the ContentSecurityPolicy
    # GenServer may not be running at compile time (Plug.Builder calls init/1
    # during compilation).
    config = Application.get_env(:prismatic_web, :security, [])

    Keyword.merge(opts,
      csp_enabled: Keyword.get(config, :csp_enabled, true),
      hsts_header: build_hsts_header(config),
      permissions_policy: permissions_policy()
    )
  end

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, opts) do
    csp =
      if Keyword.get(opts, :csp_enabled) do
        csp_header(conn.assigns[:csp_nonce])
      end

    conn
    |> maybe_put_header("content-security-policy", csp)
    |> maybe_put_header("strict-transport-security", Keyword.get(opts, :hsts_header))
    |> put_resp_header("x-frame-options", "SAMEORIGIN")
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("x-xss-protection", "1; mode=block")
    |> put_resp_header("referrer-policy", "strict-origin-when-cross-origin")
    |> put_resp_header("permissions-policy", Keyword.get(opts, :permissions_policy))
  end

  defp maybe_put_header(conn, _name, nil), do: conn
  defp maybe_put_header(conn, name, value), do: put_resp_header(conn, name, value)

  defp build_hsts_header(config) do
    force_ssl = Keyword.get(config, :force_ssl, Mix.env() != :dev)

    if force_ssl do
      max_age = Keyword.get(config, :hsts_max_age, 31_536_000)
      "max-age=#{max_age}; includeSubDomains"
    end
  end

  # CSP is generated per-request because it embeds a per-request nonce.
  # The base config (host/env allowlists) is environment-static, so the
  # ContentSecurityPolicy GenServer caches the parsed config; only the
  # header string assembly + nonce splice happens per request.
  defp csp_header(nonce) do
    PrismaticWeb.Security.ContentSecurityPolicy.generate_csp_header(nonce)
  catch
    _kind, _reason ->
      fallback_csp_header(nonce)
  end

  # Fallback CSP for when dynamic ContentSecurityPolicy GenServer is not available
  defp fallback_csp_header(nonce) do
    # Use HTTPS URLs - CSP doesn't support protocol-relative URLs.
    # Sanitize the host to prevent CSP directive injection via PHX_HOST.
    raw_host = System.get_env("PHX_HOST", "localhost")
    host = sanitize_csp_host(raw_host)
    fly_host = fly_app_host()

    # Build domain-specific source entries
    domain_sources = Enum.join(fallback_domain_https_sources(host, fly_host), " ")
    ws_sources = Enum.join(fallback_domain_ws_sources(host, fly_host), " ")
    # Phase 1: nonce is accepted but not emitted (see ContentSecurityPolicy).
    _ = nonce

    """
    default-src 'self';
    script-src 'self' 'unsafe-inline' 'unsafe-eval' #{domain_sources} https://cdn.jsdelivr.net https://d3js.org https://unpkg.com https://cdnjs.cloudflare.com;
    style-src 'self' 'unsafe-inline' #{domain_sources} https://cdn.jsdelivr.net https://unpkg.com https://cdnjs.cloudflare.com https://fonts.googleapis.com;
    img-src 'self' data: https: #{domain_sources};
    font-src 'self' data: #{domain_sources} https://cdn.jsdelivr.net https://fonts.gstatic.com;
    connect-src 'self' ws: wss: #{domain_sources} #{ws_sources};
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

  defp fallback_domain_https_sources(host, fly_host) do
    ["https://#{host}" | if(fly_host, do: ["https://#{fly_host}"], else: [])]
  end

  defp fallback_domain_ws_sources(host, fly_host) do
    base = ["ws://#{host}", "wss://#{host}"]
    fly = if fly_host, do: ["ws://#{fly_host}", "wss://#{fly_host}"], else: []
    base ++ fly
  end

  defp fly_app_host do
    case System.get_env("FLY_APP_NAME") do
      nil -> nil
      app_name -> sanitize_csp_host("#{app_name}.fly.dev")
    end
  end

  # Sanitizes a PHX_HOST value for safe interpolation into CSP header values.
  # Strips characters that would allow directive injection (semicolons, newlines,
  # carriage returns, null bytes, quotes, spaces) and falls back to the default
  # host when the result is not a valid hostname.
  @spec sanitize_csp_host(String.t()) :: String.t()
  defp sanitize_csp_host(host) do
    sanitized = String.replace(host, ~r/[\s\n\r\t\0;'"<>\\]/, "")

    if valid_hostname?(sanitized) do
      sanitized
    else
      "localhost"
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
