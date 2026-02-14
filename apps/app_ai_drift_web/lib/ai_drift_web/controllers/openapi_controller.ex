defmodule AppAiDriftWeb.OpenApiController do
  @moduledoc """
  Controller for serving OpenAPI specifications with schema reference fixes.

  Replaces OpenApiSpex.Plug.RenderSpec to fix Elixir module name issues in JSON schema references.
  """

  use Phoenix.Controller, formats: [:json]

  @doc """
  Serves OpenAPI specification with runtime generation from router.
  """
  def spec(conn, _params) do
    # Get the raw OpenAPI spec (runtime generation)
    spec = AppAiDriftWeb.ApiSpec.spec()

    # Convert to JSON map
    json_map =
      spec
      |> Jason.encode!()
      |> Jason.decode!()

    # Fix Elixir module strings to proper $refs
    fixed_json = fix_elixir_schema_references(json_map)

    json(conn, fixed_json)
  end

  @doc """
  Post-processes the OpenAPI JSON to convert Elixir module strings to $ref objects.

  Recursively walks the JSON structure and replaces any string value that matches
  the pattern /^Elixir\.AppAiDriftWeb\.Schemas\./ with a proper $ref object.
  """
  def fix_elixir_schema_references(data) when is_map(data) do
    Enum.reduce(data, %{}, fn {key, value}, acc ->
      Map.put(acc, key, fix_elixir_schema_references(value))
    end)
  end

  def fix_elixir_schema_references(data) when is_list(data) do
    Enum.map(data, &fix_elixir_schema_references/1)
  end

  def fix_elixir_schema_references(data) when is_binary(data) do
    if String.starts_with?(data, "Elixir.AppAiDriftWeb.Schemas.") do
      # Extract the last module segment as the schema name
      schema_name =
        data
        |> String.split(".")
        |> List.last()

      # Return $ref object
      %{"$ref" => "#/components/schemas/#{schema_name}"}
    else
      data
    end
  end

  def fix_elixir_schema_references(data), do: data
end
