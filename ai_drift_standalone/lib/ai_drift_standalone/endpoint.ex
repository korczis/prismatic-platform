defmodule AiDriftStandalone.Endpoint do
  @moduledoc """
  Phoenix Endpoint for AI Drift Standalone application.

  Configures the HTTP server and request pipeline for the standalone AI Drift service.
  Runs on port 4005 by default to avoid conflicts with other Prismatic services.
  """

  use Phoenix.Endpoint, otp_app: :ai_drift_standalone

  # The session will be stored in the cookie and signed,
  # this means its contents can be read but not tampered with.
  @session_options [
    store: :cookie,
    key: "_ai_drift_key",
    signing_salt: "ai_drift_salt",
    same_site: "Lax"
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]]

  # Code reloading for development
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
    json_decoder: Phoenix.json_library(),
    length: 100_000_000

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options

  # CORS configuration for API access
  plug CORSPlug,
    origin: ["http://localhost:3000", "http://localhost:4000", "http://localhost:4001"],
    max_age: 86400,
    methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]

  plug AiDriftStandalone.Router
end