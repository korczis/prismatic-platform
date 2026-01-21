#!/usr/bin/env elixir

# Script to test credit bypass on JWT analyze endpoint
# This demonstrates the critical security issue where users with 0 credits
# can still call analyze_jwt endpoint successfully

Mix.install([
  {:req, "~> 0.5"},
  {:jason, "~> 1.4"}
])

defmodule TestCreditBypass do
  @production_url "https://sparkline.fly.dev"
  @staging_url "https://sparkline-staging.fly.dev"

  def run(env \\ :production) do
    base_url = if env == :production, do: @production_url, else: @staging_url

    IO.puts("\n🔍 Testing Credit Bypass on #{env}")
    IO.puts("=" <> String.duplicate("=", 60))

    # Step 1: Login to get JWT token
    IO.puts("\n1️⃣ Logging in to get JWT token...")

    login_response = Req.post!(
      "#{base_url}/api/v1/auth/login",
      json: %{
        email: System.get_env("TEST_EMAIL", "test@example.com"),
        password: System.get_env("TEST_PASSWORD", "password123")
      }
    )

    if login_response.status != 200 do
      IO.puts("❌ Login failed: #{login_response.status}")
      IO.inspect(login_response.body)
      System.halt(1)
    end

    jwt_token = login_response.body["token"]
    workspace_id = login_response.body["user"]["workspaces"] |> List.first() |> Map.get("id")

    IO.puts("✅ Got JWT token")
    IO.puts("   Workspace ID: #{workspace_id}")

    # Step 2: Check current credit balance
    IO.puts("\n2️⃣ Checking credit balance...")

    balance_response = Req.get!(
      "#{base_url}/api/v1/credits/balance",
      headers: [
        {"authorization", "Bearer #{jwt_token}"},
        {"x-workspace-id", workspace_id}
      ]
    )

    credits = balance_response.body["balance"]
    IO.puts("   Current credits: #{credits}")

    # Step 3: Try to analyze with JWT endpoint (should bypass credit check)
    IO.puts("\n3️⃣ Attempting analysis via JWT endpoint...")
    IO.puts("   Endpoint: POST /api/v1/analyze_jwt")

    analyze_response = Req.post!(
      "#{base_url}/api/v1/analyze_jwt?wait=false",
      json: %{
        content: "This is a test to verify credit bypass issue. Users with 0 credits can still analyze."
      },
      headers: [
        {"authorization", "Bearer #{jwt_token}"},
        {"x-workspace-id", workspace_id}
      ]
    )

    IO.puts("\n📊 Response Status: #{analyze_response.status}")

    case analyze_response.status do
      202 ->
        IO.puts("🚨 CRITICAL: Analysis ACCEPTED despite #{credits} credits!")
        IO.puts("   Analysis ID: #{analyze_response.body["id"]}")
        IO.puts("   Status: #{analyze_response.body["status"]}")
        IO.puts("\n⚠️  SECURITY BREACH CONFIRMED: Credit gate is bypassed!")

      402 ->
        IO.puts("✅ GOOD: Got 402 Payment Required (credits enforced)")

      401 ->
        IO.puts("❌ Authentication failed")

      other ->
        IO.puts("❓ Unexpected status: #{other}")
        IO.inspect(analyze_response.body)
    end

    # Step 4: Compare with regular analyze endpoint (should enforce credits)
    IO.puts("\n4️⃣ Comparing with regular /analyze endpoint...")

    # First need to get or create API key
    api_key_response = Req.get!(
      "#{base_url}/api/v1/api_keys",
      headers: [
        {"authorization", "Bearer #{jwt_token}"},
        {"x-workspace-id", workspace_id}
      ]
    )

    api_key = case api_key_response.body["api_keys"] do
      [] ->
        IO.puts("   Creating new API key...")
        create_response = Req.post!(
          "#{base_url}/api/v1/api_keys",
          json: %{name: "Test Key"},
          headers: [
            {"authorization", "Bearer #{jwt_token}"},
            {"x-workspace-id", workspace_id}
          ]
        )
        create_response.body["key"]

      [first | _] ->
        first["key"]
    end

    regular_response = Req.post!(
      "#{base_url}/api/v1/analyze",
      json: %{
        content: "Test via regular endpoint"
      },
      headers: [
        {"authorization", "Bearer #{api_key}"}
      ]
    )

    IO.puts("   Regular endpoint status: #{regular_response.status}")

    if regular_response.status == 402 && analyze_response.status == 202 do
      IO.puts("\n🔴 CONFIRMED BYPASS:")
      IO.puts("   - Regular endpoint: BLOCKED (402)")
      IO.puts("   - JWT endpoint: ALLOWED (202)")
      IO.puts("\n   This proves JWT endpoint bypasses credit checking!")
    end

    # Step 5: Check credit balance again
    IO.puts("\n5️⃣ Checking credit balance after analysis...")

    balance_after = Req.get!(
      "#{base_url}/api/v1/credits/balance",
      headers: [
        {"authorization", "Bearer #{jwt_token}"},
        {"x-workspace-id", workspace_id}
      ]
    )

    credits_after = balance_after.body["balance"]
    IO.puts("   Credits after: #{credits_after}")

    if credits == credits_after && analyze_response.status == 202 do
      IO.puts("   ⚠️  Credits unchanged despite successful analysis!")
    end

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("🏁 Test Complete\n")
  end
end

# Run the test
case System.argv() do
  ["staging"] -> TestCreditBypass.run(:staging)
  _ -> TestCreditBypass.run(:production)
end