defmodule SparklineWeb.Plugs.SwaggerBasicAuth do
  @moduledoc """
  Basic authentication plug for Swagger UI protection.

  Only active when SWAGGER_UI_USER and SWAGGER_UI_PASS environment variables are set.
  This plug protects the Swagger UI interface while leaving the OpenAPI spec endpoint accessible.

  ## Configuration

  Set environment variables:
  - SWAGGER_UI_USER: Username for Swagger UI access
  - SWAGGER_UI_PASS: Password for Swagger UI access

  ## Usage

      # In router.ex, add to swagger UI pipeline only
      plug SparklineWeb.Plugs.SwaggerBasicAuth
  """

  import Plug.Conn

  @behaviour Plug

  @impl Plug
  def init(opts) do
    opts
  end

  @impl Plug
  def call(conn, _opts) do
    require Logger
    Logger.info("[SwaggerBasicAuth] Called for path: #{conn.request_path}")

    username = System.get_env("SWAGGER_UI_USER")
    password = System.get_env("SWAGGER_UI_PASS")

    Logger.info("[SwaggerBasicAuth] username=#{inspect(username)}, password_set=#{!!password}")

    # Only enable auth if both env vars are present
    if username && password && username != "" && password != "" do
      # Check if already authenticated via session (for LiveView WebSocket)
      # Session must be fetched by pipeline before this plug runs
      # Using swagger_admin_v2 to invalidate old sessions from SwaggerAuthInjector
      if get_session(conn, :swagger_admin_v2) do
        conn
      else
        # Try basic auth
        case Plug.BasicAuth.parse_basic_auth(conn) do
          {^username, ^password} ->
            # Store auth in session for LiveView WebSocket to use
            conn
            |> put_session(:swagger_admin_v2, true)
            |> configure_session(renew: true)

          _ ->
            # Request basic auth
            conn
            |> put_resp_header("www-authenticate", "Basic realm=\"Admin Area\"")
            |> send_resp(401, "Unauthorized")
            |> halt()
        end
      end
    else
      # No auth required if env vars not set
      conn
    end
  end
end
