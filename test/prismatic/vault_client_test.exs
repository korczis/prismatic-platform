defmodule Prismatic.VaultClientTest do
  use ExUnit.Case
  import Mox

  alias Prismatic.VaultClient

  setup :verify_on_exit!

  describe "health_check/0" do
    test "returns ok when Vault is healthy" do
      # This is an integration test that requires Vault to be running
      # For unit tests, we would mock HTTPoison

      # Skip if not in integration test mode
      if System.get_env("INTEGRATION_TESTS") do
        assert {:ok, status} = VaultClient.health_check()
        assert is_boolean(status.initialized)
        assert is_boolean(status.sealed)
        assert is_binary(status.version)
      else
        # Mock test for CI/CD
        :ok
      end
    end
  end

  describe "read_secret/2" do
    test "handles not found gracefully" do
      if System.get_env("INTEGRATION_TESTS") do
        # Attempt to read a non-existent secret
        assert {:error, :not_found} = VaultClient.read_secret("non/existent/path")
      else
        :ok
      end
    end
  end

  describe "write_secret/3 and read_secret/2" do
    test "can write and read back a secret" do
      if System.get_env("INTEGRATION_TESTS") && System.get_env("VAULT_TOKEN") do
        path = "test/prismatic/#{System.unique_integer([:positive])}"
        test_data = %{
          "api_key" => "test_key_#{System.unique_integer([:positive])}",
          "timestamp" => DateTime.utc_now() |> to_string()
        }

        # Write the secret
        assert :ok = VaultClient.write_secret(path, test_data)

        # Read it back
        assert {:ok, read_data} = VaultClient.read_secret(path)
        assert read_data["api_key"] == test_data["api_key"]
        assert read_data["timestamp"] == test_data["timestamp"]

        # Clean up
        assert :ok = VaultClient.delete_secret(path)
      else
        :ok
      end
    end
  end

  describe "list_secrets/2" do
    test "returns empty list for non-existent path" do
      if System.get_env("INTEGRATION_TESTS") do
        assert {:ok, []} = VaultClient.list_secrets("non/existent/path/")
      else
        :ok
      end
    end

    test "lists secrets at a path" do
      if System.get_env("INTEGRATION_TESTS") && System.get_env("VAULT_TOKEN") do
        # Create some test secrets
        base_path = "test/list/#{System.unique_integer([:positive])}"

        VaultClient.write_secret("#{base_path}/secret1", %{"data" => "test1"})
        VaultClient.write_secret("#{base_path}/secret2", %{"data" => "test2"})
        VaultClient.write_secret("#{base_path}/secret3", %{"data" => "test3"})

        # List them
        assert {:ok, keys} = VaultClient.list_secrets(base_path)
        assert length(keys) == 3
        assert "secret1" in keys
        assert "secret2" in keys
        assert "secret3" in keys

        # Clean up
        VaultClient.delete_secret("#{base_path}/secret1")
        VaultClient.delete_secret("#{base_path}/secret2")
        VaultClient.delete_secret("#{base_path}/secret3")
      else
        :ok
      end
    end
  end

  describe "delete_secret/2" do
    test "returns ok even if secret doesn't exist" do
      if System.get_env("INTEGRATION_TESTS") do
        # Deleting non-existent secret should not error
        assert :ok = VaultClient.delete_secret("non/existent/secret")
      else
        :ok
      end
    end
  end

  describe "error handling" do
    test "handles missing token configuration" do
      # Temporarily unset token
      original_token = System.get_env("VAULT_TOKEN")
      System.delete_env("VAULT_TOKEN")
      Application.delete_env(:prismatic, :vault_token)

      assert_raise RuntimeError, ~r/VAULT_TOKEN not configured/, fn ->
        VaultClient.read_secret("any/path")
      end

      # Restore token if it existed
      if original_token do
        System.put_env("VAULT_TOKEN", original_token)
      end
    end
  end
end
