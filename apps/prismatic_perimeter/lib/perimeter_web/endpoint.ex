defmodule PerimeterWeb.Endpoint do
  @moduledoc """
  Phoenix Endpoint for Prismatic Perimeter standalone web server.

  Serves Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Endpoint, otp_app: :prismatic_perimeter

  # Session configuration for Swagger UI
  @session_options [
    store: :cookie,
    key: "_perimeter_key",
    signing_salt: "PERIMETER_SALT",
    same_site: "Lax"
  ]

  # Serve static files for Swagger UI
  plug Plug.Static,
    at: "/",
    from: :prismatic_perimeter,
    gzip: false,
    only: []

  # Code reloading for development
  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Parse request body
  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug PerimeterWeb.Router

  @doc """
  Callback invoked for dynamically configuring the endpoint.
  """
  def init(_key, config) do
    {:ok, config}
  end
end
