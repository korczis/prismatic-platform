defmodule AppAiDriftWeb.OpenApiController do
  @moduledoc """
  Controller for serving OpenAPI specifications with schema reference fixes.

  Replaces OpenApiSpex.Plug.RenderSpec to fix Elixir module name issues in JSON schema references.
  """

  use Phoenix.Controller, formats: [:json]

  @doc """
  Serves OpenAPI specification with post-processing to fix schema references.

  Fixes issues where Elixir module names appear as strings instead of $ref objects.
  """
  def spec(conn, _params) do
    # Get the raw OpenAPI spec
    spec = AppAiDriftWeb.ApiSpec.spec()

    # Convert to JSON map and post-process
    json_map =
      spec
      |> Jason.encode!()
      |> Jason.decode!()
      |> fix_elixir_schema_references()

    json(conn, json_map)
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
