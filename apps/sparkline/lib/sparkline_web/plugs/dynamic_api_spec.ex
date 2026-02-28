defmodule SparklineWeb.Plugs.DynamicApiSpec do
  @moduledoc """
  Dynamic OpenAPI spec plug that generates server URLs based on request context.

  This plug intercepts OpenAPI spec requests and dynamically adjusts the server
  URLs based on the incoming request domain, ensuring proper operation when
  accessed via custom domains like api.viral.expert.
  """

  import Plug.Conn
  alias SparklineWeb.ApiServer

  def init(opts), do: opts

  def call(conn, _opts) do
    # Get the base spec
    spec = SparklineWeb.ApiSpec.spec()

    # Generate dynamic servers based on the request
    servers = ApiServer.generate_servers(conn)

    # Update the spec with dynamic servers
    updated_spec = %{spec | servers: servers}

    # Store the updated spec in conn for OpenApiSpex to use
    conn
    |> put_private(:open_api_spex_spec, updated_spec)
    |> put_private(:dynamic_spec_applied, true)
  end
end
