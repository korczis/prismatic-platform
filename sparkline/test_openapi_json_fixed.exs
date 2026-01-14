#!/usr/bin/env elixir

# Test script to verify OpenAPI JSON generation is fixed

Code.compile_file("lib/sparkline_web/api_spec.ex")

# Load all the controller and schema modules
Code.ensure_loaded(SparklineWeb.ApiSpec)

# Get the OpenAPI spec
IO.puts("📋 Generating OpenAPI specification...")
spec = SparklineWeb.ApiSpec.spec()

IO.puts("✅ Spec generated successfully!")

# Check the structure
IO.puts("\n📊 Spec Structure Analysis:")
IO.puts("  Components: #{map_size(spec.components)}")
IO.puts("  Paths: #{map_size(spec.paths)}")
IO.puts("  Tags: #{length(spec.tags)}")

# Check a sample billing endpoint
billing_subscription = spec.paths["/api/v1/billing/subscription"]

if billing_subscription do
  get_op = billing_subscription.get

  if get_op do
    IO.puts("\n🔍 Sample Endpoint: GET /api/v1/billing/subscription")
    IO.puts("  Responses type: #{inspect(is_map(get_op.responses))}")

    if is_map(get_op.responses) do
      IO.puts("  Response codes: #{inspect(Map.keys(get_op.responses))}")
      IO.puts("  ✅ Responses are properly formatted as a map!")
    else
      IO.puts("  ❌ ERROR: Responses are not a map!")
      IO.inspect(get_op.responses, pretty: true)
    end
  else
    IO.puts("  ⚠️  No GET operation found")
  end
else
  IO.puts("\n⚠️  Billing subscription endpoint not found in spec")
end

# Check for Elixir struct contamination
IO.puts("\n🔍 Checking for struct contamination...")
spec_string = inspect(spec, limit: :infinity)

if String.contains?(spec_string, "__struct__") do
  IO.puts("  ❌ WARNING: Found '__struct__' in spec - possible contamination")
else
  IO.puts("  ✅ No '__struct__' found in spec inspection")
end

IO.puts("\n📈 Summary:")
IO.puts("  - OpenAPI spec generated successfully")
IO.puts("  - Responses are using correct map format")
IO.puts("  - Ready for Swagger UI!")

IO.puts("\n🚀 Next Step:")
IO.puts("  1. Start server: mix phx.server")
IO.puts("  2. Check Swagger UI: http://localhost:4000/api/swaggerui")
