defmodule PrismaticApi.Enterprise.ApiKeyManagerTest do
  @moduledoc """
  Comprehensive tests for ApiKeyManager.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Enterprise.ApiKeyManager

  setup do
    case GenServer.whereis(ApiKeyManager) do
      nil -> start_supervised!(ApiKeyManager)
      _pid -> :ok
    end

    :ok
  end

  describe "generate_key/1" do
    test "generates a valid API key" do
      {:ok, %{key: key, data: data}} =
        ApiKeyManager.generate_key(%{name: "Test Key", owner_id: "user_123"})

      assert String.starts_with?(key, "prism_")
      assert data.id != nil
      assert data.name == "Test Key"
    end

    test "generates keys with custom scopes" do
      {:ok, %{key: _key, data: data}} =
        ApiKeyManager.generate_key(%{name: "Scoped", owner_id: "user", scopes: [:read, :write]})

      assert :read in data.scopes
      assert :write in data.scopes
    end

    test "generates keys with tenant ID prefix" do
      {:ok, %{key: key, data: _}} =
        ApiKeyManager.generate_key(%{name: "Tenant", owner_id: "user", tenant_id: "acme"})

      assert String.starts_with?(key, "prism_acme_")
    end

    test "rejects missing name" do
      assert {:error, :name_required} = ApiKeyManager.generate_key(%{owner_id: "user"})
    end

    test "rejects missing owner_id" do
      assert {:error, :owner_id_required} = ApiKeyManager.generate_key(%{name: "Test"})
    end

    test "rejects invalid scopes" do
      assert {:error, :invalid_scopes} =
               ApiKeyManager.generate_key(%{name: "Test", owner_id: "user", scopes: [:invalid]})
    end
  end

  describe "validate_key/1" do
    test "validates a valid key" do
      {:ok, %{key: key, data: original}} =
        ApiKeyManager.generate_key(%{name: "Valid", owner_id: "user_valid"})

      {:ok, validated} = ApiKeyManager.validate_key(key)
      assert validated.id == original.id
    end

    test "rejects invalid key" do
      assert {:error, :invalid_key} = ApiKeyManager.validate_key("prism_invalid")
    end

    test "rejects revoked key" do
      {:ok, %{key: key, data: data}} =
        ApiKeyManager.generate_key(%{name: "Revoke", owner_id: "user"})

      ApiKeyManager.revoke_key(data.id)
      assert {:error, :key_revoked} = ApiKeyManager.validate_key(key)
    end

    test "rejects expired key" do
      {:ok, %{key: key, data: _}} =
        ApiKeyManager.generate_key(%{name: "Expire", owner_id: "user", expires_in: 1})

      Process.sleep(1500)
      assert {:error, :key_expired} = ApiKeyManager.validate_key(key)
    end
  end

  describe "get_key/1" do
    test "retrieves key by ID" do
      {:ok, %{key: _, data: original}} =
        ApiKeyManager.generate_key(%{name: "Get", owner_id: "user"})

      {:ok, retrieved} = ApiKeyManager.get_key(original.id)
      assert retrieved.id == original.id
    end

    test "returns error for non-existent key" do
      assert {:error, :not_found} = ApiKeyManager.get_key("key_nonexistent")
    end
  end

  describe "list_keys/2" do
    test "lists keys for an owner" do
      owner_id = "list_owner_#{:rand.uniform(10000)}"
      ApiKeyManager.generate_key(%{name: "Key 1", owner_id: owner_id})
      ApiKeyManager.generate_key(%{name: "Key 2", owner_id: owner_id})

      keys = ApiKeyManager.list_keys(owner_id)
      assert length(keys) == 2
    end

    test "excludes revoked keys by default" do
      owner_id = "revoked_list_#{:rand.uniform(10000)}"

      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Revoked", owner_id: owner_id})

      ApiKeyManager.generate_key(%{name: "Active", owner_id: owner_id})
      ApiKeyManager.revoke_key(data.id)

      keys = ApiKeyManager.list_keys(owner_id)
      assert length(keys) == 1
    end
  end

  describe "revoke_key/1" do
    test "revokes an active key" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Revoke Me", owner_id: "user"})

      assert :ok = ApiKeyManager.revoke_key(data.id)
      {:ok, revoked} = ApiKeyManager.get_key(data.id)
      assert revoked.revoked_at != nil
    end

    test "returns error for already revoked key" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Double", owner_id: "user"})

      ApiKeyManager.revoke_key(data.id)
      assert {:error, :already_revoked} = ApiKeyManager.revoke_key(data.id)
    end
  end

  describe "rotate_key/1" do
    test "rotates a key" do
      {:ok, %{key: old_key, data: old_data}} =
        ApiKeyManager.generate_key(%{name: "Rotate", owner_id: "user"})

      {:ok, %{key: new_key, data: new_data}} = ApiKeyManager.rotate_key(old_data.id)

      assert new_key != old_key
      {:ok, old_revoked} = ApiKeyManager.get_key(old_data.id)
      assert old_revoked.revoked_at != nil
      assert new_data.metadata.rotated_from == old_data.id
    end
  end

  describe "update_key/2" do
    test "updates key name" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Original", owner_id: "user"})

      {:ok, updated} = ApiKeyManager.update_key(data.id, %{name: "Updated"})
      assert updated.name == "Updated"
    end
  end

  describe "has_scope?/2" do
    test "returns true when key has scope" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Scope", owner_id: "user", scopes: [:read, :write]})

      assert ApiKeyManager.has_scope?(data, :read)
      assert ApiKeyManager.has_scope?(data, :write)
    end

    test "returns false when key lacks scope" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Limited", owner_id: "user", scopes: [:read]})

      refute ApiKeyManager.has_scope?(data, :admin)
    end

    test "admin scope grants all permissions" do
      {:ok, %{key: _, data: data}} =
        ApiKeyManager.generate_key(%{name: "Admin", owner_id: "user", scopes: [:admin]})

      assert ApiKeyManager.has_scope?(data, :read)
      assert ApiKeyManager.has_scope?(data, :write)
    end
  end

  describe "stats/0" do
    test "returns key statistics" do
      ApiKeyManager.generate_key(%{name: "Stats", owner_id: "user"})
      stats = ApiKeyManager.stats()
      assert stats.total_keys >= 1
    end
  end
end
