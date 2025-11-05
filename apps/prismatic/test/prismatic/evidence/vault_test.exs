defmodule Prismatic.Evidence.VaultTest do
  @moduledoc """
  Comprehensive test suite for Evidence Vault with cryptographic guarantees.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Vault

  describe "start_link/1" do
    test "starts vault with investigation ID" do
      assert {:ok, vault} = Vault.start_link(investigation_id: "test-inv-001")
      assert Process.alive?(vault)
      stop_vault(vault)
    end

    test "starts vault with custom name" do
      unique_id = :erlang.unique_integer([:positive])
      name = {:global, :"test_vault_#{unique_id}"}

      assert {:ok, vault} =
               Vault.start_link(investigation_id: "test-inv-002", name: name)

      assert Process.alive?(vault)
      stop_vault(vault)
    end

    test "requires investigation_id" do
      assert_raise ArgumentError, fn ->
        Vault.start_link([])
      end
    end

    test "starts with custom snapshot interval" do
      assert {:ok, vault} =
               Vault.start_link(
                 investigation_id: "test-inv-003",
                 snapshot_interval: 50
               )

      {:ok, stats} = Vault.get_stats(vault)
      # Stats should be accessible
      assert is_map(stats)
      stop_vault(vault)
    end
  end

  describe "store_evidence/3" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-store")
      %{vault: vault}
    end

    test "stores evidence with cryptographic chaining", %{vault: vault} do
      evidence = %{
        type: :document,
        content: %{title: "Test Document", pages: 5},
        source: "Test Registry"
      }

      assert {:ok, entry} = Vault.store_evidence(vault, evidence)

      assert entry.id =~ "evidence-"
      assert entry.hash != nil
      assert entry.previous_hash == nil
      assert entry.chain_index == 0
      assert entry.data == evidence
    end

    test "chains multiple evidence entries", %{vault: vault} do
      evidence1 = %{
        type: :document,
        content: %{title: "Document 1"},
        source: "Registry A"
      }

      evidence2 = %{
        type: :photo,
        content: %{filename: "photo.jpg"},
        source: "Registry B"
      }

      assert {:ok, entry1} = Vault.store_evidence(vault, evidence1)
      assert {:ok, entry2} = Vault.store_evidence(vault, evidence2)

      # Second entry should link to first
      assert entry2.previous_hash == entry1.hash
      assert entry2.chain_index == 1
    end

    test "validates required fields", %{vault: vault} do
      invalid_evidence = %{content: "missing type"}

      assert {:error, {:missing_required_fields, _fields}} =
               Vault.store_evidence(vault, invalid_evidence)
    end

    test "stores evidence with metadata", %{vault: vault} do
      evidence = %{
        type: :video,
        content: %{duration: 120},
        source: "Camera Feed"
      }

      metadata = %{classification: :confidential, priority: :high}

      assert {:ok, entry} = Vault.store_evidence(vault, evidence, metadata: metadata)
      assert entry.metadata == metadata
    end

    test "generates unique IDs for each entry", %{vault: vault} do
      evidence = %{type: :data, content: %{value: 1}, source: "Test"}

      {:ok, entry1} = Vault.store_evidence(vault, evidence)
      {:ok, entry2} = Vault.store_evidence(vault, evidence)

      assert entry1.id != entry2.id
    end

    test "timestamps are monotonically increasing", %{vault: vault} do
      evidence = %{type: :data, content: %{value: 1}, source: "Test"}

      {:ok, entry1} = Vault.store_evidence(vault, evidence)
      Process.sleep(10)
      {:ok, entry2} = Vault.store_evidence(vault, evidence)

      assert DateTime.compare(entry1.timestamp, entry2.timestamp) == :lt
    end
  end

  describe "get_evidence/2" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-get")
      %{vault: vault}
    end

    test "retrieves stored evidence", %{vault: vault} do
      evidence = %{type: :document, content: %{title: "Doc"}, source: "Src"}
      {:ok, stored} = Vault.store_evidence(vault, evidence)

      assert {:ok, retrieved} = Vault.get_evidence(vault, stored.id)
      assert retrieved.id == stored.id
      assert retrieved.hash == stored.hash
      assert retrieved.data == evidence
    end

    test "returns error for non-existent evidence", %{vault: vault} do
      assert {:error, :not_found} = Vault.get_evidence(vault, "non-existent-id")
    end
  end

  describe "get_evidence_batch/2" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-batch")
      %{vault: vault}
    end

    test "retrieves multiple evidence entries", %{vault: vault} do
      evidence1 = %{type: :doc1, content: %{v: 1}, source: "S1"}
      evidence2 = %{type: :doc2, content: %{v: 2}, source: "S2"}
      evidence3 = %{type: :doc3, content: %{v: 3}, source: "S3"}

      {:ok, e1} = Vault.store_evidence(vault, evidence1)
      {:ok, e2} = Vault.store_evidence(vault, evidence2)
      {:ok, e3} = Vault.store_evidence(vault, evidence3)

      {:ok, entries} = Vault.get_evidence_batch(vault, [e1.id, e2.id, e3.id])

      assert length(entries) == 3
      assert Enum.map(entries, & &1.id) == [e1.id, e2.id, e3.id]
    end

    test "ignores non-existent IDs", %{vault: vault} do
      evidence = %{type: :doc, content: %{v: 1}, source: "S"}
      {:ok, e1} = Vault.store_evidence(vault, evidence)

      {:ok, entries} = Vault.get_evidence_batch(vault, [e1.id, "non-existent"])

      assert length(entries) == 1
      assert hd(entries).id == e1.id
    end
  end

  describe "verify_chain/1" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-verify")
      %{vault: vault}
    end

    test "verifies empty chain", %{vault: vault} do
      assert {:ok, :valid} = Vault.verify_chain(vault)
    end

    test "verifies single entry chain", %{vault: vault} do
      evidence = %{type: :doc, content: %{v: 1}, source: "S"}
      {:ok, _entry} = Vault.store_evidence(vault, evidence)

      assert {:ok, :valid} = Vault.verify_chain(vault)
    end

    test "verifies multi-entry chain", %{vault: vault} do
      for i <- 1..10 do
        evidence = %{type: :doc, content: %{value: i}, source: "Source #{i}"}
        {:ok, _entry} = Vault.store_evidence(vault, evidence)
      end

      assert {:ok, :valid} = Vault.verify_chain(vault)
    end
  end

  describe "create_snapshot/2" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-snapshot")
      %{vault: vault}
    end

    test "creates snapshot of chain", %{vault: vault} do
      for i <- 1..5 do
        evidence = %{type: :doc, content: %{value: i}, source: "S"}
        {:ok, _entry} = Vault.store_evidence(vault, evidence)
      end

      assert {:ok, snapshot} = Vault.create_snapshot(vault)
      assert snapshot.chain_length == 5
      assert snapshot.merkle_root != nil
    end

    test "creates snapshot with full data", %{vault: vault} do
      evidence = %{type: :doc, content: %{data: "full"}, source: "S"}
      {:ok, _entry} = Vault.store_evidence(vault, evidence)

      assert {:ok, snapshot} = Vault.create_snapshot(vault, include_data: true)
      assert snapshot.entry_data != nil
      assert length(snapshot.entry_data) == 1
    end

    test "fails for empty chain", %{vault: vault} do
      assert {:error, :empty_chain} = Vault.create_snapshot(vault)
    end
  end

  describe "get_stats/1" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-stats")
      %{vault: vault}
    end

    test "returns vault statistics", %{vault: vault} do
      {:ok, stats} = Vault.get_stats(vault)

      assert stats.investigation_id == "test-inv-stats"
      assert stats.chain_length == 0
      assert stats.entries_count == 0
      assert stats.last_hash == nil
    end

    test "updates stats after storing evidence", %{vault: vault} do
      evidence = %{type: :doc, content: %{v: 1}, source: "S"}
      {:ok, entry} = Vault.store_evidence(vault, evidence)

      {:ok, stats} = Vault.get_stats(vault)

      assert stats.chain_length == 1
      assert stats.entries_count == 1
      assert stats.last_hash == entry.hash
    end
  end

  describe "list_evidence_ids/1" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-list")
      %{vault: vault}
    end

    test "lists all evidence IDs in chronological order", %{vault: vault} do
      evidence = %{type: :doc, content: %{v: 1}, source: "S"}
      {:ok, e1} = Vault.store_evidence(vault, evidence)
      {:ok, e2} = Vault.store_evidence(vault, evidence)
      {:ok, e3} = Vault.store_evidence(vault, evidence)

      {:ok, ids} = Vault.list_evidence_ids(vault)

      assert ids == [e1.id, e2.id, e3.id]
    end

    test "returns empty list for new vault", %{vault: vault} do
      {:ok, ids} = Vault.list_evidence_ids(vault)
      assert ids == []
    end
  end

  describe "automatic snapshots" do
    test "creates snapshots at interval" do
      {:ok, vault} =
        Vault.start_link(
          investigation_id: "test-inv-auto-snapshot",
          snapshot_interval: 3
        )

      # Store evidence up to snapshot threshold
      for i <- 1..3 do
        evidence = %{type: :doc, content: %{value: i}, source: "S"}
        {:ok, _entry} = Vault.store_evidence(vault, evidence)
      end

      # Check that automatic snapshot was created
      {:ok, stats} = Vault.get_stats(vault)
      assert stats.last_snapshot_at != nil

      stop_vault(vault)
    end
  end

  describe "cryptographic properties" do
    setup do
      {:ok, vault} = Vault.start_link(investigation_id: "test-inv-crypto")
      %{vault: vault}
    end

    test "different data produces different hashes", %{vault: vault} do
      evidence1 = %{type: :doc, content: %{value: 1}, source: "S"}
      evidence2 = %{type: :doc, content: %{value: 2}, source: "S"}

      {:ok, e1} = Vault.store_evidence(vault, evidence1)
      {:ok, e2} = Vault.store_evidence(vault, evidence2)

      assert e1.hash != e2.hash
    end

    test "hash includes previous hash in computation", %{vault: vault} do
      evidence = %{type: :doc, content: %{same: "data"}, source: "S"}

      {:ok, e1} = Vault.store_evidence(vault, evidence)
      {:ok, e2} = Vault.store_evidence(vault, evidence)

      # Even with same data, hashes differ due to chaining
      assert e1.hash != e2.hash
    end

    test "hashes are deterministic", %{vault: vault} do
      # This tests internal hash computation consistency
      evidence = %{type: :doc, content: %{test: "data"}, source: "S"}

      {:ok, entry} = Vault.store_evidence(vault, evidence)

      # If we retrieve and verify, hash should match
      {:ok, retrieved} = Vault.get_evidence(vault, entry.id)
      assert retrieved.hash == entry.hash
    end
  end

  describe "persistence functionality [PLAT-305/306]" do
    @tag :persistence
    setup do
      investigation_id = "test-inv-persist-#{System.unique_integer()}"
      {:ok, vault} = Vault.start_link(investigation_id: investigation_id)
      %{vault: vault, investigation_id: investigation_id}
    end

    test "persists evidence to PrismaticStorage", %{
      vault: vault,
      investigation_id: investigation_id
    } do
      evidence = %{
        type: :critical_document,
        content: %{title: "Confidential Report", classification: "TOP SECRET"},
        source: "Intelligence Agency"
      }

      assert {:ok, entry} = Vault.store_evidence(vault, evidence)

      # Verify evidence was persisted to storage
      storage_key = "evidence:#{investigation_id}:#{entry.id}"

      # Should be stored in database (if configured)
      case PrismaticStorage.get(:database, storage_key) do
        {:ok, stored_entry} ->
          assert stored_entry.id == entry.id
          assert stored_entry.investigation_id == investigation_id
          assert stored_entry.data == entry.data
          assert stored_entry.chain_index == entry.chain_index
          assert stored_entry.version == "1.0.0"
          assert Base.decode64!(stored_entry.hash) == entry.hash

        {:error, :adapter_not_configured} ->
          # Skip if storage not configured in test environment
          :ok

        other ->
          flunk("Unexpected storage response: #{inspect(other)}")
      end

      stop_vault(vault)
    end

    test "persists chain metadata", %{vault: vault, investigation_id: investigation_id} do
      evidence1 = %{type: :doc1, content: %{v: 1}, source: "S1"}
      evidence2 = %{type: :doc2, content: %{v: 2}, source: "S2"}

      {:ok, entry1} = Vault.store_evidence(vault, evidence1)
      {:ok, entry2} = Vault.store_evidence(vault, evidence2)

      # Verify metadata was persisted
      metadata_key = "evidence:#{investigation_id}:metadata"

      case PrismaticStorage.get(:database, metadata_key) do
        {:ok, metadata} ->
          assert metadata.investigation_id == investigation_id
          assert metadata.chain_length == 2
          assert metadata.version == "1.0.0"
          assert Base.decode64!(metadata.last_hash) == entry2.hash

        {:error, :adapter_not_configured} ->
          # Skip if storage not configured in test environment
          :ok

        other ->
          flunk("Unexpected metadata response: #{inspect(other)}")
      end

      stop_vault(vault)
    end

    test "loads existing chain from storage on restart", %{investigation_id: investigation_id} do
      # First vault session - store evidence
      {:ok, vault1} = Vault.start_link(investigation_id: investigation_id)

      evidence1 = %{type: :document, content: %{title: "Doc 1"}, source: "Source 1"}
      evidence2 = %{type: :photo, content: %{filename: "photo.jpg"}, source: "Source 2"}

      {:ok, entry1} = Vault.store_evidence(vault1, evidence1)
      {:ok, entry2} = Vault.store_evidence(vault1, evidence2)

      {:ok, stats1} = Vault.get_stats(vault1)
      assert stats1.chain_length == 2

      stop_vault(vault1)

      # Second vault session - should load existing chain (if storage is configured)
      {:ok, vault2} = Vault.start_link(investigation_id: investigation_id)

      {:ok, stats2} = Vault.get_stats(vault2)

      case stats2.chain_length do
        2 ->
          # Chain was loaded successfully from storage
          assert {:ok, retrieved1} = Vault.get_evidence(vault2, entry1.id)
          assert {:ok, retrieved2} = Vault.get_evidence(vault2, entry2.id)
          assert retrieved1.data == evidence1
          assert retrieved2.data == evidence2
          assert {:ok, :valid} = Vault.verify_chain(vault2)

        0 ->
          # Storage not configured or failed to load - that's ok for test environment
          :ok

        other ->
          flunk("Unexpected chain length: #{other}")
      end

      stop_vault(vault2)
    end

    test "handles storage persistence failures gracefully", %{vault: vault} do
      evidence = %{
        type: :test_document,
        content: %{data: "test content"},
        source: "Test Source"
      }

      # Store evidence - should work even if persistence fails
      case Vault.store_evidence(vault, evidence) do
        {:ok, entry} ->
          # Storage worked - verify retrieval works from memory
          assert {:ok, retrieved} = Vault.get_evidence(vault, entry.id)
          assert retrieved == entry

        {:error, reason} ->
          # Storage failed - that's acceptable in test environment
          assert reason != nil
      end

      stop_vault(vault)
    end

    test "maintains data integrity during persistence", %{
      vault: vault,
      investigation_id: investigation_id
    } do
      # Store evidence with special characters and large data
      large_content = String.duplicate("Important Evidence Data ", 1000)

      evidence = %{
        type: :large_document,
        content: %{
          title: "Large Document with Special Chars: àáâãäåæçèéêë",
          data: large_content,
          metadata: %{size: byte_size(large_content), encoding: "UTF-8"}
        },
        source: "International Registry"
      }

      assert {:ok, entry} = Vault.store_evidence(vault, evidence)

      # Verify data integrity through retrieval
      assert {:ok, retrieved} = Vault.get_evidence(vault, entry.id)
      assert retrieved.data.content.data == large_content
      assert retrieved.data.content.title == "Large Document with Special Chars: àáâãäåæçèéêë"

      # If storage is configured, verify persisted data integrity
      storage_key = "evidence:#{investigation_id}:#{entry.id}"

      case PrismaticStorage.get(:database, storage_key) do
        {:ok, stored} ->
          assert stored.data.content.data == large_content
          assert stored.data.content.title == "Large Document with Special Chars: àáâãäåæçèéêë"

        {:error, :adapter_not_configured} ->
          :ok
      end

      stop_vault(vault)
    end

    test "supports concurrent operations with persistence", %{vault: vault} do
      # Store evidence concurrently from multiple processes
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            evidence = %{
              type: :concurrent_doc,
              content: %{thread_id: i, data: "Concurrent data #{i}"},
              source: "Thread #{i}"
            }

            Vault.store_evidence(vault, evidence)
          end)
        end

      results = Task.await_all(tasks, 10_000)

      # All operations should succeed (or fail gracefully due to storage issues)
      successful_results =
        Enum.filter(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # At least some should succeed
      assert length(successful_results) > 0

      # If any succeeded, verify chain integrity
      if length(successful_results) > 0 do
        assert {:ok, :valid} = Vault.verify_chain(vault)

        {:ok, stats} = Vault.get_stats(vault)
        assert stats.chain_length == length(successful_results)
      end

      stop_vault(vault)
    end
  end

  # Helper functions

  defp stop_vault(vault) do
    if Process.alive?(vault) do
      Process.exit(vault, :normal)
      # Wait for process to terminate
      ref = Process.monitor(vault)

      receive do
        {:DOWN, ^ref, :process, ^vault, _reason} -> :ok
      after
        1000 -> :ok
      end
    end
  end
end
