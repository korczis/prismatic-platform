defmodule PrismaticPerimeterWeb.OpenAPIJsonEncoder do
  @moduledoc """
  Custom JSON encoder for OpenAPI spec that ensures proper format for Swagger UI
  """

  @doc """
  Encodes the OpenAPI spec to JSON, rewriting schema references to the simple
  names Swagger UI expects (no `Elixir.` module prefixes).
  """
  @spec encode(OpenApiSpex.OpenApi.t() | map()) :: binary()
  def encode(spec) do
    spec
    |> OpenApiSpex.OpenApi.to_map()
    |> fix_schema_references()
    |> Jason.encode!()
  end

  # Fix schema references to use simple names instead of module paths
  defp fix_schema_references(spec_map) do
    spec_map
    |> fix_component_schemas()
    |> fix_paths_references()
  end

  defp fix_paths_references(spec_map) do
    paths = Map.get(spec_map, :paths, %{})

    fixed_paths =
      paths
      |> Map.new(fn {path, methods} ->
        fixed_methods =
          methods
          |> Map.new(fn {method, operation} ->
            fixed_operation = fix_operation_references(operation)
            {method, fixed_operation}
          end)

        {path, fixed_methods}
      end)

    Map.put(spec_map, :paths, fixed_paths)
  end

  defp fix_operation_references(operation) when is_map(operation) do
    operation
    |> fix_request_body_references()
    |> fix_responses_references()
    |> fix_parameters_references()
  end

  defp fix_operation_references(operation), do: operation

  defp fix_request_body_references(%{requestBody: body} = operation) when is_map(body) do
    fixed_body =
      body
      |> update_in([:content], &fix_content_schemas/1)

    Map.put(operation, :requestBody, fixed_body)
  end

  defp fix_request_body_references(operation), do: operation

  defp fix_responses_references(%{responses: responses} = operation) when is_map(responses) do
    fixed_responses =
      responses
      |> Map.new(fn {status, response} ->
        fixed_response =
          case response do
            %{content: content} = r ->
              Map.put(r, :content, fix_content_schemas(content))

            r ->
              r
          end

        {status, fixed_response}
      end)

    Map.put(operation, :responses, fixed_responses)
  end

  defp fix_responses_references(operation), do: operation

  defp fix_parameters_references(%{parameters: params} = operation) when is_list(params) do
    fixed_params =
      params
      |> Enum.map(fn param ->
        case param do
          %{schema: schema} = p ->
            Map.put(p, :schema, fix_schema_value(schema))

          p ->
            p
        end
      end)

    Map.put(operation, :parameters, fixed_params)
  end

  defp fix_parameters_references(operation), do: operation

  defp fix_content_schemas(content) when is_map(content) do
    content
    |> Map.new(fn {media_type, media_def} ->
      fixed_def =
        case media_def do
          %{schema: schema} ->
            Map.put(media_def, :schema, fix_schema_ref(schema))

          def ->
            def
        end

      {media_type, fixed_def}
    end)
  end

  defp fix_content_schemas(content), do: content

  defp fix_schema_ref(ref) when is_binary(ref) do
    # Convert module paths to proper $ref format
    case String.split(ref, ".") do
      ["Elixir" | parts] ->
        # Extract just the schema name
        schema_name = List.last(parts)
        %{"$ref" => "#/components/schemas/#{schema_name}"}

      _ ->
        # Already a proper reference or something else
        if String.starts_with?(ref, "#/") do
          %{"$ref" => ref}
        else
          %{"$ref" => "#/components/schemas/#{ref}"}
        end
    end
  end

  defp fix_schema_ref(ref), do: ref

  # Fix schema values that may have various types
  defp fix_schema_value(schema) when is_binary(schema) do
    fix_schema_ref(schema)
  end

  defp fix_schema_value(schema) when is_map(schema) do
    # Recursively fix nested schemas
    schema
    |> Map.new(fn
      {:properties, props} when is_map(props) ->
        fixed_props = Enum.map(props, fn {k, v} -> {k, fix_schema_value(v)} end) |> Map.new()
        {:properties, fixed_props}

      {:items, item} ->
        {:items, fix_schema_value(item)}

      {:additionalProperties, prop} ->
        {:additionalProperties, fix_schema_value(prop)}

      {:oneOf, schemas} when is_list(schemas) ->
        {:oneOf, Enum.map(schemas, &fix_schema_value/1)}

      {:anyOf, schemas} when is_list(schemas) ->
        {:anyOf, Enum.map(schemas, &fix_schema_value/1)}

      {:allOf, schemas} when is_list(schemas) ->
        {:allOf, Enum.map(schemas, &fix_schema_value/1)}

      {"$ref", ref} ->
        {"$ref", fix_ref_string(ref)}

      {k, v} ->
        {k, v}
    end)
  end

  defp fix_schema_value(value), do: value

  defp fix_ref_string(ref) when is_binary(ref) do
    case String.split(ref, ".") do
      ["Elixir" | parts] ->
        schema_name = List.last(parts)
        "#/components/schemas/#{schema_name}"

      _ ->
        if String.starts_with?(ref, "#/") do
          ref
        else
          "#/components/schemas/#{ref}"
        end
    end
  end

  defp fix_component_schemas(spec_map) do
    case get_in(spec_map, [:components, :schemas]) do
      nil ->
        spec_map

      schemas ->
        # Convert both keys AND values in the schema map
        fixed_schemas =
          schemas
          |> Map.new(fn {key, value} ->
            # Fix the key (convert module name to simple name)
            simple_key =
              case String.split(to_string(key), ".") do
                ["Elixir" | parts] -> List.last(parts)
                [single] -> single
                parts -> List.last(parts)
              end

            # Fix the value (actual schema definition)
            fixed_value = fix_component_schema_value(value)

            {simple_key, fixed_value}
          end)

        put_in(spec_map, [:components, :schemas], fixed_schemas)
    end
  end

  # Fix references within component schema values
  defp fix_component_schema_value(value) when is_binary(value) do
    # This is a reference to another schema module
    case String.split(value, ".") do
      ["Elixir" | parts] ->
        # We need to actually resolve this to the real schema
        # For now, return a placeholder schema
        %{
          "type" => "object",
          "description" => "Schema: #{List.last(parts)}"
        }

      _ ->
        value
    end
  end

  defp fix_component_schema_value(value) when is_map(value) do
    # Recursively fix any references within the schema
    fix_schema_value(value)
  end

  defp fix_component_schema_value(value), do: value
end
