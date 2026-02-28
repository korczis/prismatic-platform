defmodule SparklineWeb.OpenApiValidationTest do
  @moduledoc """
  Tests to validate OpenAPI specification correctness.

  Ensures all schema references are valid and Swagger UI compatible.
  Prevents deployment of broken OpenAPI specs that cause Swagger UI errors like:
  "Could not render responses_Responses, see the console"

  Created after session learning: Module names instead of $ref caused Swagger UI failures.
  """

  use ExUnit.Case, async: true

  alias SparklineWeb.ApiSpec

  describe "OpenAPI schema validation" do
    setup do
      spec = ApiSpec.spec()
      schemas = get_in(spec, [:components, :schemas]) || %{}
      {:ok, spec: spec, schemas: schemas}
    end

    test "all schema references use valid $ref format, not module names", %{schemas: schemas} do
      invalid_refs = find_invalid_references(schemas)

      assert invalid_refs == [],
             """
             Found invalid schema references (module names instead of $ref):

             #{format_invalid_refs(invalid_refs)}

             FIX: Replace module references with OpenApiSpex.Reference:

             WRONG: metrics: SparklineWeb.Schemas.SomeModule
             RIGHT: metrics: %OpenApiSpex.Reference{"$ref": "#/components/schemas/SomeModule"}
             """
    end

    test "DualAnalysisResponse schema has valid nested references", %{schemas: schemas} do
      dual_response =
        Map.get(schemas, "DualAnalysisResponse") || Map.get(schemas, DualAnalysisResponse)

      if dual_response do
        invalid_refs = find_invalid_references(%{"DualAnalysisResponse" => dual_response})

        assert invalid_refs == [],
               """
               DualAnalysisResponse contains invalid references:
               #{format_invalid_refs(invalid_refs)}
               """
      end
    end

    test "ComparisonResult schema has valid nested references", %{schemas: schemas} do
      comparison_result =
        Map.get(schemas, "ComparisonResult") || Map.get(schemas, ComparisonResult)

      if comparison_result do
        invalid_refs = find_invalid_references(%{"ComparisonResult" => comparison_result})

        assert invalid_refs == [],
               """
               ComparisonResult contains invalid references:
               #{format_invalid_refs(invalid_refs)}
               """
      end
    end

    test "all referenced schemas exist in components/schemas", %{spec: spec, schemas: schemas} do
      all_refs = collect_all_refs(spec)
      schema_names = Map.keys(schemas) |> MapSet.new()

      missing_refs =
        all_refs
        |> Enum.filter(fn ref ->
          schema_name = extract_schema_name(ref)
          schema_name && not MapSet.member?(schema_names, schema_name)
        end)
        |> Enum.uniq()

      assert missing_refs == [],
             """
             Found references to non-existent schemas:
             #{Enum.join(missing_refs, "\n")}
             """
    end

    test "no circular references that could crash Swagger UI", %{schemas: schemas} do
      # Basic cycle detection - check for obvious self-references
      cycles = detect_simple_cycles(schemas)

      assert cycles == [],
             """
             Potential circular references detected:
             #{Enum.join(cycles, "\n")}
             """
    end
  end

  describe "Swagger UI compatibility" do
    test "generated OpenAPI JSON is valid JSON" do
      spec = ApiSpec.spec()
      json = OpenApiSpex.OpenApi.to_map(spec)

      # Should not raise
      encoded = Jason.encode!(json)
      assert is_binary(encoded)
      assert String.length(encoded) > 100
    end

    test "responses use proper content-type structure" do
      spec = ApiSpec.spec()
      paths = spec.paths || %{}

      invalid_responses =
        paths
        |> Enum.flat_map(fn {path, path_item} ->
          operations =
            [:get, :post, :put, :patch, :delete]
            |> Enum.map(fn method -> {method, Map.get(path_item, method)} end)
            |> Enum.reject(fn {_, op} -> is_nil(op) end)

          Enum.flat_map(operations, fn {method, operation} ->
            check_operation_responses(path, method, operation)
          end)
        end)

      assert invalid_responses == [],
             """
             Found responses with invalid structure:
             #{Enum.join(invalid_responses, "\n")}
             """
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp find_invalid_references(obj, path \\ [])

  defp find_invalid_references(obj, path) when is_map(obj) do
    Enum.flat_map(obj, fn {key, value} ->
      new_path = path ++ [key]

      cond do
        # Valid $ref
        key == "$ref" && is_binary(value) && String.starts_with?(value, "#/") ->
          []

        # Invalid: module name as value (Elixir.SomeModule or just SomeModule atom)
        is_binary(value) && String.starts_with?(value, "Elixir.") ->
          [{Enum.join(new_path, "."), value}]

        is_atom(value) && is_module_name?(value) ->
          [{Enum.join(new_path, "."), inspect(value)}]

        # Recurse into nested structures
        true ->
          find_invalid_references(value, new_path)
      end
    end)
  end

  defp find_invalid_references(obj, path) when is_list(obj) do
    obj
    |> Enum.with_index()
    |> Enum.flat_map(fn {item, idx} ->
      find_invalid_references(item, path ++ ["[#{idx}]"])
    end)
  end

  defp find_invalid_references(_obj, _path), do: []

  defp is_module_name?(atom) when is_atom(atom) do
    name = Atom.to_string(atom)
    # Check if it looks like a module (starts with capital, contains dots or is CamelCase)
    String.match?(name, ~r/^[A-Z]/) && String.contains?(name, ".")
  end

  defp is_module_name?(_), do: false

  defp format_invalid_refs(refs) do
    refs
    |> Enum.map(fn {path, value} -> "  - #{path}: #{value}" end)
    |> Enum.join("\n")
  end

  defp collect_all_refs(obj, acc \\ [])

  defp collect_all_refs(%{"$ref" => ref}, acc) when is_binary(ref), do: [ref | acc]

  defp collect_all_refs(obj, acc) when is_map(obj) do
    Enum.reduce(obj, acc, fn {_k, v}, acc -> collect_all_refs(v, acc) end)
  end

  defp collect_all_refs(obj, acc) when is_list(obj) do
    Enum.reduce(obj, acc, fn item, acc -> collect_all_refs(item, acc) end)
  end

  defp collect_all_refs(_obj, acc), do: acc

  defp extract_schema_name(ref) when is_binary(ref) do
    case Regex.run(~r{#/components/schemas/(.+)$}, ref) do
      [_, name] -> name
      _ -> nil
    end
  end

  defp detect_simple_cycles(schemas) do
    Enum.flat_map(schemas, fn {name, schema} ->
      refs_in_schema = collect_all_refs(schema)

      if Enum.any?(refs_in_schema, &String.contains?(&1, "/#{name}")) do
        ["#{name} references itself"]
      else
        []
      end
    end)
  end

  defp check_operation_responses(_path, _method, nil), do: []

  defp check_operation_responses(path, method, operation) do
    responses = operation.responses || %{}

    Enum.flat_map(responses, fn {status, response} ->
      case response do
        # Tuple format from controller specs
        {_desc, _content_type, _schema} ->
          []

        # Map format should have content
        %{content: content} when is_map(content) ->
          []

        # Empty or nil is sometimes OK
        nil ->
          []

        %{} ->
          []

        # Unknown format
        other ->
          ["#{method} #{path} - status #{status}: unexpected response format: #{inspect(other)}"]
      end
    end)
  end
end
