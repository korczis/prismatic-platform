#!/usr/bin/env elixir

# Verify Welcome Credits Fix on Staging
# Expected: New users should receive 2 credits, not 200

Mix.install([
  {:httpoison, "~> 2.0"},
  {:jason, "~> 1.4"}
])

defmodule WelcomeCreditsVerifier do
  def verify do
    IO.puts("🔍 Verifying Welcome Credits Fix on Staging...")
    IO.puts("====================================================")

    # Generate test user email - MUST use @futuretics.com for staging
    timestamp = System.system_time(:second)
    test_email = "test_credits_#{timestamp}@futuretics.com"

    IO.puts("📧 Test email: #{test_email}")

    # Create user via API v1 endpoint
    url = "https://api.viral.expert/api/v1/auth/register"

    # Proper structure with "user" key as expected by the API
    payload = %{
      user: %{
        email: test_email,
        password: "TestPassword123!",
        full_name: "Credits Test User"
      }
    }

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    IO.puts("📤 Sending registration request to #{url}...")

    case HTTPoison.post(url, Jason.encode!(payload), headers) do
      {:ok, %HTTPoison.Response{status_code: status, body: body}} when status in [200, 201] ->
        case Jason.decode(body) do
          {:ok, data} ->
            IO.puts("✅ User created successfully (status: #{status})")
            IO.puts("📊 Response data:")
            IO.inspect(data, pretty: true, limit: :infinity)

            # Check various possible locations for credits
            credits =
              get_in(data, ["user", "credits"]) ||
                get_in(data, ["user", "workspace", "credits"]) ||
                get_in(data, ["workspace", "credits"]) ||
                get_in(data, ["credits"]) ||
                get_in(data, ["data", "user", "credits"])

            if credits do
              IO.puts("\n🎯 CREDITS ALLOCATED: #{credits}")

              if credits == 2 do
                IO.puts("✅ ✅ ✅ SUCCESS! Welcome credits fixed: #{credits} credits (expected: 2)")
                IO.puts("🎉 Bug is FIXED! Users receive correct amount.")
                :success
              else
                IO.puts("❌ ❌ ❌ FAILURE! Wrong credits: #{credits} (expected: 2)")
                IO.puts("🚨 Bug still exists! Immediate action required.")
                :failure
              end
            else
              IO.puts("⚠️  Credits not visible in registration response")
              IO.puts("This might be normal - credits may be allocated but not returned")
              IO.puts("Manual verification recommended via database or admin panel")
              :unknown
            end

          {:error, reason} ->
            IO.puts("❌ Failed to parse response: #{inspect(reason)}")
            IO.puts("Raw response: #{body}")
            :error
        end

      {:ok, %HTTPoison.Response{status_code: 422, body: body}} ->
        IO.puts("⚠️  Validation error (422):")

        case Jason.decode(body) do
          {:ok, data} ->
            IO.inspect(data, pretty: true)

            if data["error"] && String.contains?(data["error"], "already been taken") do
              IO.puts("Note: Email already exists, try with different timestamp")
            end

          _ ->
            IO.puts(body)
        end

        :error

      {:ok, %HTTPoison.Response{status_code: code, body: body}} ->
        IO.puts("⚠️  Unexpected status code: #{code}")
        IO.puts("Response body: #{body}")
        :error

      {:error, %HTTPoison.Error{reason: reason}} ->
        IO.puts("❌ Request failed: #{reason}")
        :error
    end

    IO.puts("\n====================================================")
    IO.puts("📝 Verification complete")
  end
end

# Run the verification
result = WelcomeCreditsVerifier.verify()
System.halt(if result == :success, do: 0, else: 1)
