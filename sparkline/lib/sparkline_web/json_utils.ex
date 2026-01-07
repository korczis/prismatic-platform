defmodule SparklineWeb.JsonUtils do
  @moduledoc """
  Utilities for JSON response normalization.
  Ensures OpenApiSpex.Cast structs are properly unwrapped before JSON encoding.
  """

  @doc """
  Recursively unwraps OpenApiSpex.Cast structs from response data.

  OpenApiSpex may wrap validated values in Cast structs. These must be
  unwrapped before JSON encoding to prevent struct metadata from leaking
  into API responses.
  """
  def unwrap_openapi_cast(%OpenApiSpex.Cast{value: value}) do
    unwrap_openapi_cast(value)
  end

  def unwrap_openapi_cast(data) when is_map(data) and not is_struct(data) do
    Map.new(data, fn {k, v} -> {k, unwrap_openapi_cast(v)} end)
  end

  def unwrap_openapi_cast(data) when is_struct(data) do
    # Check if it's an OpenApiSpex struct and handle appropriately
    case Map.get(data, :__struct__) do
      OpenApiSpex.Cast ->
        unwrap_openapi_cast(Map.get(data, :value))

      OpenApiSpex.Cast.Error ->
        # Convert Cast.Error to a plain map with accessible fields
        %{
          message: data.reason || "Validation error",
          path: Enum.join(data.path || [], "."),
          value: inspect(data.value),
          type: data.type,
          format: data.format
        }

      _ ->
        # For other structs, convert to map and process
        data
        |> Map.from_struct()
        |> unwrap_openapi_cast()
    end
  end

  def unwrap_openapi_cast(data) when is_list(data) do
    Enum.map(data, &unwrap_openapi_cast/1)
  end

  def unwrap_openapi_cast(data), do: data

  @doc """
  Alias for unwrap_openapi_cast/1 for consistency with orchestrate directive.
  """
  def unwrap_openapi(data), do: unwrap_openapi_cast(data)

  @doc """
  Safe JSON encoding that unwraps Cast structs first.
  """
  def safe_json(conn, data) do
    unwrapped_data = unwrap_openapi_cast(data)
    Phoenix.Controller.json(conn, unwrapped_data)
  end

  @doc """
  Unwraps OpenApiSpex.Cast structs from JSON-decoded data for test validation.

  This function is specifically for test helpers that decode JSON responses
  and need to validate them against OpenAPI schemas. It ensures any nested
  Cast structs are properly unwrapped.
  """
  def unwrap_for_validation(data) do
    unwrap_openapi_cast(data)
  end
end
