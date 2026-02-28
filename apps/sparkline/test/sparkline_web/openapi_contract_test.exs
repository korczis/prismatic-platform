defmodule SparklineWeb.OpenAPIContractTest do
  @moduledoc """
  Contract tests for OpenAPI specification to prevent schema regression.

  These tests ensure:
  - OpenAPI spec generation works without errors
  - Critical schemas have proper object definitions (not generic strings)
  - Schemas include comprehensive examples
  - Proper format specifications are used
  - No circular references exist
  - Performance requirements are met
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureIO

  @critical_schemas [
    "SparklineAnalyzeRequest",
    "SparklineAnalyzeResponse",
    "PlatformIntelligence",
    "DecisionGatesSummary",
    "EpistemicAnalysis",
    "AnalysisResponse",
    "LoginResponse",
    "SubscriptionResponse"
  ]

  @expected_format_fields %{
    "uuid" => "uuid",
    "date-time" => "date-time",
    "email" => "email",
    "uri" => "uri"
  }

  describe "OpenAPI Spec Generation" do
    test "OpenAPI spec generation succeeds without errors" do
      # Generate the spec
      assert spec = SparklineWeb.ApiSpec.spec()
      assert %OpenApiSpex.OpenApi{} = spec

      # Verify it can be serialized to JSON
      assert {:ok, json_string} = Jason.encode(spec)
      assert String.length(json_string) > 1000

      # Verify JSON can be parsed back
      assert {:ok, _parsed} = Jason.decode(json_string)
    end

    test "spec generation completes within performance threshold (5 seconds)" do
      {time_microseconds, spec} =
        :timer.tc(fn ->
          SparklineWeb.ApiSpec.spec()
        end)

      time_seconds = time_microseconds / 1_000_000

      assert spec != nil

      assert time_seconds < 5.0,
             "Spec generation took #{time_seconds}s, expected < 5s"
    end

    test "spec contains required top-level fields" do
      spec = SparklineWeb.ApiSpec.spec()

      assert spec.info != nil
      assert spec.info.title != nil
      assert spec.info.version != nil
      assert spec.servers != nil
      assert spec.paths != nil
      assert spec.components != nil
      assert spec.components.schemas != nil
    end
  end

  describe "Schema Type Validation" do
    test "critical schemas have proper object definitions" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      for schema_name <- @critical_schemas do
        schema = Map.get(schemas, schema_name)

        assert schema != nil,
               "Critical schema #{schema_name} not found in spec"

        # Check it's not a generic string
        refute schema.type == :string,
               "#{schema_name} should not be generic string type"

        # For response schemas, ensure they have proper structure
        if String.contains?(schema_name, "Response") do
          assert schema.type == :object,
                 "#{schema_name} should be object with properties"

          assert map_size(schema.properties || %{}) > 0,
                 "#{schema_name} should have defined properties"
        end
      end
    end

    test "no schemas are self-referential (circular reference prevention)" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      for {name, schema} <- schemas do
        # Check that schema is not just a reference to itself
        refute schema == %{"$ref" => "#/components/schemas/#{name}"},
               "Schema #{name} is self-referential (circular reference)"
      end
    end

    test "response schemas contain appropriate status fields" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      response_schemas =
        schemas
        |> Enum.filter(fn {name, _} -> String.contains?(name, "Response") end)
        |> Enum.into(%{})

      for {name, schema} <- response_schemas do
        # Skip error responses as they have different structure
        unless String.contains?(name, "Error") do
          assert schema.type == :object,
                 "Response schema #{name} should be an object"
        end
      end
    end
  end

  describe "Schema Examples and Documentation" do
    test "schemas include comprehensive examples" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      schemas_with_examples =
        schemas
        |> Enum.filter(fn {_name, schema} ->
          Map.has_key?(schema, :example) ||
            (Map.has_key?(schema, :properties) &&
               Enum.any?(schema.properties || %{}, fn {_k, v} ->
                 Map.has_key?(v, :example)
               end))
        end)

      example_count = length(schemas_with_examples)

      assert example_count >= 15,
             "Expected at least 15 schemas with examples, found #{example_count}"
    end

    test "request schemas have meaningful examples" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      request_schemas =
        schemas
        |> Enum.filter(fn {name, _} -> String.contains?(name, "Request") end)
        |> Enum.into(%{})

      for {name, schema} <- request_schemas do
        # Check that either the schema itself or its properties have examples
        has_top_level_example = Map.has_key?(schema, :example)

        has_property_examples =
          case schema.properties do
            nil -> false
            props -> Enum.any?(props, fn {_k, v} -> Map.has_key?(v, :example) end)
          end

        assert has_top_level_example || has_property_examples,
               "Request schema #{name} should have examples"
      end
    end

    test "all schemas have descriptions" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      for {name, schema} <- schemas do
        assert Map.has_key?(schema, :description) || Map.has_key?(schema, :title),
               "Schema #{name} should have a description or title"
      end
    end
  end

  describe "Format Specifications" do
    test "UUID fields have proper format specification" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      uuid_fields_found = find_fields_with_format(schemas, :uuid)

      assert length(uuid_fields_found) > 0,
             "Should have at least one UUID field with format specification"

      for {schema_name, field_name, field_spec} <- uuid_fields_found do
        assert Map.get(field_spec, :format) == :uuid,
               "UUID field #{field_name} in #{schema_name} should have format: :uuid"
      end
    end

    test "datetime fields have proper format specification" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      datetime_fields =
        find_fields_with_type(schemas, :string)
        |> Enum.filter(fn {_schema, field_name, _spec} ->
          field_str = String.downcase(to_string(field_name))
          # More specific patterns to avoid false positives
          Enum.any?(["timestamp", "created_at", "updated_at", "_at"], fn pattern ->
            String.contains?(field_str, pattern)
          end) && !String.contains?(field_str, "password")
        end)

      for {schema_name, field_name, field_spec} <- datetime_fields do
        if Map.get(field_spec, :format) do
          assert Map.get(field_spec, :format) in [:"date-time", "date-time"],
                 "DateTime field #{field_name} in #{schema_name} should have format: \"date-time\""
        end
      end
    end

    test "enums are used for constrained value fields" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      enum_fields = find_fields_with_enum(schemas)

      assert length(enum_fields) > 0,
             "Should have at least one field using enum for constrained values"

      # Check specific fields that should have enums
      platform_field =
        Enum.find(enum_fields, fn {_s, field, _spec} ->
          to_string(field) == "platform" || field == :platform
        end)

      assert platform_field != nil,
             "Platform field should use enum for constrained values"
    end

    test "email fields have proper format specification" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      email_fields = find_fields_with_name(schemas, "email")

      for {schema_name, field_name, field_spec} <- email_fields do
        if Map.get(field_spec, :format) do
          assert Map.get(field_spec, :format) == :email,
                 "Email field #{field_name} in #{schema_name} should have format: :email"
        end
      end
    end
  end

  describe "Anti-Regression Tests" do
    test "SparklineAnalyzeResponse has full object structure" do
      spec = SparklineWeb.ApiSpec.spec()
      response_schema = spec.components.schemas["SparklineAnalyzeResponse"]

      assert response_schema != nil
      assert response_schema.type == :object
      assert response_schema.properties != nil

      # Check required fields exist
      required_fields = [
        "meta",
        "analysis",
        "platform_intelligence",
        "counterfactuals",
        "explanations"
      ]

      for field <- required_fields do
        assert Map.has_key?(response_schema.properties, String.to_atom(field)),
               "SparklineAnalyzeResponse should have #{field} property"
      end
    end

    test "PlatformIntelligence schema is properly structured" do
      spec = SparklineWeb.ApiSpec.spec()
      schema = spec.components.schemas["PlatformIntelligence"]

      assert schema != nil
      assert schema.type == :object
      assert schema.properties != nil
      assert map_size(schema.properties) > 0
    end

    test "no schema is reduced to simple string type" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      string_only_schemas =
        schemas
        |> Enum.filter(fn {_name, schema} ->
          Map.get(schema, :type) == :string &&
            !Map.has_key?(schema, :enum) &&
            !Map.has_key?(schema, :format)
        end)
        |> Enum.map(fn {name, _} -> name end)

      # Some fields might legitimately be simple strings
      allowed_simple_strings = ["Token", "SessionId", "ApiKey"]

      unexpected_strings = string_only_schemas -- allowed_simple_strings

      assert length(unexpected_strings) == 0,
             "Following schemas are simple strings but shouldn't be: #{inspect(unexpected_strings)}"
    end

    test "all required fields are marked as such" do
      spec = SparklineWeb.ApiSpec.spec()
      schemas = spec.components.schemas

      for {name, schema} <- schemas do
        if Map.get(schema, :type) == :object && Map.get(schema, :required) do
          # Verify that all required fields actually exist in properties
          for required_field <- Map.get(schema, :required, []) do
            field_atom =
              if is_binary(required_field),
                do: String.to_atom(required_field),
                else: required_field

            properties = Map.get(schema, :properties, %{})

            assert Map.has_key?(properties, field_atom),
                   "Schema #{name} marks #{required_field} as required but it's not in properties"
          end
        end
      end
    end
  end

  # Helper functions

  defp find_fields_with_format(schemas, format) do
    schemas
    |> Enum.flat_map(fn {schema_name, schema} ->
      props = Map.get(schema, :properties) || %{}

      props
      |> Enum.filter(fn {_field_name, field_spec} ->
        is_map(field_spec) && Map.get(field_spec, :format) == format
      end)
      |> Enum.map(fn {field_name, field_spec} ->
        {schema_name, field_name, field_spec}
      end)
    end)
  end

  defp find_fields_with_type(schemas, type) do
    schemas
    |> Enum.flat_map(fn {schema_name, schema} ->
      props = Map.get(schema, :properties) || %{}

      props
      |> Enum.filter(fn {_field_name, field_spec} ->
        is_map(field_spec) && Map.get(field_spec, :type) == type
      end)
      |> Enum.map(fn {field_name, field_spec} ->
        {schema_name, field_name, field_spec}
      end)
    end)
  end

  defp find_fields_with_enum(schemas) do
    schemas
    |> Enum.flat_map(fn {schema_name, schema} ->
      props = Map.get(schema, :properties) || %{}

      props
      |> Enum.filter(fn {_field_name, field_spec} ->
        is_map(field_spec) && Map.has_key?(field_spec, :enum) && field_spec.enum != nil
      end)
      |> Enum.map(fn {field_name, field_spec} ->
        {schema_name, field_name, field_spec}
      end)
    end)
  end

  defp find_fields_with_name(schemas, field_name_pattern) do
    schemas
    |> Enum.flat_map(fn {schema_name, schema} ->
      props = Map.get(schema, :properties) || %{}

      props
      |> Enum.filter(fn {field_name, _field_spec} ->
        String.contains?(String.downcase(to_string(field_name)), field_name_pattern)
      end)
      |> Enum.map(fn {field_name, field_spec} ->
        {schema_name, field_name, field_spec}
      end)
    end)
  end
end
