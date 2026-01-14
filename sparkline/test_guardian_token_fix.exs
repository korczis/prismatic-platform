#!/usr/bin/env elixir

# Guardian Token Verification Fix Test
# This script tests the refresh token flow to verify the Guardian token_type fix

Mix.install([
  {:jason, "~> 1.0"},
  {:httpoison, "~> 1.8"}
])

defmodule GuardianTokenFixTest do
  @base_url "http://localhost:4000"

  def test_complete_refresh_flow do
    IO.puts("\n🔧 Guardian Token Fix Test")
    IO.puts("================================")

    # Step 1: Register a new user to get fresh tokens
    IO.puts("\n1️⃣  Testing user registration...")

    unique_email = "guardiantest_#{System.system_time(:microsecond)}@example.com"

    register_response =
      HTTPoison.post(
        "#{@base_url}/api/v1/auth/register",
        Jason.encode!(%{
          user: %{
            email: unique_email,
            password: "SecurePassword123!",
            name: "Guardian Test"
          }
        }),
        [{"Content-Type", "application/json"}]
      )

    case register_response do
      {:ok, %{status_code: 201, body: body}} ->
        register_data = Jason.decode!(body)
        IO.puts("✅ Registration successful")

        # Extract tokens
        tokens = get_in(register_data, ["data", "tokens"])
        access_token = tokens["access_token"]
        refresh_token = tokens["refresh_token"]

        IO.puts("   Access token: #{String.slice(access_token, 0, 20)}...")
        IO.puts("   Refresh token: #{String.slice(refresh_token, 0, 20)}...")
        IO.puts("   Token type: #{tokens["token_type"]}")
        IO.puts("   Expires in: #{tokens["expires_in"]}s")

        # Step 2: Test refresh endpoint with fresh refresh token
        test_refresh_flow(refresh_token, access_token)

      {:error, reason} ->
        IO.puts("❌ Registration failed: #{inspect(reason)}")

      {:ok, response} ->
        IO.puts("❌ Registration unexpected status: #{response.status_code}")
        IO.puts("   Body: #{response.body}")
    end
  end

  def test_refresh_flow(refresh_token, access_token) do
    IO.puts("\n2️⃣  Testing refresh token flow...")

    refresh_response =
      HTTPoison.post(
        "#{@base_url}/api/v1/auth/refresh",
        Jason.encode!(%{refresh_token: refresh_token}),
        [{"Content-Type", "application/json"}]
      )

    case refresh_response do
      {:ok, %{status_code: 200, body: body}} ->
        refresh_data = Jason.decode!(body)
        IO.puts("✅ Refresh successful")

        new_data = refresh_data["data"]
        IO.puts("   New access token: #{String.slice(new_data["access_token"], 0, 20)}...")
        IO.puts("   New refresh token: #{String.slice(new_data["refresh_token"], 0, 20)}...")
        IO.puts("   Token type: #{new_data["token_type"]}")
        IO.puts("   Expires in: #{new_data["expires_in"]}s")

        # Step 3: Test that access token cannot be used as refresh token (security)
        test_access_token_rejected_as_refresh(access_token)

      {:ok, %{status_code: 401, body: body}} ->
        error_data = Jason.decode!(body)
        IO.puts("❌ Refresh failed with 401 (THIS WAS THE BUG)")
        IO.puts("   Error: #{get_in(error_data, ["error", "message"])}")
        IO.puts("   Code: #{get_in(error_data, ["error", "code"])}")

      {:error, reason} ->
        IO.puts("❌ Refresh failed: #{inspect(reason)}")

      {:ok, response} ->
        IO.puts("❌ Refresh unexpected status: #{response.status_code}")
        IO.puts("   Body: #{response.body}")
    end
  end

  def test_access_token_rejected_as_refresh(access_token) do
    IO.puts("\n3️⃣  Testing security: access token rejected as refresh token...")

    security_response =
      HTTPoison.post(
        "#{@base_url}/api/v1/auth/refresh",
        Jason.encode!(%{refresh_token: access_token}),
        [{"Content-Type", "application/json"}]
      )

    case security_response do
      {:ok, %{status_code: 401, body: body}} ->
        error_data = Jason.decode!(body)
        IO.puts("✅ Security check passed - access token correctly rejected")
        IO.puts("   Error: #{get_in(error_data, ["error", "message"])}")

      {:ok, %{status_code: 200, body: _}} ->
        IO.puts("❌ SECURITY VIOLATION - access token was accepted as refresh token!")

      {:error, reason} ->
        IO.puts("⚠️  Security test failed: #{inspect(reason)}")

      {:ok, response} ->
        IO.puts("⚠️  Security test unexpected status: #{response.status_code}")
        IO.puts("   Body: #{response.body}")
    end
  end

  def run do
    IO.puts("Starting server connection test...")

    case HTTPoison.get("#{@base_url}/health") do
      {:ok, %{status_code: 200}} ->
        IO.puts("✅ Server is running")
        test_complete_refresh_flow()

      {:error, :econnrefused} ->
        IO.puts("❌ Server not running. Start with: mix phx.server")

      error ->
        IO.puts("❌ Server connection error: #{inspect(error)}")
    end

    IO.puts("\n🎯 Guardian Token Fix Test Complete")
    IO.puts("\n📋 Expected Results:")
    IO.puts("   ✅ Registration should succeed")
    IO.puts("   ✅ Refresh should succeed (was failing before fix)")
    IO.puts("   ✅ Access token should be rejected as refresh token")
  end
end

GuardianTokenFixTest.run()
