defmodule PrismaticIrPvmWebWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :prismatic_ir_pvm_web

  @session_options [
    store: :cookie,
    key: "_prismatic_ir_pvm_web_key",
    signing_salt: "xK3mZ9pL",
    same_site: "Lax"
  ]

  socket "/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session_options]]

  plug Plug.Static,
    at: "/",
    from: :prismatic_ir_pvm_web,
    gzip: false,
    only: PrismaticIrPvmWebWeb.static_paths()

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
  end

  plug Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug PrismaticIrPvmWebWeb.Router
end
