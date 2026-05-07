defmodule PrismaticIrPvmWebWeb.Endpoint do
  @moduledoc """
  EMERGENCY FIX (2025-11-24): Minimal Phoenix Endpoint for PrismaticIrPvmWeb

  This app appears to be a skeleton/incomplete Phoenix application.
  Creating minimal endpoint to allow tests to run.

  Tracking: PLAT-IR-PVM-WEB - Fully implement this Phoenix application or remove it from the umbrella. [priority:low]
  """

  use Phoenix.Endpoint, otp_app: :prismatic_ir_pvm_web

  # Serve at "/" the static files from "priv/static" directory.
  plug(Plug.Static,
    at: "/",
    from: :prismatic_ir_pvm_web,
    gzip: false,
    only: ~w(assets fonts images favicon.ico robots.txt)
  )

  # Code reloading can be explicitly enabled under the
  # :code_reloader configuration of your endpoint.
  if code_reloading? do
    socket("/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket)
    plug(Phoenix.LiveReloader)
    plug(Phoenix.CodeReloader)
  end

  plug(Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"
  )

  plug(Plug.RequestId)
  plug(Plug.Telemetry, event_prefix: [:phoenix, :endpoint])

  plug(Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()
  )

  plug(Plug.MethodOverride)
  plug(Plug.Head)

  # Basic session configuration (minimal for tests)
  plug(Plug.Session,
    store: :cookie,
    key: "_prismatic_ir_pvm_web_key",
    signing_salt: "emergency_fix"
  )

  plug(PrismaticIrPvmWebWeb.Router)
end
