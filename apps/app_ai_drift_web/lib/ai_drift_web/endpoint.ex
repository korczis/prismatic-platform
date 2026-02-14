defmodule AppAiDriftWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for AI Drift Web application.

  Serves REST API endpoints and LiveView dashboards for AI drift detection.
  """

  use Phoenix.Endpoint, otp_app: :app_ai_drift_web
  require Logger

  # Session configuration
  @session_options [
    store: :cookie,
    key: "_ai_drift_web_key",
    signing_salt: "AI_DRIFT_SALT",
    same_site: "Lax"
  ]

  # PHASE 3: Heartbeat plug for request verification (MUST BE FIRST)
  plug(AppAiDriftWeb.Plugs.HeartbeatPlug)

  # Serve static files
  plug(Plug.Static,
    at: "/",
    from: :app_ai_drift_web,
    gzip: false,
    only: AppAiDriftWeb.static_paths()
  )

  # Config-based control for dev plugs (performance optimization)
  # When :enable_dev_plugs is false, dev plugs are disabled for standalone mode
  # This eliminates file watching and compilation overhead during request handling
  if code_reloading? and Application.compile_env(:app_ai_drift_web, :enable_dev_plugs, true) do
    plug(Phoenix.CodeReloader)
    plug(Phoenix.Ecto.CheckRepoStatus, otp_app: :app_ai_drift_web)
  end

  plug(Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"
  )

  plug(Plug.RequestId)
  plug(Plug.Telemetry, event_prefix: [:phoenix, :endpoint])

  # Parse request body
  plug(Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason
  )

  plug(Plug.MethodOverride)
  plug(Plug.Head)
  plug(Plug.Session, @session_options)

  plug(AppAiDriftWeb.Router)
end
