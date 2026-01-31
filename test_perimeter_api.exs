#!/usr/bin/env elixir

# Test script for Perimeter API OpenAPI spec
Mix.install([
  {:open_api_spex, "~> 3.19"},
  {:jason, "~> 1.4"}
])

defmodule TestPerimeterAPI do
  def run do
    IO.puts("Testing Perimeter API OpenAPI Spec...")

    # Load the API spec module
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/api_spec.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/common.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/security_rating_api.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/asset_discovery_api.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/compliance_api.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/risk_scoring_api.ex")
    Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/vulnerability_api.ex")

    # Test the spec function
    case PrismaticPerimeterWeb.ApiSpec.spec() do
      %OpenApiSpex.OpenApi{} = spec ->
        IO.puts("✓ OpenAPI spec loaded successfully")
        IO.puts("  Title: #{spec.info.title}")
        IO.puts("  Version: #{spec.info.version}")
        IO.puts("  Components: #{Map.keys(spec.components.schemas) |> length()} schemas")

        # Validate the spec
        case Jason.encode(spec) do
          {:ok, json} ->
            IO.puts("✓ OpenAPI spec serializes to JSON successfully")
            IO.puts("  JSON size: #{byte_size(json)} bytes")
          {:error, reason} ->
            IO.puts("✗ Failed to serialize OpenAPI spec: #{inspect(reason)}")
        end

      other ->
        IO.puts("✗ Invalid OpenAPI spec returned: #{inspect(other)}")
    end
  end
end

TestPerimeterAPI.run()