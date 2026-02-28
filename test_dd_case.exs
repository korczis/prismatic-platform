#!/usr/bin/env elixir

# Simple test script for DD case retrieval
# Run with: elixir test_dd_case.exs

# Add the current directory to the code path
Code.prepend_path("_build/dev/lib/jason/ebin")
Code.prepend_path("_build/dev/lib/prismatic_dd/ebin")
Code.prepend_path("_build/dev/lib/prismatic_storage_core/ebin")

# Start required applications
{:ok, _} = Application.ensure_all_started(:jason)

IO.puts("Testing DD case retrieval...")

# Test 1: Check data directory
data_dir = "/Users/korczis/dev/prismatic-platform/apps/prismatic_dd/priv/data/cases"
case_id = "2026-02-12-tomas-korcak"
case_path = Path.join(data_dir, case_id)
json_path = Path.join(case_path, "case.json")

IO.puts("Data dir exists: #{File.exists?(data_dir)}")
IO.puts("Case dir exists: #{File.exists?(case_path)}")
IO.puts("Case JSON exists: #{File.exists?(json_path)}")

# Test 2: Try to read and parse the case JSON
if File.exists?(json_path) do
  case File.read(json_path) do
    {:ok, content} ->
      case Jason.decode(content) do
        {:ok, data} ->
          IO.puts("✅ Case JSON parsed successfully")
          IO.puts("Case ID: #{data["id"]}")
          IO.puts("Case name: #{data["name"]}")
          IO.puts("Status: #{data["status"]}")
          IO.puts("Risk level: #{data["risk_level"]}")
          IO.puts("Entity count: #{length(data["entity_ids"])}")
        {:error, reason} ->
          IO.puts("❌ Failed to parse JSON: #{inspect(reason)}")
      end
    {:error, reason} ->
      IO.puts("❌ Failed to read file: #{inspect(reason)}")
  end
else
  IO.puts("❌ Case JSON file not found")
end

IO.puts("\nTest complete.")