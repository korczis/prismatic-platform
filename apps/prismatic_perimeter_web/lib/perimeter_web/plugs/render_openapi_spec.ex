defmodule PrismaticPerimeterWeb.Plugs.RenderOpenAPISpec do
  @moduledoc """
  Plug to render OpenAPI spec with assertion-based validation.

  This plug ensures the OpenAPI spec is properly generated without any
  Elixir module string references that would crash Swagger UI.

  Now serves as a validation layer rather than a fix layer - the spec
  should be correct at generation time.
  """

  @behaviour Plug

  import Plug.Conn

  alias PrismaticPerimeterWeb.ApiSpec

  require Logger

  @doc false
  @spec init(term()) :: term()
  def init(opts), do: opts

  @doc false
  @spec call(Plug.Conn.t(), term()) :: Plug.Conn.t()
  def call(conn, _opts) do
    # Build the spec and convert to map
    spec_map =
      ApiSpec.spec()
      |> OpenApiSpex.resolve_schema_modules()
      |> OpenApiSpex.OpenApi.to_map()

    # Convert to JSON
    json_string = Jason.encode!(spec_map, pretty: true)

    # Assert no Elixir module references (for development/test)
    if System.get_env("MIX_ENV") in ["dev", "test"] do
      assert_no_elixir_references(json_string)
    end

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, json_string)
    |> halt()
  end

  # Assert that there are no Elixir module string references in the spec
  defp assert_no_elixir_references(json_string) do
    if String.contains?(json_string, ~s["schema":"Elixir.]) or
         String.contains?(json_string, ~s["schema": "Elixir.]) do
      Logger.error("""
      OpenAPI spec contains Elixir module string references!
      This will cause Swagger UI to crash with 'toJS is not a function' errors.

      Fix: Ensure all schema references use explicit $ref objects:
      - Wrong: schema: MyModule
      - Right: schema: %Schema{"$ref": "#/components/schemas/MyModule"}
      """)

      # In dev/test, we want to fail fast
      raise "OpenAPI spec validation failed: Contains Elixir module string references"
    end
  end
end
