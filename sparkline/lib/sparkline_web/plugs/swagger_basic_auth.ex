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

  @behaviour Plug

  @impl Plug
  def init(opts) do
    opts
  end

  @impl Plug
  def call(conn, _opts) do
    username = System.get_env("SWAGGER_UI_USER")
    password = System.get_env("SWAGGER_UI_PASS")

    # Only enable auth if both env vars are present
    if username && password && username != "" && password != "" do
      # Use Plug.BasicAuth's built-in functionality
      Plug.BasicAuth.basic_auth(conn,
        username: username,
        password: password,
        realm: "Swagger UI"
      )
    else
      # No auth required if env vars not set
      conn
    end
  end
end
