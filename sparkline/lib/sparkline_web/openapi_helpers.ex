defmodule SparklineWeb.OpenApiHelpers do
  @moduledoc """
  Helper functions for OpenAPI schema references.

  This module provides utilities to properly reference OpenAPI schemas
  in controller operation definitions, ensuring Swagger UI compatibility.
  """

  @doc """
  Creates a proper OpenAPI schema reference.

  ## Examples

      iex> ref("UserRequest")
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/UserRequest"}
  """
  def ref(schema_name) when is_binary(schema_name) do
    %OpenApiSpex.Reference{"$ref": "#/components/schemas/#{schema_name}"}
  end

  @doc """
  Creates a proper OpenAPI schema reference from a module name.

  ## Examples

      iex> ref_from_module(MyApp.Schemas.UserRequest)
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/UserRequest"}
  """
  def ref_from_module(module) when is_atom(module) do
    schema_name = module
                  |> Module.split()
                  |> List.last()
    ref(schema_name)
  end

  @doc """
  Converts operation responses to use proper schema references.

  ## Examples

      iex> fix_responses(%{
      ...>   200 => {"Success", "application/json", MySchema},
      ...>   400 => {"Error", "application/json", ErrorSchema}
      ...> })
  """
  def fix_responses(responses) when is_map(responses) do
    Enum.into(responses, %{}, fn
      {status, {desc, content_type, module}} when is_atom(module) ->
        {status, {desc, content_type, ref_from_module(module)}}
      other ->
        other
    end)
  end

  @doc """
  Fixes a request body definition to use proper schema reference.

  ## Examples

      iex> fix_request_body({"Request data", "application/json", MySchema})
      {"Request data", "application/json", %OpenApiSpex.Reference{"$ref": "#/components/schemas/MySchema"}}
  """
  def fix_request_body({desc, content_type, module}) when is_atom(module) do
    {desc, content_type, ref_from_module(module)}
  end

  def fix_request_body(request_body), do: request_body
end