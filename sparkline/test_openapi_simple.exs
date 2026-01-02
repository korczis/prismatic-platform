#!/usr/bin/env elixir

# Simple test to check OpenApiSpex response format

# Test data showing the difference between formats
IO.puts("🔍 Analyzing OpenApiSpex Response Format Issue\n")

# INCORRECT format (keyword list) - what's currently in billing_controller.ex
incorrect_format = [
  ok: {"Subscription details", "application/json",
       %{ref: "#/components/schemas/SubscriptionResponse"}},
  not_found: {"No subscription found", "application/json",
             %{ref: "#/components/schemas/ErrorResponse"}},
  unauthorized: {"Not authenticated", "application/json",
                %{ref: "#/components/schemas/ErrorResponse"}}
]

# CORRECT format (map with status codes) - what OpenApiSpex expects
correct_format = %{
  200 => {"Subscription details", "application/json",
          %{ref: "#/components/schemas/SubscriptionResponse"}},
  404 => {"No subscription found", "application/json",
          %{ref: "#/components/schemas/ErrorResponse"}},
  401 => {"Not authenticated", "application/json",
          %{ref: "#/components/schemas/ErrorResponse"}}
}

IO.puts("❌ INCORRECT Format (keyword list):")
IO.inspect(incorrect_format, pretty: true, limit: :infinity)

IO.puts("\n✅ CORRECT Format (status code map):")
IO.inspect(correct_format, pretty: true, limit: :infinity)

IO.puts("\n📊 Analysis Results:")
IO.puts("────────────────────")

# Check format types
IO.puts("Incorrect format type: #{inspect(is_list(incorrect_format))}")
IO.puts("Correct format type: #{inspect(is_map(correct_format))}")

IO.puts("\nOpenApiSpex expects:")
IO.puts("- responses to be a MAP")
IO.puts("- keys to be HTTP status codes (integers)")
IO.puts("- values to be response specifications")

IO.puts("\n📝 Summary:")
IO.puts("- OpenApiSpex expects responses as a MAP with integer status codes as keys")
IO.puts("- Current billing_controller uses KEYWORD LIST with atom keys")
IO.puts("- This causes OpenApiSpex to fail proper JSON serialization")
IO.puts("- Result: Elixir structs leak into the JSON, breaking Swagger UI")

IO.puts("\n🔧 Required Fix:")
IO.puts("Replace all instances of:")
IO.puts("  responses: [ok: {...}, not_found: {...}]")
IO.puts("With:")
IO.puts("  responses: %{200 => {...}, 404 => {...}}")

# Count affected files
IO.puts("\n📈 Affected Files Analysis:")
{output, 0} = System.cmd("grep", ["-r", "responses: \\[", "lib/sparkline_web/controllers/"], stderr_to_stdout: true)
lines = String.split(output, "\n") |> Enum.filter(&(&1 != ""))

if length(lines) > 0 do
  IO.puts("Found #{length(lines)} instances of incorrect format:")
  lines
  |> Enum.map(&String.split(&1, ":") |> List.first())
  |> Enum.uniq()
  |> Enum.each(&IO.puts("  - #{&1}"))
else
  IO.puts("✅ No incorrect response formats found!")
end