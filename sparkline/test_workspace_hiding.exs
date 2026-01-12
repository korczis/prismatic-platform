#!/usr/bin/env elixir

# Simple script to test workspace hiding implementation
Mix.install([:httpoison, :jason])

defmodule WorkspaceHidingTest do
  @base_url "http://localhost:4002/api/v1"

  def run do
    IO.puts("\n=== Testing Workspace Hiding Implementation ===\n")

    # Test 1: Registration response
    test_registration()

    # Test 2: /me endpoint
    test_me_endpoint()

    # Test 3: Check headers
    test_response_headers()

    # Test 4: Error messages
    test_error_messages()

    IO.puts("\n=== All Tests Completed ===\n")
  end

  defp test_registration do
    IO.puts("TEST 1: Registration endpoint should not return workspace")

    email = "test_#{System.unique_integer([:positive])}@example.com"

    body =
      Jason.encode!(%{
        user: %{
          email: email,
          password: "TestPassword123!"
        }
      })

    case HTTPoison.post("#{@base_url}/auth/register", body, [{"Content-Type", "application/json"}]) do
      {:ok, %{status_code: 201, body: body}} ->
        response = Jason.decode!(body)

        if response["data"]["workspace"] do
          IO.puts("  ❌ FAILED: Registration response contains workspace object")
          IO.inspect(response["data"]["workspace"], label: "Workspace found")
        else
          IO.puts("  ✅ PASSED: No workspace in registration response")
        end

        # Return token for next tests
        response["data"]["tokens"]["access_token"]

      {:ok, %{status_code: status}} ->
        IO.puts("  ⚠️  Registration returned status #{status}")
        nil

      {:error, reason} ->
        IO.puts("  ⚠️  Could not connect to API: #{inspect(reason)}")
        nil
    end
  end

  defp test_me_endpoint do
    IO.puts("\nTEST 2: /me endpoint should not return workspaces array")

    # First register a user
    email = "test_#{System.unique_integer([:positive])}@example.com"

    register_body =
      Jason.encode!(%{
        user: %{
          email: email,
          password: "TestPassword123!"
        }
      })

    case HTTPoison.post("#{@base_url}/auth/register", register_body, [
           {"Content-Type", "application/json"}
         ]) do
      {:ok, %{status_code: 201, body: body}} ->
        response = Jason.decode!(body)
        token = response["data"]["tokens"]["access_token"]

        # Now test /me endpoint
        case HTTPoison.get("#{@base_url}/me", [{"Authorization", "Bearer #{token}"}]) do
          {:ok, %{status_code: 200, body: me_body}} ->
            me_response = Jason.decode!(me_body)

            if me_response["data"]["workspaces"] do
              IO.puts("  ❌ FAILED: /me response contains workspaces array")
              IO.inspect(me_response["data"]["workspaces"], label: "Workspaces found")
            else
              IO.puts("  ✅ PASSED: No workspaces array in /me response")
            end

          {:ok, %{status_code: status}} ->
            IO.puts("  ⚠️  /me endpoint returned status #{status}")

          {:error, reason} ->
            IO.puts("  ⚠️  Could not call /me endpoint: #{inspect(reason)}")
        end

      _ ->
        IO.puts("  ⚠️  Could not register test user")
    end
  end

  defp test_response_headers do
    IO.puts("\nTEST 3: Responses should not contain x-workspace-id header")

    # Register and get token
    email = "test_#{System.unique_integer([:positive])}@example.com"

    register_body =
      Jason.encode!(%{
        user: %{
          email: email,
          password: "TestPassword123!"
        }
      })

    case HTTPoison.post("#{@base_url}/auth/register", register_body, [
           {"Content-Type", "application/json"}
         ]) do
      {:ok, %{status_code: 201, body: body, headers: headers}} ->
        # Check registration response headers
        check_headers(headers, "registration")

        response = Jason.decode!(body)
        token = response["data"]["tokens"]["access_token"]

        # Check /me endpoint headers
        case HTTPoison.get("#{@base_url}/me", [{"Authorization", "Bearer #{token}"}]) do
          {:ok, %{headers: me_headers}} ->
            check_headers(me_headers, "/me endpoint")

          _ ->
            IO.puts("  ⚠️  Could not check /me headers")
        end

      _ ->
        IO.puts("  ⚠️  Could not register test user")
    end
  end

  defp check_headers(headers, endpoint_name) do
    header_names = headers |> Enum.map(fn {name, _value} -> String.downcase(name) end)

    if "x-workspace-id" in header_names do
      IO.puts("  ❌ FAILED: #{endpoint_name} contains x-workspace-id header")
    else
      IO.puts("  ✅ PASSED: No x-workspace-id header in #{endpoint_name}")
    end
  end

  defp test_error_messages do
    IO.puts("\nTEST 4: Error messages should not mention workspace")

    # Test with invalid API key
    case HTTPoison.post(
           "#{@base_url}/analyze",
           Jason.encode!(%{image_url: "https://example.com/test.jpg"}),
           [{"Authorization", "Bearer invalid_key_123"}, {"Content-Type", "application/json"}]
         ) do
      {:ok, %{status_code: 401, body: body}} ->
        response = Jason.decode!(body)
        error_msg = response["error"]["message"] || ""
        error_code = response["error"]["code"] || ""

        if String.contains?(String.downcase(error_msg), "workspace") or
             String.contains?(String.downcase(error_code), "workspace") do
          IO.puts("  ❌ FAILED: Error message mentions workspace")
          IO.puts("    Code: #{error_code}")
          IO.puts("    Message: #{error_msg}")
        else
          IO.puts("  ✅ PASSED: Error messages don't mention workspace")
        end

      {:ok, %{status_code: status}} ->
        IO.puts("  ⚠️  Unexpected status #{status} for invalid API key")

      {:error, reason} ->
        IO.puts("  ⚠️  Could not test error messages: #{inspect(reason)}")
    end
  end
end

# Check if server is running
case HTTPoison.get("http://localhost:4002/") do
  {:ok, _} ->
    WorkspaceHidingTest.run()

  {:error, %HTTPoison.Error{reason: :econnrefused}} ->
    IO.puts("❌ Server is not running on localhost:4002")
    IO.puts("Please start the server with: mix phx.server")
    System.halt(1)

  {:error, reason} ->
    IO.puts("❌ Error connecting to server: #{inspect(reason)}")
    System.halt(1)
end
