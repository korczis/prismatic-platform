defmodule PrismaticHawkeyeWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for Hawkeye Web application.

  Provides dedicated HTTP server for Hawkeye Visitor Intelligence interface.
  Runs on PORT 4001 with "_hawkeye_session" cookies.
  """

  use Phoenix.Endpoint, otp_app: :prismatic_hawkeye_web

  # Session configuration - Hawkeye specific
  @session_options [
    store: :cookie,
    key: "_hawkeye_session",
    signing_salt: "hawkeye_salt",
    same_site: "Lax",
    # 24 hours (in seconds for cookie store)
    max_age: 24 * 60 * 60,
    secure: System.get_env("MIX_ENV") != "dev",
    http_only: true
  ]

  # WebSocket for real-time visitor analytics
  socket("/live", Phoenix.LiveView.Socket,
    websocket: [
      connect_info: [session: @session_options],
      timeout: 45_000,
      transport_log: false,
      check_origin: false,
      compress: true
    ]
  )

  # Static assets serving (minimal for Hawkeye)
  plug(Plug.Static,
    at: "/",
    from: :prismatic_hawkeye_web,
    gzip: false,
    only: ~w(assets fonts images favicon.ico robots.txt)
  )

  # Code reloading in development
  if Code.ensure_loaded?(Phoenix.LiveReloader) and
       Application.compile_env(:prismatic_hawkeye_web, :code_reloader, false) do
    socket("/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket)
    plug(Phoenix.LiveReloader)
    plug(Phoenix.CodeReloader)
  end

  # Request processing
  plug(Plug.RequestId)
  plug(Plug.Telemetry, event_prefix: [:phoenix, :endpoint])

  # Request parsing
  plug(Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()
  )

  plug(Plug.MethodOverride)
  plug(Plug.Head)
  plug(Plug.Session, @session_options)
  plug(PrismaticHawkeyeWeb.Router)
end
