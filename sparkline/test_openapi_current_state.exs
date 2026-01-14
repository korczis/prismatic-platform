#!/usr/bin/env elixir
# Test script to check current OpenAPI schema rendering and identify issues

Mix.install([
  {:open_api_spex, "~> 3.16"},
  {:jason, "~> 1.0"}
])

# Set the context
Application.put_env(:sparkline_web, :phoenix_swagger_json_library, Jason)

defmodule TestOpenApiSchema do
  def run do
    IO.puts("\n=== TESTING CURRENT OPENAPI SCHEMA ===\n")

    # Load existing OpenAPI JSON
    spec_path = "priv/static/openapi.json"

    case File.read(spec_path) do
      {:ok, json_content} ->
        case Jason.decode(json_content) do
          {:ok, spec} ->
            IO.puts("✅ Successfully loaded OpenAPI spec from #{spec_path}")
            analyze_sparkline_schema(spec)

          {:error, error} ->
            IO.puts("❌ Failed to parse JSON: #{inspect(error)}")
        end

      {:error, reason} ->
        IO.puts("❌ Failed to read file: #{reason}")
    end
  end

  defp analyze_sparkline_schema(spec) do
    IO.puts("\n=== ANALYZING SPARKLINE ANALYZE ENDPOINT ===\n")

    # Check the analyze endpoint
    analyze_endpoint = get_in(spec, ["paths", "/api/sparkline/v1/analyze", "post"])

    if analyze_endpoint do
      IO.puts("✅ Found /api/sparkline/v1/analyze POST endpoint")

      # Check requestBody
      request_body = analyze_endpoint["requestBody"]
      IO.puts("\nRequest Body Structure:")
      IO.inspect(request_body, pretty: true, limit: :infinity)

      # Check schema reference
      schema_ref = get_in(request_body, ["content", "application/json", "schema", "$ref"])
      IO.puts("\nSchema Reference: #{inspect(schema_ref)}")

      if schema_ref == "#/components/schemas/SparklineAnalyzeRequest" do
        # Get the schema
        analyze_schema = get_in(spec, ["components", "schemas", "SparklineAnalyzeRequest"])

        IO.puts("\n=== SPARKLINEANALYZEREQUEST SCHEMA ===")

        # Check current structure
        IO.puts("\nCurrent Properties:")
        properties = analyze_schema["properties"] || %{}

        Enum.each(properties, fn {name, prop} ->
          type = prop["type"]
          required = name in (analyze_schema["required"] || [])
          IO.puts("  - #{name}: #{type}#{if required, do: " (required)", else: ""}")
        end)

        # Check for oneOf
        if analyze_schema["oneOf"] do
          IO.puts("\n⚠️  Found oneOf in schema - this may cause SwaggerUI rendering issues!")
          IO.puts("oneOf schemas count: #{length(analyze_schema["oneOf"])}")
        end

        # Check for image fields
        has_image_url = Map.has_key?(properties, "image_url")
        has_image_base64 = Map.has_key?(properties, "image_base64")

        IO.puts("\n=== IMAGE SUPPORT STATUS ===")
        IO.puts("  image_url field: #{if has_image_url, do: "✅ Present", else: "❌ Missing"}")

        IO.puts(
          "  image_base64 field: #{if has_image_base64, do: "✅ Present", else: "❌ Missing"}"
        )

        # Check examples
        if request_body["content"]["application/json"]["examples"] do
          IO.puts("\n✅ Request examples are defined")
          examples = request_body["content"]["application/json"]["examples"]
          IO.puts("Example keys: #{inspect(Map.keys(examples))}")
        else
          IO.puts("\n⚠️  No request examples defined")
        end

        # Check if schema has example
        if analyze_schema["example"] do
          IO.puts("\n✅ Schema has default example")
          IO.inspect(analyze_schema["example"], pretty: true)
        end

        IO.puts("\n=== RECOMMENDATIONS ===")

        if not has_image_url do
          IO.puts("""

          1. Add image_url field to properties:
             - Type: string
             - Pattern: ^https://.*
             - Description: URL of image to analyze
          """)
        end

        if analyze_schema["oneOf"] do
          IO.puts("""

          2. Remove oneOf structure and use simpler schema:
             - Make all fields optional except for validation
             - Document XOR relationship in descriptions
             - Use controller-side validation
          """)
        end

        if not request_body["content"]["application/json"]["examples"] do
          IO.puts("""

          3. Add example configurations for SwaggerUI:
             - text_only: content only
             - image_only_url: image_url only
             - combined_text_and_image_url: both content and image_url
          """)
        end
      end
    else
      IO.puts("❌ Could not find /api/sparkline/v1/analyze endpoint")
    end
  end
end

TestOpenApiSchema.run()
