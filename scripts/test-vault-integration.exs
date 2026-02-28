#!/usr/bin/env elixir

# Test Vault Integration Script
# Run with: elixir scripts/test-vault-integration.exs

Mix.install([
  {:httpoison, "~> 2.0"},
  {:jason, "~> 1.4"}
])

# Load environment variables
System.put_env("VAULT_ADDR", "https://prismatic-vault.fly.dev")
System.put_env("VAULT_TOKEN", "***REMOVED***")

defmodule VaultTest do
  def test_health_check do
    IO.puts("\n=== Testing Vault Health Check ===")

    url = "#{System.get_env("VAULT_ADDR")}/v1/sys/health"

    case HTTPoison.get(url, [], recv_timeout: 10_000, hackney: [pool: false]) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        health = Jason.decode!(body)
        IO.puts("✅ Vault is healthy!")
        IO.puts("   Initialized: #{health["initialized"]}")
        IO.puts("   Sealed: #{health["sealed"]}")
        IO.puts("   Version: #{health["version"]}")
        :ok

      {:ok, %HTTPoison.Response{status_code: 503, body: body}} ->
        health = Jason.decode!(body)
        if health["sealed"] do
          IO.puts("⚠️  Vault is sealed! Need to unseal it first.")
        else
          IO.puts("⚠️  Vault is in standby mode")
        end
        :sealed

      {:error, %HTTPoison.Error{reason: reason}} ->
        IO.puts("❌ Failed to connect: #{inspect(reason)}")
        :error
    end
  end

  def test_read_secret do
    IO.puts("\n=== Testing Secret Read ===")

    url = "#{System.get_env("VAULT_ADDR")}/v1/secret/data/prismatic/test"
    headers = [
      {"X-Vault-Token", System.get_env("VAULT_TOKEN")},
      {"Content-Type", "application/json"}
    ]

    case HTTPoison.get(url, headers, recv_timeout: 10_000, hackney: [pool: false]) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        data = Jason.decode!(body)
        secret_data = get_in(data, ["data", "data"])
        IO.puts("✅ Secret retrieved successfully!")
        IO.puts("   api_key: #{secret_data["api_key"]}")
        IO.puts("   environment: #{secret_data["environment"]}")
        :ok

      {:ok, %HTTPoison.Response{status_code: 404}} ->
        IO.puts("⚠️  Secret not found at path: secret/prismatic/test")
        :not_found

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        IO.puts("❌ Access denied - check token permissions")
        :forbidden

      {:error, %HTTPoison.Error{reason: reason}} ->
        IO.puts("❌ Failed to read secret: #{inspect(reason)}")
        :error
    end
  end

  def test_write_secret do
    IO.puts("\n=== Testing Secret Write ===")

    url = "#{System.get_env("VAULT_ADDR")}/v1/secret/data/prismatic/integration-test"
    headers = [
      {"X-Vault-Token", System.get_env("VAULT_TOKEN")},
      {"Content-Type", "application/json"}
    ]

    payload = Jason.encode!(%{
      data: %{
        test_key: "integration-test-#{:os.system_time(:second)}",
        created_by: "test-script",
        timestamp: DateTime.utc_now() |> to_string()
      }
    })

    case HTTPoison.post(url, payload, headers, recv_timeout: 10_000, hackney: [pool: false]) do
      {:ok, %HTTPoison.Response{status_code: status}} when status in [200, 204] ->
        IO.puts("✅ Secret written successfully!")

        # Now read it back
        case HTTPoison.get(url, headers, recv_timeout: 10_000, hackney: [pool: false]) do
          {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
            data = Jason.decode!(body)
            secret_data = get_in(data, ["data", "data"])
            IO.puts("   Verified: test_key = #{secret_data["test_key"]}")
            :ok
          _ ->
            IO.puts("   (Could not verify write)")
            :ok
        end

      {:ok, %HTTPoison.Response{status_code: 403}} ->
        IO.puts("❌ Write access denied")
        :forbidden

      {:error, %HTTPoison.Error{reason: reason}} ->
        IO.puts("❌ Failed to write secret: #{inspect(reason)}")
        :error
    end
  end
end

# Run tests
IO.puts("\n========================================")
IO.puts("VAULT INTEGRATION TEST")
IO.puts("========================================")
IO.puts("Vault URL: #{System.get_env("VAULT_ADDR")}")

VaultTest.test_health_check()
VaultTest.test_read_secret()
VaultTest.test_write_secret()

IO.puts("\n========================================")
IO.puts("TEST COMPLETE")
IO.puts("========================================\n")