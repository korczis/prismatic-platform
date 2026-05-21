# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticApi.Endpoint do
  @moduledoc false
  use Phoenix.Endpoint, otp_app: :prismatic_api

  # HOTEL SQUAD: Development server optimizations for API endpoint
  if code_reloading? do
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :prismatic_api
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:prismatic_api, :endpoint]

  # SECURITY (P1): Add baseline security response headers (HSTS, nosniff,
  # frame-deny, referrer-policy, CORP). See module docs for rationale.
  plug PrismaticApiWeb.Plugs.SecurityHeaders

  plug Plug.Parsers,
    parsers: [:urlencoded, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library(),
    length: 10_000_000,
    read_timeout: 30_000,
    read_length: 8_000_000

  plug Plug.MethodOverride
  plug Plug.Head
  plug PrismaticApi.Router
end
