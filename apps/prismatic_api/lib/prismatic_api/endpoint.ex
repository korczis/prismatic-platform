defmodule PrismaticApi.Endpoint do
  use Phoenix.Endpoint, otp_app: :prismatic_api

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:prismatic_api, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library(),
    length: 10_000_000

  plug Plug.MethodOverride
  plug Plug.Head
  plug PrismaticApi.Router
end
