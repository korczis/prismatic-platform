defmodule AppAiDriftWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for AI Drift Web application.

  Serves REST API endpoints and LiveView dashboards for AI drift detection.
  """

  use Phoenix.Endpoint, otp_app: :ai_drift_web

  # Session configuration
  @session_options [
    store: :cookie,
    key: "_ai_drift_web_key",
    signing_salt: "AI_DRIFT_SALT",
    same_site: "Lax"
  ]

  # Serve static files
  plug(Plug.Static,
    at: "/",
    from: :ai_drift_web,
    gzip: false,
    only: AppAiDriftWeb.static_paths()
  )

  # Code reloading for development
  if code_reloading? do
    plug(Phoenix.CodeReloader)
    plug(Phoenix.Ecto.CheckRepoStatus, otp_app: :ai_drift_web)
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
