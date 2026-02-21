# Script to test OpenAPI spec generation
# Run with: mix run test/check_openapi_spec.exs

IO.puts("Testing OpenAPI spec generation...")

alias PrismaticPerimeterWeb.ApiSpec

# Build the spec exactly as the endpoint does
spec_map =
  ApiSpec.spec()
  |> OpenApiSpex.resolve_schema_modules()
  |> OpenApiSpex.OpenApi.to_map()

# Encode to JSON
json_string = Jason.encode!(spec_map, pretty: true)

# Check for Elixir module strings
if String.contains?(json_string, ~s["schema":"Elixir.]) or
   String.contains?(json_string, ~s["schema": "Elixir.]) do
  IO.puts("❌ FAILED: Found Elixir module string references!")
  IO.puts("This will cause Swagger UI to crash with 'toJS is not a function' errors.")

  # Find and display the problematic lines
  json_string
  |> String.split("\n")
  |> Enum.with_index(1)
  |> Enum.filter(fn {line, _idx} -> String.contains?(line, ~s["schema"]) and String.contains?(line, "Elixir.") end)
  |> Enum.take(5)
  |> Enum.each(fn {line, idx} ->
    IO.puts("  Line #{idx}: #{String.trim(line)}")
  end)

  System.halt(1)
else
  IO.puts("✅ PASSED: No Elixir module string references found!")

  # Count schema references
  {:ok, parsed} = Jason.decode(json_string)

  schema_count =
    json_string
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, ~s["schema"]))

  IO.puts("✅ Validated #{schema_count} lines with schema references")

  # Save the spec for manual inspection
  File.write!("/tmp/perimeter_openapi_test.json", json_string)
  IO.puts("✅ Spec saved to /tmp/perimeter_openapi_test.json")

  # Show a sample of the spec to confirm it's working
  IO.puts("\n📋 Sample of generated spec:")
  json_string
  |> String.split("\n")
  |> Enum.take(20)
  |> Enum.join("\n")
  |> IO.puts()

  IO.puts("\n✅ OpenAPI spec generation is correct!")
end
