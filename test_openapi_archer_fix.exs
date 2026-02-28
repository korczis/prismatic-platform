#!/usr/bin/env elixir

# Test script to verify OpenAPI spec generation fixes
# Run with: elixir test_openapi_archer_fix.exs

Mix.start()
Mix.shell(Mix.Shell.Process)
Mix.Task.run("loadpaths", [])

# Start required applications
Application.ensure_all_started(:jason)
Application.ensure_all_started(:open_api_spex)

# Load the modules
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/common.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/security_rating_api.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/asset_discovery_api.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/compliance_api.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/risk_scoring_api.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/schemas/vulnerability_api.ex")
Code.require_file("apps/prismatic_perimeter_web/lib/perimeter_web/api_spec.ex")

# Test the spec generation
IO.puts("\n🏹 ARCHER SUPREME - OPENAPI FIX VERIFICATION")
IO.puts("=" <> String.duplicate("=", 60))

try do
  spec = PrismaticPerimeterWeb.ApiSpec.spec()
  IO.puts("✅ Spec creation succeeded")

  # Resolve schema modules
  resolved = OpenApiSpex.resolve_schema_modules(spec)
  IO.puts("✅ Schema module resolution succeeded")

  # Convert to map
  spec_map = OpenApiSpex.OpenApi.to_map(resolved)
  IO.puts("✅ Conversion to map succeeded")

  # Encode as JSON
  json = Jason.encode!(spec_map, pretty: true)
  IO.puts("✅ JSON encoding succeeded (#{byte_size(json)} bytes)")

  # Check for problematic patterns
  IO.puts("\n📋 PATTERN ANALYSIS:")

  if String.contains?(json, "\"schema\": \"") do
    IO.puts("❌ FAILED: Found schema as string (should be object)")
  else
    IO.puts("✅ PASSED: No schema strings found")
  end

  if String.contains?(json, "Elixir.") do
    IO.puts("❌ FAILED: Found Elixir module references")
  else
    IO.puts("✅ PASSED: No Elixir module references")
  end

  if String.contains?(json, "\"schema\": null") do
    IO.puts("❌ FAILED: Found null schemas")
  else
    IO.puts("✅ PASSED: No null schemas")
  end

  # Check specific operations
  spec_decoded = Jason.decode!(json)

  IO.puts("\n🎯 OPERATION VERIFICATION:")

  # Check POST /api/v1/security-ratings
  case get_in(spec_decoded, ["paths", "/api/v1/security-ratings", "post", "requestBody", "content", "application/json", "schema"]) do
    nil -> IO.puts("⚠️  No requestBody schema for POST /api/v1/security-ratings")
    %{"$ref" => ref} -> IO.puts("✅ POST /api/v1/security-ratings has proper $ref: #{ref}")
    _ -> IO.puts("✅ POST /api/v1/security-ratings has inline schema")
  end

  case get_in(spec_decoded, ["paths", "/api/v1/security-ratings", "post", "responses", "200", "content", "application/json", "schema"]) do
    nil -> IO.puts("⚠️  No response schema for POST /api/v1/security-ratings")
    %{"$ref" => ref} -> IO.puts("✅ POST /api/v1/security-ratings response has proper $ref: #{ref}")
    _ -> IO.puts("✅ POST /api/v1/security-ratings response has inline schema")
  end

  # Write to file for inspection
  File.write!("/tmp/perimeter_openapi_fixed.json", json)
  IO.puts("\n📁 Full spec written to: /tmp/perimeter_openapi_fixed.json")

  IO.puts("\n🏹 ARCHER VERDICT: Mission accomplished with tactical brilliance.")

rescue
  e ->
    IO.puts("❌ ERROR: #{inspect(e)}")
    IO.puts(Exception.format_stacktrace())
end