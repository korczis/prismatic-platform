#!/usr/bin/env elixir
# Test registration endpoint to verify validation fix

Mix.install([
  {:req, "~> 0.4.0"},
  {:jason, "~> 1.4"}
])

defmodule TestRegistration do
  def run do
    base_url = System.get_env("API_URL", "http://localhost:4000")

    # Test 1: Basic registration with just email + password
    IO.puts("\n🔍 Test 1: Basic registration (email + password only)")
    test_basic_registration(base_url)

    # Test 2: Registration with nested user object (expected format)
    IO.puts("\n🔍 Test 2: Registration with nested user object")
    test_nested_registration(base_url)

    # Test 3: Invalid registration (missing password)
    IO.puts("\n🔍 Test 3: Invalid registration (missing password)")
    test_invalid_registration(base_url)
  end

  defp test_basic_registration(base_url) do
    timestamp = :os.system_time(:millisecond)

    body = %{
      "email" => "test#{timestamp}@example.com",
      "password" => "SecurePass123!"
    }

    send_request(base_url, body, "Basic format")
  end

  defp test_nested_registration(base_url) do
    timestamp = :os.system_time(:millisecond)

    body = %{
      "user" => %{
        "email" => "nested#{timestamp}@example.com",
        "password" => "SecurePass123!"
      }
    }

    send_request(base_url, body, "Nested format")
  end

  defp test_invalid_registration(base_url) do
    timestamp = :os.system_time(:millisecond)

    body = %{
      "user" => %{
        "email" => "invalid#{timestamp}@example.com"
        # Missing password
      }
    }

    send_request(base_url, body, "Invalid (no password)")
  end

  defp send_request(base_url, body, label) do
    url = "#{base_url}/api/v1/auth/register"

    IO.puts("  → Sending #{label}: #{inspect(body)}")

    case Req.post(url, json: body) do
      {:ok, %{status: status, body: response}} ->
        IO.puts("  ✓ Status: #{status}")
        IO.puts("  ✓ Response: #{inspect(response, pretty: true, limit: :infinity)}")

        if status in [200, 201] do
          IO.puts("  ✅ SUCCESS: Registration worked!")
        else
          IO.puts("  ⚠️  Non-success status: #{status}")
          analyze_error(response)
        end

      {:error, reason} ->
        IO.puts("  ❌ ERROR: Request failed - #{inspect(reason)}")
    end
  end

  defp analyze_error(response) when is_map(response) do
    cond do
      Map.has_key?(response, "error") ->
        error = response["error"]
        IO.puts("\n  📋 Error Analysis:")
        IO.puts("    - Code: #{error["code"]}")
        IO.puts("    - Message: #{error["message"]}")

        if details = error["details"] do
          IO.puts("    - Details: #{inspect(details)}")

          # Check specifically for subscription_plan error
          if Map.has_key?(details, "subscription_plan") do
            IO.puts("\n  🚨 SUBSCRIPTION_PLAN VALIDATION ISSUE DETECTED!")
            IO.puts("     This is the exact issue reported by Lovable.")
            IO.puts("     The workspace creation is failing due to subscription_plan validation.")
          end
        end

      true ->
        IO.puts("  📋 Unexpected response format: #{inspect(response)}")
    end
  end

  defp analyze_error(response) do
    IO.puts("  📋 Response: #{inspect(response)}")
  end
end

TestRegistration.run()
