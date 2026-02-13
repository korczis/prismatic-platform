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

  # PHASE 3: Config-based control for dev plugs (replaced env string check)
  # Robust standalone mode detection via application config
  if code_reloading? and Application.compile_env(:app_ai_drift_web, :enable_dev_plugs, true) do
    plug(Phoenix.CodeReloader)
    plug(Phoenix.Ecto.CheckRepoStatus, otp_app: :app_ai_drift_web)
  else
    if code_reloading? and Application.compile_env(:app_ai_drift_web, :standalone_mode, false) do
      Logger.warning(
        "AI Drift standalone mode active - dev plugs (CodeReloader, CheckRepoStatus) disabled"
      )
    end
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

  @doc """
  Callback invoked for dynamically configuring the endpoint.
  """
  def init(_key, config) do
    {:ok, config}
  end
end
