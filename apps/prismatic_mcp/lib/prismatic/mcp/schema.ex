defmodule Prismatic.MCP.Schema do
  @moduledoc """
  JSON Schema validation for MCP protocol.

  Handles validation of tool inputs, requests, and responses according to MCP specifications.
  """

  require Logger

  @doc """
  Validates tool input against its schema.
  """
  @spec validate_tool_input(map(), map()) :: {:ok, map()} | {:error, String.t()}
  def validate_tool_input(tool, input) do
    case tool do
      %{inputSchema: %{"type" => "object", "properties" => properties}} ->
        validate_object(input, properties, tool.inputSchema["required"] || [])

      %{inputSchema: %{}} ->
        # No schema defined, accept any input
        {:ok, input}

      _ ->
        # Tool has no input schema
        {:ok, input}
    end
  end

  @doc """
  Validates a JSON-RPC request.
  """
  @spec validate_request(map()) :: {:ok, map()} | {:error, String.t()}
  def validate_request(request) do
    required_fields = ["jsonrpc", "method", "id"]

    with :ok <- validate_required_fields(request, required_fields),
         :ok <- validate_jsonrpc_version(request),
         :ok <- validate_method(request) do
      {:ok, request}
    end
  end

  @doc """
  Validates a JSON-RPC response.
  """
  @spec validate_response(map()) :: {:ok, map()} | {:error, String.t()}
  def validate_response(response) do
    cond do
      Map.has_key?(response, "result") and Map.has_key?(response, "error") ->
        {:error, "Response cannot have both result and error"}

      Map.has_key?(response, "result") ->
        validate_success_response(response)

      Map.has_key?(response, "error") ->
        validate_error_response(response)

      true ->
        {:error, "Response must have either result or error"}
    end
  end

  # Private functions

  defp validate_object(input, properties, required) do
    input = input || %{}

    # Check required fields
    missing = required -- Map.keys(input)

    if missing != [] do
      {:error, "Missing required fields: #{Enum.join(missing, ", ")}"}
    else
      # Validate each property
      Enum.reduce_while(properties, {:ok, input}, fn {key, schema}, {:ok, acc} ->
        case validate_property(Map.get(input, key), schema) do
          {:ok, value} ->
            {:cont, {:ok, Map.put(acc, key, value)}}

          {:error, reason} ->
            {:halt, {:error, "Invalid field '#{key}': #{reason}"}}
        end
      end)
    end
  end

  defp validate_property(nil, %{"required" => true}), do: {:error, "Required field is missing"}
  defp validate_property(nil, _schema), do: {:ok, nil}

  defp validate_property(value, %{"type" => type} = schema) do
    case validate_type(value, type) do
      :ok ->
        validate_constraints(value, schema)

      {:error, _} = error ->
        error
    end
  end

  defp validate_property(value, _schema), do: {:ok, value}

  defp validate_type(value, "string") when is_binary(value), do: :ok
  defp validate_type(value, "number") when is_number(value), do: :ok
  defp validate_type(value, "integer") when is_integer(value), do: :ok
  defp validate_type(value, "boolean") when is_boolean(value), do: :ok
  defp validate_type(value, "object") when is_map(value), do: :ok
  defp validate_type(value, "array") when is_list(value), do: :ok
  defp validate_type(value, "null") when is_nil(value), do: :ok

  defp validate_type(value, types) when is_list(types) do
    if Enum.any?(types, &match?(:ok, validate_type(value, &1))) do
      :ok
    else
      {:error, "Value does not match any of the allowed types: #{inspect(types)}"}
    end
  end

  defp validate_type(_value, type), do: {:error, "Expected type #{type}"}

  defp validate_constraints(value, schema) do
    cond do
      is_binary(value) and Map.has_key?(schema, "minLength") and
          String.length(value) < schema["minLength"] ->
        {:error, "String length must be at least #{schema["minLength"]}"}

      is_binary(value) and Map.has_key?(schema, "maxLength") and
          String.length(value) > schema["maxLength"] ->
        {:error, "String length must be at most #{schema["maxLength"]}"}

      is_number(value) and Map.has_key?(schema, "minimum") and value < schema["minimum"] ->
        {:error, "Value must be at least #{schema["minimum"]}"}

      is_number(value) and Map.has_key?(schema, "maximum") and value > schema["maximum"] ->
        {:error, "Value must be at most #{schema["maximum"]}"}

      is_list(value) and Map.has_key?(schema, "minItems") and length(value) < schema["minItems"] ->
        {:error, "Array must have at least #{schema["minItems"]} items"}

      is_list(value) and Map.has_key?(schema, "maxItems") and length(value) > schema["maxItems"] ->
        {:error, "Array must have at most #{schema["maxItems"]} items"}

      true ->
        {:ok, value}
    end
  end

  defp validate_required_fields(request, fields) do
    missing = fields -- Map.keys(request)

    if missing == [] do
      :ok
    else
      {:error, "Missing required fields: #{Enum.join(missing, ", ")}"}
    end
  end

  defp validate_jsonrpc_version(%{"jsonrpc" => "2.0"}), do: :ok
  defp validate_jsonrpc_version(_), do: {:error, "Invalid JSON-RPC version"}

  defp validate_method(%{"method" => method}) when is_binary(method), do: :ok
  defp validate_method(_), do: {:error, "Invalid method"}

  defp validate_success_response(response) do
    if Map.has_key?(response, "jsonrpc") and response["jsonrpc"] == "2.0" do
      {:ok, response}
    else
      {:error, "Invalid JSON-RPC version in response"}
    end
  end

  defp validate_error_response(response) do
    with {:ok, _} <- validate_success_response(response),
         true <- is_map(response["error"]),
         true <- is_integer(response["error"]["code"]),
         true <- is_binary(response["error"]["message"]) do
      {:ok, response}
    else
      _ -> {:error, "Invalid error response format"}
    end
  end
end
