#!/usr/bin/env elixir

# Test script to verify SwaggerUI Authorization button visibility
# Run with: elixir test_swagger_auth_button.exs

Mix.install([
  {:httpoison, "~> 2.0"},
  {:jason, "~> 1.4"}
])

defmodule SwaggerAuthTest do
  @base_url "http://localhost:4000"

  def run do
    IO.puts("=== SwaggerUI Authorization Button Test ===\n")

    # Test 1: Check OpenAPI spec for security schemes
    IO.puts("1. Testing OpenAPI spec security schemes...")

    case HTTPoison.get("#{@base_url}/api/openapi") do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, spec} ->
            security_schemes = get_in(spec, ["components", "securitySchemes"])

            if security_schemes do
              IO.puts("   ✓ Security schemes found:")

              Enum.each(security_schemes, fn {name, _config} ->
                IO.puts("     - #{name}")
              end)
            else
              IO.puts("   ✗ No security schemes defined!")
            end

          {:error, _} ->
            IO.puts("   ✗ Failed to parse OpenAPI JSON")
        end

      _ ->
        IO.puts("   ✗ Failed to fetch OpenAPI spec")
    end

    # Test 2: Check SwaggerUI HTML for Authorize button
    IO.puts("\n2. Testing SwaggerUI HTML for Authorize button...")

    case HTTPoison.get("#{@base_url}/api/swaggerui") do
      {:ok, %{status_code: 200, body: body}} ->
        cond do
          String.contains?(body, "authorize") || String.contains?(body, "Authorize") ->
            IO.puts("   ✓ 'Authorize' text found in HTML")

          String.contains?(body, "swagger-ui") ->
            IO.puts("   ⚠ SwaggerUI loaded but no 'Authorize' text found")

          true ->
            IO.puts("   ✗ SwaggerUI may not be loading properly")
        end

        # Check for security-related elements
        if String.contains?(body, "BearerAuth") || String.contains?(body, "ApiKeyAuth") do
          IO.puts("   ✓ Security scheme references found in HTML")
        else
          IO.puts("   ⚠ No security scheme references in HTML")
        end

      _ ->
        IO.puts("   ✗ Failed to fetch SwaggerUI page")
    end

    IO.puts("\n=== Test Complete ===")
  end
end

# Check if server is running
case HTTPoison.get("http://localhost:4000/health") do
  {:ok, %{status_code: 200}} ->
    IO.puts("Server is running. Starting tests...\n")
    SwaggerAuthTest.run()

  _ ->
    IO.puts("ERROR: Phoenix server is not running!")
    IO.puts("Please start the server with: mix phx.server")
    System.halt(1)
end
