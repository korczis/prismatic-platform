defmodule PrismaticApiWeb.Plugs.SecurityHeaders do
  @moduledoc """
  Adds security-relevant response headers to every Prismatic API response.

  ## Rationale (P1 security fix)

  `PrismaticApi.Endpoint` previously responded with no security headers at
  all. Even for a JSON-only API surface, the following are best practice:

  - `Strict-Transport-Security` — force browsers to use HTTPS for the API
    host on subsequent requests (relevant when the API is reachable via a
    browser, e.g. for Swagger UI or fetch() from a SPA).
  - `X-Content-Type-Options: nosniff` — prevents MIME-sniffing turning a
    JSON error body into an executable script.
  - `X-Frame-Options: DENY` — defense-in-depth against UI redress / framing
    of API responses, even though APIs generally aren't framed.
  - `Referrer-Policy: no-referrer` — keeps API URLs (which may carry
    sensitive path parameters) out of cross-origin Referer headers.
  - `Cross-Origin-Resource-Policy: same-origin` — blocks cross-origin
    `<img>`/`<script>` loads of API responses (Spectre-style leakage
    defense; CORS still governs `fetch()` access).

  This plug intentionally does NOT set Content-Security-Policy: a JSON API
  has no inline scripts or external resources, so CSP would add no value.
  The web app (`prismatic_web`) has its own richer CSP-aware
  `SecurityHeaders` plug for HTML responses.

  ## Configuration

      config :prismatic_api, :security_headers,
        hsts_enabled: true,
        hsts_max_age: 31_536_000

  Both default to safe values; override only if you have a specific reason
  (e.g. disabling HSTS during a domain migration).
  """

  @behaviour Plug

  import Plug.Conn

  @hsts_default_max_age 31_536_000

  @impl Plug
  @spec init(keyword()) :: keyword()
  def init(opts) do
    config = Application.get_env(:prismatic_api, :security_headers, [])

    Keyword.merge(opts,
      hsts_enabled: Keyword.get(config, :hsts_enabled, default_hsts_enabled?()),
      hsts_max_age: Keyword.get(config, :hsts_max_age, @hsts_default_max_age)
    )
  end

  @impl Plug
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, opts) do
    conn
    |> maybe_put_hsts(opts)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("x-frame-options", "DENY")
    |> put_resp_header("referrer-policy", "no-referrer")
    |> put_resp_header("cross-origin-resource-policy", "same-origin")
    |> put_resp_header("x-permitted-cross-domain-policies", "none")
  end

  defp maybe_put_hsts(conn, opts) do
    if Keyword.get(opts, :hsts_enabled) do
      max_age = Keyword.get(opts, :hsts_max_age, @hsts_default_max_age)

      put_resp_header(
        conn,
        "strict-transport-security",
        "max-age=#{max_age}; includeSubDomains"
      )
    else
      conn
    end
  end

  defp default_hsts_enabled? do
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0) do
      Mix.env() != :dev
    else
      true
    end
  end
end
