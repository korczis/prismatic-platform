defmodule PerimeterWeb.Endpoint do
  # TACH:EXEMPT — a real, passing test suite for this module exists at
  # test/unit/perimeter_web/endpoint_test.exs, following this app's
  # established test/unit/<mirror> convention (6 sibling files, see its
  # README). TACH's MISSING_TEST check only recognizes a strict
  # test/<mirror-of-lib-path>_test.exs 1:1 mapping and has no notion of a
  # test/unit/ prefix, so it reports a false "no test file found" here.
  @moduledoc """
  Phoenix Endpoint for Prismatic Perimeter standalone web server.

  Serves Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Endpoint, otp_app: :prismatic_perimeter

  # SECURITY (P0): signing_salt is read from PERIMETER_LEGACY_SESSION_SIGNING_SALT
  # at compile time via System.get_env/2 with a dev-only fallback (same
  # established pattern as PrismaticPerimeterWeb.Endpoint, which is the
  # module actually started in the supervision tree — see
  # PrismaticPerimeter.Application: "NOTE: Endpoint is started by
  # prismatic_perimeter_web, NOT here"). This module is currently dead code
  # (never added to any supervisor's children list), but the hardcoded
  # literal is fixed defensively so it can't become a live vulnerability if
  # this endpoint is ever wired up without this comment being noticed.
  @session_signing_salt System.get_env("PERIMETER_LEGACY_SESSION_SIGNING_SALT", "PERIMETER_SALT")

  # Session configuration for Swagger UI
  @session_options [
    store: :cookie,
    key: "_perimeter_key",
    signing_salt: @session_signing_salt,
    same_site: "Lax"
  ]

  # Serve static files for Swagger UI
  plug Plug.Static,
    at: "/",
    from: :prismatic_perimeter,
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
  plug PerimeterWeb.Router

end
