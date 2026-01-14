#!/usr/bin/env elixir

# FIX #10 - Password Reset Flow Test
# This script tests the enhanced password reset flow

Mix.install([
  {:jason, "~> 1.0"},
  {:httpoison, "~> 1.8"}
])

defmodule Fix10PasswordResetTest do
  @base_url "http://localhost:4000"

  def test_password_reset_flow do
    IO.puts("\n🔄 FIX #10 - Password Reset Flow Test")
    IO.puts("=====================================")

    # Step 1: Test forgot_password endpoint
    IO.puts("\n1️⃣  Testing forgot_password endpoint...")

    forgot_response =
      HTTPoison.post(
        "#{@base_url}/api/v1/auth/forgot_password",
        Jason.encode!(%{email: "test@example.com"}),
        [{"Content-Type", "application/json"}]
      )

    case forgot_response do
      {:ok, %{status_code: 200, body: body}} ->
        forgot_data = Jason.decode!(body)
        IO.puts("✅ forgot_password returned 200 (anti-enumeration)")
        IO.puts("   Message: #{forgot_data["message"]}")

        # Check if dev token is exposed
        if Map.has_key?(forgot_data, "reset_password_token") do
          IO.puts("✅ Dev token exposure working:")
          IO.puts("   Token: #{String.slice(forgot_data["reset_password_token"], 0, 20)}...")
          IO.puts("   Reset URL: #{forgot_data["reset_url"]}")
          IO.puts("   Dev Notice: #{forgot_data["dev_notice"]}")

          # Step 2: Test reset_password with dev token
          test_reset_password(forgot_data["reset_password_token"])
        else
          IO.puts("ℹ️  No dev token (production mode or user not found)")
        end

      {:error, reason} ->
        IO.puts("❌ forgot_password failed: #{inspect(reason)}")

      {:ok, response} ->
        IO.puts("❌ forgot_password unexpected status: #{response.status_code}")
        IO.puts("   Body: #{response.body}")
    end
  end

  def test_reset_password(token) do
    IO.puts("\n2️⃣  Testing reset_password endpoint...")

    reset_response =
      HTTPoison.post(
        "#{@base_url}/api/v1/auth/reset_password",
        Jason.encode!(%{
          token: token,
          password: "NewSecurePassword123!"
        }),
        [{"Content-Type", "application/json"}]
      )

    case reset_response do
      {:ok, %{status_code: 200, body: body}} ->
        reset_data = Jason.decode!(body)
        IO.puts("✅ reset_password returned 200")
        IO.puts("   Message: #{reset_data["message"]}")

      {:ok, %{status_code: 404, body: body}} ->
        reset_data = Jason.decode!(body)
        IO.puts("⚠️  reset_password returned 404 (expected for invalid/expired token)")
        IO.puts("   Error: #{get_in(reset_data, ["error", "message"])}")

      {:error, reason} ->
        IO.puts("❌ reset_password failed: #{inspect(reason)}")

      {:ok, response} ->
        IO.puts("❌ reset_password unexpected status: #{response.status_code}")
        IO.puts("   Body: #{response.body}")
    end
  end

  def run do
    IO.puts("Starting server connection test...")

    case HTTPoison.get("#{@base_url}/api/health") do
      {:ok, %{status_code: 200}} ->
        IO.puts("✅ Server is running")
        test_password_reset_flow()

      {:error, :econnrefused} ->
        IO.puts("❌ Server not running. Start with: mix phx.server")

      error ->
        IO.puts("❌ Server connection error: #{inspect(error)}")
    end

    IO.puts("\n🎯 FIX #10 Test Complete")
  end
end

Fix10PasswordResetTest.run()
