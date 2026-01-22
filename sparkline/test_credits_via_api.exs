#!/usr/bin/env elixir

Mix.install([
  {:httpoison, "~> 2.0"},
  {:jason, "~> 1.4"}
])

defmodule CreditsChecker do
  def check do
    IO.puts("🔍 Testing Credits Allocation via Full API Flow...")
    IO.puts("====================================================")

    # Test credentials
    timestamp = System.system_time(:second)
    email = "credits_test_#{timestamp}@futuretics.com"
    password = "TestPass123!"

    IO.puts("1️⃣ Creating test user: #{email}")

    # Register user
    register_url = "https://api.viral.expert/api/v1/auth/register"

    register_payload = %{
      user: %{
        email: email,
        password: password,
        full_name: "Credits Tester"
      }
    }

    case HTTPoison.post(register_url, Jason.encode!(register_payload), [
           {"Content-Type", "application/json"}
         ]) do
      {:ok, %{status_code: 201, body: body}} ->
        {:ok, %{"data" => %{"tokens" => %{"access_token" => token}}}} = Jason.decode(body)
        IO.puts("✅ User registered, got access token")

        # Try to get workspace/account info
        check_workspace(token)
        check_user_profile(token)
        check_predictions(token)

      {:ok, %{status_code: code, body: body}} ->
        IO.puts("❌ Registration failed with status #{code}: #{body}")
    end
  end

  defp check_workspace(token) do
    IO.puts("\n2️⃣ Checking workspace endpoint...")
    headers = [{"Authorization", "Bearer #{token}"}]

    case HTTPoison.get("https://api.viral.expert/api/v1/workspace", headers) do
      {:ok, %{status_code: 200, body: body}} ->
        {:ok, data} = Jason.decode(body)
        IO.puts("📊 Workspace data:")
        IO.inspect(data, pretty: true)
        check_for_credits(data, "workspace")

      {:ok, %{status_code: code}} ->
        IO.puts("⚠️  Workspace endpoint returned #{code}")
    end
  end

  defp check_user_profile(token) do
    IO.puts("\n3️⃣ Checking user profile endpoint...")
    headers = [{"Authorization", "Bearer #{token}"}]

    case HTTPoison.get("https://api.viral.expert/api/v1/user/profile", headers) do
      {:ok, %{status_code: 200, body: body}} ->
        {:ok, data} = Jason.decode(body)
        IO.puts("📊 User profile data:")
        IO.inspect(data, pretty: true)
        check_for_credits(data, "profile")

      {:ok, %{status_code: code}} ->
        IO.puts("⚠️  Profile endpoint returned #{code}")
    end
  end

  defp check_predictions(token) do
    IO.puts("\n4️⃣ Checking predictions endpoint (credits might be shown there)...")
    headers = [{"Authorization", "Bearer #{token}"}]

    case HTTPoison.get("https://api.viral.expert/api/v1/predictions", headers) do
      {:ok, %{status_code: 200, body: body}} ->
        {:ok, data} = Jason.decode(body)
        IO.puts("📊 Predictions response:")
        IO.inspect(data, pretty: true)
        check_for_credits(data, "predictions")

      {:ok, %{status_code: code}} ->
        IO.puts("⚠️  Predictions endpoint returned #{code}")
    end
  end

  defp check_for_credits(data, source) do
    # Search for credits in various locations
    credits = find_credits_in_data(data)

    if credits do
      IO.puts("\n🎯 FOUND CREDITS in #{source}: #{credits}")

      if credits == 2 do
        IO.puts("✅ ✅ ✅ SUCCESS! Credits are correctly set to 2!")
        IO.puts("🎉 Welcome credits bug is FIXED!")
      else
        IO.puts("❌ ❌ ❌ FAILURE! Credits are #{credits} instead of 2!")
        IO.puts("🚨 Bug still exists - immediate fix needed!")
      end

      credits
    else
      nil
    end
  end

  defp find_credits_in_data(data) when is_map(data) do
    # Direct credit fields
    # Recursively search nested structures
    data["credits"] ||
      data["credit_balance"] ||
      data["available_credits"] ||
      get_in(data, ["data", "credits"]) ||
      get_in(data, ["workspace", "credits"]) ||
      get_in(data, ["user", "credits"]) ||
      Enum.find_value(data, fn
        {"credits", value} -> value
        {"credit_balance", value} -> value
        {"available_credits", value} -> value
        {_key, value} when is_map(value) -> find_credits_in_data(value)
        _ -> nil
      end)
  end

  defp find_credits_in_data(_), do: nil
end

CreditsChecker.check()
