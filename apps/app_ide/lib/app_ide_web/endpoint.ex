defmodule AppIdeWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :app_ide
  @moduledoc false

  # SECURITY (P0): signing_salt is read from APP_IDE_SESSION_SIGNING_SALT at
  # compile time via System.get_env/2 with a dev-only fallback — the same
  # compile-time pattern as SparklineWeb.Endpoint / PrismaticPerimeterWeb.Endpoint.
  # PrismaticWeb.Endpoint instead resolves its salt via a runtime MFA
  # (PrismaticWeb.SessionSalt.fetch!/0) that would survive `init_mode:
  # :compile` in :prod — a stronger mechanism in principle, but NOT adopted
  # here because that mechanism is itself currently broken: nothing in
  # config/*.exs ever populates :prismatic_web, :session_signing_salt (see
  # PrismaticWeb.SessionSaltRegressionTest, 2/7 tests failing as of this
  # commit), so PrismaticWeb.SessionSalt.fetch!/0 raises unconditionally in
  # every environment today. Copying that pattern here would propagate a
  # demonstrably broken mechanism. Instead, this endpoint IS unconditionally
  # started in production (AppIde.Application), so config/runtime.exs now
  # `raise`s at boot — not just warns — when APP_IDE_SESSION_SIGNING_SALT is
  # missing, refusing to run a release with the compiled-in dev literal
  # baked into the artifact. A hardcoded salt in source control would let
  # anyone with repo read access forge session cookies.
  @session_signing_salt System.get_env("APP_IDE_SESSION_SIGNING_SALT", "kJ9xH2mP")

  @session_options [
    store: :cookie,
    key: "_app_ide_session",
    signing_salt: @session_signing_salt,
    same_site: "Lax",
    max_age: 24 * 60 * 60,
    secure: System.get_env("MIX_ENV") != "dev",
    http_only: true
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [
      connect_info: [:user_agent, session: @session_options],
      timeout: 45_000,
      transport_log: false,
      check_origin: false,
      compress: true
    ],
    longpoll: [
      connect_info: [:user_agent, session: @session_options],
      check_origin: false
    ]

  # Serve static files from priv/static
  plug Plug.Static,
    at: "/",
    from: :app_ide,
    gzip: false,
    only: AppIdeWeb.static_paths()

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library(),
    length: 10_000_000

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug AppIdeWeb.Router
end
