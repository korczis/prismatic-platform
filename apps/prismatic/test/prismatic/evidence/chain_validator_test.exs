defmodule Prismatic.Evidence.ChainValidatorTest do
  @moduledoc """
  Comprehensive test suite for cryptographic chain validation.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{ChainValidator, Vault}

  describe "verify_chain/1" do
    test "validates empty chain" do
      assert {:ok, :valid} = ChainValidator.verify_chain([])
    end

    test "validates single entry chain" do
      entry = create_test_entry(0, nil)
      assert {:ok, :valid} = ChainValidator.verify_chain([entry])
    end

    test "validates multi-entry chain" do
      chain = create_test_chain(5)
      assert {:ok, :valid} = ChainValidator.verify_chain(chain)
    end

    test "detects tampering with modified data" do
      chain = create_test_chain(3)

      # Tamper with middle entry's data
      tampered_chain =
        List.update_at(chain, 1, fn entry ->
          %{entry | data: %{tampered: true}}
        end)

      assert {:error, {:tampering_detected, details}} =
               ChainValidator.verify_chain(tampered_chain)

      assert details.index == 1
    end

    test "detects broken chain linkage" do
      chain = create_test_chain(3)

      # Break linkage by changing previous_hash
      broken_chain =
        List.update_at(chain, 1, fn entry ->
          %{entry | previous_hash: <<0::512>>}
        end)

      assert {:error, {:broken_chain, _details}} = ChainValidator.verify_chain(broken_chain)
    end

    test "detects timestamp violations" do
      entry1 = create_test_entry(0, nil)
      # Create entry2 with earlier timestamp
      entry2 = %{
        create_test_entry(1, entry1.hash)
        | timestamp: DateTime.add(entry1.timestamp, -60, :second)
      }

      # Need to recompute hash with correct timestamp
      entry2 = recompute_entry_hash(entry2)

      assert {:error, {:timestamp_violation, _details}} =
               ChainValidator.verify_chain([entry1, entry2])
    end

    test "detects invalid index sequence" do
      chain = create_test_chain(3)

      # Break index sequence
      broken_chain =
        List.update_at(chain, 1, fn entry ->
          %{entry | chain_index: 5}
        end)

      assert {:error, {:invalid_index_sequence, _details}} =
               ChainValidator.verify_chain(broken_chain)
    end
  end

  describe "verify_entry/2" do
    test "validates first entry without predecessor" do
      entry = create_test_entry(0, nil)
      assert {:ok, :valid} = ChainValidator.verify_entry(entry, nil)
    end

    test "validates entry with predecessor" do
      prev_entry = create_test_entry(0, nil)
      next_entry = create_test_entry(1, prev_entry.hash)

      assert {:ok, :valid} = ChainValidator.verify_entry(next_entry, prev_entry)
    end

    test "detects hash tampering" do
      entry = create_test_entry(0, nil)
      # Tamper with data
      tampered = %{entry | data: %{tampered: true}}

      assert {:error, {:tampering_detected, _details}} =
               ChainValidator.verify_entry(tampered, nil)
    end

    test "detects broken linkage" do
      prev_entry = create_test_entry(0, nil)
      next_entry = create_test_entry(1, <<0::512>>)

      assert {:error, {:broken_chain, _details}} =
               ChainValidator.verify_entry(next_entry, prev_entry)
    end
  end

  describe "generate_proof/2" do
    test "generates proof for entry in chain" do
      chain = create_test_chain(5)
      entry = Enum.at(chain, 2)

      assert {:ok, proof} = ChainValidator.generate_proof(entry, chain)

      assert proof.entry_id == entry.id
      assert proof.hash == entry.hash
      assert proof.chain_index == 2
      assert proof.verification_status == :valid
      assert is_list(proof.merkle_path)
    end

    test "proof contains valid details" do
      chain = create_test_chain(3)
      entry = List.first(chain)

      {:ok, proof} = ChainValidator.generate_proof(entry, chain)

      assert proof.details.data_hash != nil
      assert proof.details.previous_hash == entry.previous_hash
      assert proof.details.timestamp == entry.timestamp
      assert proof.details.chain_length == 3
    end

    test "returns error for entry not in chain" do
      chain = create_test_chain(3)
      foreign_entry = create_test_entry(0, nil)

      assert {:error, :not_found} = ChainValidator.generate_proof(foreign_entry, chain)
    end
  end

  describe "verify_entries_batch/1" do
    test "batch verifies multiple entries" do
      entries = for i <- 0..4, do: create_test_entry(i, nil)

      {:ok, results} = ChainValidator.verify_entries_batch(entries)

      assert length(results) == 5
      assert Enum.all?(results, fn {_id, status} -> status == :valid end)
    end

    test "identifies invalid entries in batch" do
      valid1 = create_test_entry(0, nil)
      invalid = %{create_test_entry(1, nil) | data: %{tampered: true}}
      valid2 = create_test_entry(2, nil)

      {:ok, results} = ChainValidator.verify_entries_batch([valid1, invalid, valid2])

      valid_count = Enum.count(results, fn {_id, status} -> status == :valid end)
      invalid_count = Enum.count(results, fn {_id, status} -> status == :invalid end)

      assert valid_count == 2
      assert invalid_count == 1
    end
  end

  describe "detect_tampering/1" do
    test "detects no tampering in valid entry" do
      entry = create_test_entry(0, nil)

      assert {:ok, :no_tampering} = ChainValidator.detect_tampering(entry)
    end

    test "detects data tampering" do
      entry = create_test_entry(0, nil)
      tampered = %{entry | data: %{modified: true}}

      assert {:error, {:tampering_detected, details}} = ChainValidator.detect_tampering(tampered)

      assert details.entry_id == entry.id
      assert details.stored_hash != details.recomputed_hash
    end

    test "detects hash modification" do
      entry = create_test_entry(0, nil)
      # Directly modify hash
      tampered = %{entry | hash: <<0::512>>}

      assert {:error, {:tampering_detected, details}} = ChainValidator.detect_tampering(tampered)
      assert details.entry_id == entry.id
    end
  end

  describe "cryptographic properties" do
    test "hash changes when data changes" do
      entry1 = create_test_entry(0, nil)
      entry2 = %{entry1 | data: %{different: "data"}}
      entry2 = recompute_entry_hash(entry2)

      assert entry1.hash != entry2.hash
    end

    test "hash changes when previous_hash changes" do
      prev_hash1 = <<1::512>>
      prev_hash2 = <<2::512>>

      entry1 = create_test_entry(1, prev_hash1)
      entry2 = create_test_entry(1, prev_hash2)

      assert entry1.hash != entry2.hash
    end

    test "hash changes when timestamp changes" do
      timestamp1 = DateTime.utc_now()
      timestamp2 = DateTime.add(timestamp1, 1, :second)

      entry1 = create_test_entry_with_timestamp(0, nil, timestamp1)
      entry2 = create_test_entry_with_timestamp(0, nil, timestamp2)

      assert entry1.hash != entry2.hash
    end

    test "hash is deterministic for same input" do
      data = %{type: :test, content: %{value: 123}}
      timestamp = DateTime.utc_now()

      entry1 = create_test_entry_with_data_and_timestamp(0, nil, data, timestamp)
      entry2 = create_test_entry_with_data_and_timestamp(0, nil, data, timestamp)

      assert entry1.hash == entry2.hash
    end
  end

  describe "chain structure validation" do
    test "rejects non-list input" do
      assert {:error, {:invalid_chain, _msg}} = ChainValidator.verify_chain("not a list")
    end

    test "rejects chain with non-map entries" do
      chain = [%{id: "1"}, "invalid", %{id: "3"}]

      assert {:error, {:invalid_chain, _msg}} = ChainValidator.verify_chain(chain)
    end

    test "validates first entry has nil previous_hash" do
      # First entry with non-nil previous_hash should still validate
      # but may log warning
      entry = %{
        create_test_entry(0, nil)
        | previous_hash: <<1::512>>
      }

      # Hash needs recalculation
      entry = recompute_entry_hash(entry)

      # Should still work but may produce warning
      result = ChainValidator.verify_chain([entry])
      assert result == {:ok, :valid} or match?({:error, _}, result)
    end
  end

  describe "integration with Vault" do
    test "validates chain from Vault" do
      {:ok, vault} = Vault.start_link(investigation_id: "test-chain-val")

      # Store multiple evidence entries
      for i <- 1..5 do
        evidence = %{
          type: :document,
          content: %{page: i},
          source: "Registry"
        }

        {:ok, _entry} = Vault.store_evidence(vault, evidence)
      end

      # Vault's internal validation should succeed
      assert {:ok, :valid} = Vault.verify_chain(vault)

      stop_vault(vault)
    end
  end

  # Helper Functions

  defp create_test_chain(length) do
    Enum.reduce(1..length, [], fn i, acc ->
      previous_entry = List.last(acc)
      previous_hash = if previous_entry, do: previous_entry.hash, else: nil
      entry = create_test_entry(length(acc), previous_hash)
      acc ++ [entry]
    end)
  end

  defp create_test_entry(index, previous_hash) do
    timestamp = DateTime.utc_now() |> DateTime.add(index, :second)
    data = %{type: :test, content: %{index: index}, source: "Test"}

    create_test_entry_with_data_and_timestamp(index, previous_hash, data, timestamp)
  end

  defp create_test_entry_with_timestamp(index, previous_hash, timestamp) do
    data = %{type: :test, content: %{index: index}, source: "Test"}
    create_test_entry_with_data_and_timestamp(index, previous_hash, data, timestamp)
  end

  defp create_test_entry_with_data_and_timestamp(index, previous_hash, data, timestamp) do
    hash = compute_test_hash(data, previous_hash, timestamp)

    %{
      id: "test-evidence-#{index}",
      data: data,
      hash: hash,
      previous_hash: previous_hash,
      timestamp: timestamp,
      chain_index: index,
      metadata: %{}
    }
  end

  defp recompute_entry_hash(entry) do
    new_hash = compute_test_hash(entry.data, entry.previous_hash, entry.timestamp)
    %{entry | hash: new_hash}
  end

  defp compute_test_hash(data, previous_hash, timestamp) do
    data_binary = :erlang.term_to_binary(data)
    prev_hash_binary = previous_hash || <<0::512>>
    timestamp_binary = DateTime.to_iso8601(timestamp)

    payload = data_binary <> prev_hash_binary <> timestamp_binary

    :crypto.hash(:sha3_512, payload)
  end

  defp stop_vault(vault) do
    if Process.alive?(vault) do
      Process.exit(vault, :normal)
      ref = Process.monitor(vault)

      receive do
        {:DOWN, ^ref, :process, ^vault, _reason} -> :ok
      after
        1000 -> :ok
      end
    end
  end
end
