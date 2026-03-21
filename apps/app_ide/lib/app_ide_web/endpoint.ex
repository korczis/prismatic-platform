defmodule AppIdeWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :app_ide
  @moduledoc false

  @session_options [
    store: :cookie,
    key: "_app_ide_session",
    signing_salt: "kJ9xH2mP",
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
