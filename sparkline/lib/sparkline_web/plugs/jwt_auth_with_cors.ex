defmodule SparklineWeb.Plugs.JwtAuthWithCORS do
  @moduledoc """
  JWT authentication wrapper that handles CORS preflight requests.

  This plug:
  - Skips authentication for OPTIONS requests (CORS preflight)
  - Applies JWT authentication for all other requests

  Usage in router:
    pipeline :jwt_auth do
      plug SparklineWeb.Plugs.JwtAuthWithCORS
    end
  """

  def init(opts), do: opts

  def call(%Plug.Conn{method: "OPTIONS"} = conn, _opts) do
    # Skip authentication for OPTIONS preflight requests
    # The CORS plug in the endpoint has already handled the response
    conn
  end

  def call(conn, _opts) do
    # For all other methods, apply JWT authentication pipeline
    SparklineWeb.Plugs.JwtAuth.call(conn, [])
  end
end
