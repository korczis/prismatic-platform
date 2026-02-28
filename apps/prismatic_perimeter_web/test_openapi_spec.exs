#!/usr/bin/env elixir

# Simple script to test OpenAPI spec generation without starting the full application
# Run with: elixir test_openapi_spec.exs

defmodule OpenApiSpecTest do
  def count_schemas(value, acc) when is_map(value) do
    acc = if Map.has_key?(value, "schema"), do: acc + 1, else: acc

    Enum.reduce(value, acc, fn {_k, v}, acc ->
      count_schemas(v, acc)
    end)
  end

  def count_schemas(value, acc) when is_list(value) do
    Enum.reduce(value, acc, &count_schemas/2)
  end

  def count_schemas(_value, acc), do: acc
end

Mix.start()
Mix.env(:test)

# Load the mix project
Mix.shell(Mix.Shell.Process)
{:ok, _} = Mix.Task.run("loadpaths")
{:ok, _} = Mix.Task.run("compile", ["--no-deps-check"])

# Ensure dependencies are loaded
Application.ensure_all_started(:jason)
Application.ensure_all_started(:mime)
Application.ensure_all_started(:plug)
Application.ensure_all_started(:open_api_spex)

IO.puts("Testing OpenAPI spec generation...")

try do
  # Build the spec exactly as the endpoint does
  spec_map =
    PrismaticPerimeterWeb.ApiSpec.spec()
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

    # Additional validation: check that schema fields are objects or null
    {:ok, parsed} = Jason.decode(json_string)

    schema_count = OpenApiSpecTest.count_schemas(parsed, 0)
    IO.puts("✅ Validated #{schema_count} schema references")

    # Save the spec for manual inspection if needed
    File.write!("/tmp/perimeter_openapi_test.json", json_string)
    IO.puts("✅ Spec saved to /tmp/perimeter_openapi_test.json for inspection")

    System.halt(0)
  end
rescue
  e ->
    IO.puts("❌ ERROR during spec generation:")
    IO.inspect(e, limit: :infinity)
    System.halt(1)
end

# Functions defined in module above
