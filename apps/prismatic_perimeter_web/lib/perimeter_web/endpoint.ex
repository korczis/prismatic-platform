defmodule PrismaticPerimeterWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for Prismatic Perimeter standalone web server.

  Serves Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Endpoint, otp_app: :prismatic_perimeter_web

  # Session configuration for Swagger UI
  #
  # SECURITY (P0/P1): The previous `signing_salt: "PERIMETER_SALT"` was a
  # placeholder hardcoded constant — anyone with repo access could forge
  # session cookies. Salt is now read from PERIMETER_SESSION_SIGNING_SALT.
  # http_only/secure flags harden the cookie against XSS exfiltration and
  # plaintext transmission.
  @session_signing_salt System.get_env(
                          "PERIMETER_SESSION_SIGNING_SALT",
                          "perimeter-dev-salt-do-not-use-in-prod"
                        )

  @session_options [
    store: :cookie,
    key: "_perimeter_key",
    signing_salt: @session_signing_salt,
    same_site: "Lax",
    http_only: true,
    secure: Mix.env() == :prod,
    max_age: 24 * 60 * 60
  ]

  # Serve static files for Swagger UI
  plug Plug.Static,
    at: "/",
    from: :prismatic_perimeter_web,
    gzip: false,
    only: []

  # Code reloading for development
  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Parse request body
  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug PrismaticPerimeterWeb.Router

end
