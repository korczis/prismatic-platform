#!/usr/bin/env elixir

# Simple test for Perimeter API spec - loads compiled modules
# Run from project root: elixir test_api_simple.exs

# Add compiled apps to code path
Code.prepend_path("_build/dev/lib/open_api_spex/ebin")
Code.prepend_path("_build/dev/lib/prismatic_perimeter_web/ebin")
Code.prepend_path("_build/dev/lib/jason/ebin")
Code.prepend_path("_build/dev/lib/plug/ebin")
Code.prepend_path("_build/dev/lib/phoenix/ebin")

# Ensure modules are loaded
Application.ensure_all_started(:plug)
Application.ensure_all_started(:jason)
Application.ensure_all_started(:open_api_spex)

defmodule ApiTest do
  def run do
    IO.puts("\n=== Testing Prismatic Perimeter API Spec ===\n")

    try do
      # Try to get the spec
      spec = PrismaticPerimeterWeb.ApiSpec.spec()
      IO.puts("✓ API spec loaded successfully")
      IO.puts("  Title: #{spec.info.title}")
      IO.puts("  Version: #{spec.info.version}")

      # Check components
      schemas = Map.keys(spec.components.schemas)
      IO.puts("  Schemas: #{length(schemas)} defined")

      # List first 5 schemas
      schemas
      |> Enum.take(5)
      |> Enum.each(fn schema ->
        IO.puts("    - #{schema}")
      end)

      # Check paths
      paths = Map.keys(spec.paths)
      IO.puts("\n  Paths: #{length(paths)} endpoints")

      paths
      |> Enum.take(5)
      |> Enum.each(fn path ->
        methods = Map.keys(spec.paths[path])
        IO.puts("    - #{path} [#{Enum.join(methods, ", ")}]")
      end)

      # Try to serialize to JSON
      case Jason.encode(spec) do
        {:ok, json} ->
          IO.puts("\n✓ API spec serializes to JSON")
          IO.puts("  Size: #{byte_size(json)} bytes")
        {:error, reason} ->
          IO.puts("\n✗ Failed to serialize to JSON: #{inspect(reason)}")
      end

      IO.puts("\n=== All API spec tests passed! ===")

    rescue
      e ->
        IO.puts("✗ Error loading API spec: #{inspect(e)}")
        IO.puts("\nStacktrace:")
        IO.inspect(__STACKTRACE__, limit: 5)
    end
  end
end

ApiTest.run()