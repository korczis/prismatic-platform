defmodule PrismaticPrisc.Vault.SecretStorageTest do
  @moduledoc """
  Tests for PriSC Secret Storage.

  Validates:
  - Secret storage and encryption
  - Phase-gated retrieval
  - Release functionality
  - Integrity verification
  """

  use ExUnit.Case, async: false
  alias PrismaticPrisc.Vault.SecretStorage
  alias PrismaticPrisc.Audit.EventStore

  setup do
    # Start Vault first
    start_supervised!(PrismaticPrisc.Vault)
    start_supervised!(EventStore)
    start_supervised!(SecretStorage)
    :ok
  end

  describe "secret storage" do
    test "store/5 saves encrypted secret" do
      {:ok, secret_id} =
        SecretStorage.store(
          :message,
          "Dear Linh, important message...",
          "linh",
          2
        )

      assert is_binary(secret_id)
      assert String.starts_with?(secret_id, "secret_")
    end

    test "stored secrets are encrypted" do
      {:ok, secret_id} = SecretStorage.store(:credential, "password123", "executor", 1)

      {:ok, secret} = SecretStorage.get(secret_id)

      # Payload should be encrypted (not plaintext)
      assert is_binary(secret.payload)
      assert secret.payload != "password123"
    end

    test "different secret types supported" do
      types = [:credential, :document, :message, :instruction, :key]

      for type <- types do
        {:ok, id} = SecretStorage.store(type, "test payload", "recipient", 1)
        assert is_binary(id)
      end
    end

    test "store with metadata" do
      {:ok, secret_id} =
        SecretStorage.store(
          :document,
          "Legal document content",
          "lawyer",
          3,
          metadata: %{filename: "will.pdf", size: 1024}
        )

      {:ok, secret} = SecretStorage.get(secret_id)
      assert secret.metadata.filename == "will.pdf"
    end

    test "store with release condition" do
      {:ok, secret_id} =
        SecretStorage.store(
          :instruction,
          "Execute operation X",
          "executor",
          1,
          release_condition: "death_confirmed"
        )

      {:ok, secret} = SecretStorage.get(secret_id)
      assert secret.release_condition == "death_confirmed"
    end
  end

  describe "secret retrieval" do
    test "get/1 returns secret by ID" do
      {:ok, secret_id} = SecretStorage.store(:message, "Hello", "friend", 4)

      {:ok, secret} = SecretStorage.get(secret_id)

      assert secret.id == secret_id
      assert secret.type == :message
      assert secret.recipient == "friend"
      assert secret.release_phase == 4
    end

    test "get/1 returns error for unknown ID" do
      assert {:error, :not_found} = SecretStorage.get("secret_nonexistent")
    end

    test "list_for_phase/1 returns phase secrets" do
      {:ok, _} = SecretStorage.store(:message, "Phase 2 msg 1", "a", 2)
      {:ok, _} = SecretStorage.store(:message, "Phase 2 msg 2", "b", 2)
      {:ok, _} = SecretStorage.store(:message, "Phase 3 msg", "c", 3)

      {:ok, phase_2_secrets} = SecretStorage.list_for_phase(2)
      {:ok, phase_3_secrets} = SecretStorage.list_for_phase(3)

      assert length(phase_2_secrets) == 2
      assert length(phase_3_secrets) == 1
    end

    test "list_for_recipient/1 returns recipient secrets" do
      {:ok, _} = SecretStorage.store(:message, "Msg 1", "linh", 2)
      {:ok, _} = SecretStorage.store(:document, "Doc 1", "linh", 3)
      {:ok, _} = SecretStorage.store(:message, "Other", "klob", 2)

      {:ok, linh_secrets} = SecretStorage.list_for_recipient("linh")

      assert length(linh_secrets) == 2
      assert Enum.all?(linh_secrets, &(&1.recipient == "linh"))
    end
  end

  describe "secret release" do
    test "release_for_phase/1 decrypts and releases secrets" do
      payload = "Super secret message"
      {:ok, _} = SecretStorage.store(:message, payload, "recipient", 2)

      {:ok, released} = SecretStorage.release_for_phase(2)

      assert length(released) == 1
      [secret] = released
      assert secret.payload == payload
    end

    test "released secrets marked as released" do
      {:ok, secret_id} = SecretStorage.store(:message, "Test", "r", 2)

      {:ok, _} = SecretStorage.release_for_phase(2)

      {:ok, secret} = SecretStorage.get(secret_id)
      assert secret.released == true
      assert %DateTime{} = secret.released_at
    end

    test "released secrets not re-released" do
      {:ok, _} = SecretStorage.store(:message, "Test", "r", 2)

      {:ok, first_release} = SecretStorage.release_for_phase(2)
      assert length(first_release) == 1

      {:ok, second_release} = SecretStorage.release_for_phase(2)
      assert length(second_release) == 0
    end

    test "only specified phase secrets released" do
      {:ok, _} = SecretStorage.store(:message, "Phase 1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "Phase 2", "b", 2)
      {:ok, _} = SecretStorage.store(:message, "Phase 3", "c", 3)

      {:ok, released} = SecretStorage.release_for_phase(2)

      assert length(released) == 1
      assert hd(released).recipient == "b"
    end
  end

  describe "integrity verification" do
    test "verify_integrity/0 passes for valid secrets" do
      {:ok, _} = SecretStorage.store(:message, "Test 1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "Test 2", "b", 2)

      assert {:ok, :verified} = SecretStorage.verify_integrity()
    end
  end

  describe "statistics" do
    test "stats/0 returns storage statistics" do
      {:ok, _} = SecretStorage.store(:message, "M1", "a", 1)
      {:ok, _} = SecretStorage.store(:document, "D1", "b", 2)
      {:ok, _} = SecretStorage.store(:credential, "C1", "c", 1)

      stats = SecretStorage.stats()

      assert stats.total == 3
      assert stats.by_type[:message] == 1
      assert stats.by_type[:document] == 1
      assert stats.by_type[:credential] == 1
      assert stats.pending == 3
      assert stats.released == 0
    end

    test "stats updated after release" do
      {:ok, _} = SecretStorage.store(:message, "M1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "M2", "b", 1)

      {:ok, _} = SecretStorage.release_for_phase(1)

      stats = SecretStorage.stats()
      assert stats.released == 2
      assert stats.pending == 0
    end
  end
end
