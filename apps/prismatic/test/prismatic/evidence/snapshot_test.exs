defmodule Prismatic.Evidence.SnapshotTest do
  @moduledoc """
  Comprehensive test suite for evidence snapshot system with Merkle trees.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{Snapshot, Vault}

  describe "create/3" do
    test "creates snapshot from chain" do
      chain = create_test_chain(5)

      assert {:ok, snapshot} = Snapshot.create("inv-test", chain)

      assert snapshot.id =~ "snapshot-"
      assert snapshot.investigation_id == "inv-test"
      assert snapshot.chain_length == 5
      assert snapshot.merkle_root != nil
      assert length(snapshot.entry_hashes) == 5
      assert snapshot.entry_data == nil
    end

    test "creates snapshot with full data" do
      chain = create_test_chain(3)

      assert {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      assert snapshot.entry_data != nil
      assert length(snapshot.entry_data) == 3
      assert Enum.all?(snapshot.entry_data, &is_map/1)
    end

    test "includes timestamp range" do
      chain = create_test_chain(5)

      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      assert snapshot.timestamp_range.from == List.first(chain).timestamp
      assert snapshot.timestamp_range.to == List.last(chain).timestamp
    end

    test "includes custom metadata" do
      chain = create_test_chain(2)

      metadata = %{
        case_number: "CASE-001",
        investigator: "John Doe"
      }

      {:ok, snapshot} = Snapshot.create("inv-test", chain, metadata: metadata)

      assert snapshot.metadata.case_number == "CASE-001"
      assert snapshot.metadata.investigator == "John Doe"
    end

    test "fails for empty chain" do
      assert {:error, :empty_chain} = Snapshot.create("inv-test", [])
    end

    test "fails for invalid chain" do
      invalid_chain = [
        %{
          id: "1",
          data: %{},
          hash: <<0::512>>,
          previous_hash: nil,
          timestamp: DateTime.utc_now(),
          chain_index: 0
        },
        # Missing required field
        %{id: "2", data: %{}}
      ]

      assert {:error, _reason} = Snapshot.create("inv-test", invalid_chain)
    end
  end

  describe "verify/1" do
    test "verifies valid snapshot" do
      chain = create_test_chain(5)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      assert {:ok, :valid} = Snapshot.verify(snapshot)
    end

    test "detects tampering with merkle root" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      # Tamper with merkle root
      tampered = %{snapshot | merkle_root: <<0::512>>}

      assert {:error, {:merkle_root_mismatch, _details}} = Snapshot.verify(tampered)
    end

    test "detects chain length mismatch" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      # Tamper with chain length
      tampered = %{snapshot | chain_length: 5}

      assert {:error, :chain_length_mismatch} = Snapshot.verify(tampered)
    end

    test "detects data length mismatch when full data included" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      # Remove one data entry
      tampered = %{snapshot | entry_data: Enum.take(snapshot.entry_data, 2)}

      assert {:error, :data_length_mismatch} = Snapshot.verify(tampered)
    end
  end

  describe "generate_inclusion_proof/2" do
    test "generates proof for entry in snapshot with full data" do
      chain = create_test_chain(5)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      entry_id = Enum.at(chain, 2).id

      assert {:ok, proof} = Snapshot.generate_inclusion_proof(snapshot, entry_id)

      assert proof.entry_id == entry_id
      assert proof.entry_hash != nil
      assert proof.merkle_root == snapshot.merkle_root
      assert is_list(proof.merkle_path)
      assert proof.proof_valid == true
    end

    test "returns error when entry not found" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      assert {:error, {:entry_not_found, "non-existent"}} =
               Snapshot.generate_inclusion_proof(snapshot, "non-existent")
    end

    test "returns error when snapshot lacks full data" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: false)

      entry_id = List.first(chain).id

      assert {:error, :not_found} = Snapshot.generate_inclusion_proof(snapshot, entry_id)
    end
  end

  describe "verify_inclusion_proof/1" do
    test "verifies valid inclusion proof" do
      chain = create_test_chain(5)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      entry_id = Enum.at(chain, 2).id
      {:ok, proof} = Snapshot.generate_inclusion_proof(snapshot, entry_id)

      assert {:ok, :valid} = Snapshot.verify_inclusion_proof(proof)
    end

    test "detects invalid proof" do
      invalid_proof = %{
        entry_id: "test",
        entry_hash: <<0::512>>,
        merkle_path: [],
        merkle_root: <<1::512>>,
        proof_valid: false
      }

      assert {:error, :invalid_proof} = Snapshot.verify_inclusion_proof(invalid_proof)
    end
  end

  describe "to_json/2 and from_json/1" do
    test "serializes and deserializes snapshot" do
      chain = create_test_chain(3)
      {:ok, original} = Snapshot.create("inv-test", chain)

      json = Snapshot.to_json(original)
      {:ok, deserialized} = Snapshot.from_json(json)

      assert deserialized.id == original.id
      assert deserialized.investigation_id == original.investigation_id
      assert deserialized.chain_length == original.chain_length
      assert deserialized.merkle_root == original.merkle_root
    end

    test "pretty prints JSON" do
      chain = create_test_chain(2)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      json = Snapshot.to_json(snapshot, pretty: true)

      assert String.contains?(json, "\n")
      assert String.contains?(json, "  ")
    end

    test "encodes binary data as hex" do
      chain = create_test_chain(2)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      json = Snapshot.to_json(snapshot, include_binary_as_hex: true)

      assert String.contains?(json, "merkle_root")
      # Should contain hex-encoded data
      assert json =~ ~r/[0-9A-F]{128}/
    end
  end

  describe "prepare_timestamp_request/1" do
    test "prepares binary for timestamping" do
      chain = create_test_chain(3)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      request = Snapshot.prepare_timestamp_request(snapshot)

      assert is_binary(request)
      assert byte_size(request) > 0

      # Should be deserializable
      assert match?(%{snapshot_id: _, merkle_root: _}, :erlang.binary_to_term(request))
    end

    test "timestamp request is deterministic" do
      chain = create_test_chain(2)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      request1 = Snapshot.prepare_timestamp_request(snapshot)
      request2 = Snapshot.prepare_timestamp_request(snapshot)

      assert request1 == request2
    end
  end

  describe "attach_timestamp/2" do
    test "attaches external timestamp to snapshot" do
      chain = create_test_chain(2)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      timestamp_response = "RFC3161-TIMESTAMP-RESPONSE"

      {:ok, certified} = Snapshot.attach_timestamp(snapshot, timestamp_response)

      assert certified.metadata.external_timestamp.response == timestamp_response
      assert certified.metadata.external_timestamp.attached_at != nil
    end
  end

  describe "get_stats/1" do
    test "returns snapshot statistics" do
      chain = create_test_chain(10)
      {:ok, snapshot} = Snapshot.create("inv-test", chain)

      stats = Snapshot.get_stats(snapshot)

      assert stats.id == snapshot.id
      assert stats.entries_count == 10
      assert stats.has_full_data == false
      assert stats.size_bytes > 0
      assert stats.time_span_seconds >= 0
    end

    test "indicates when full data included" do
      chain = create_test_chain(5)
      {:ok, snapshot} = Snapshot.create("inv-test", chain, include_data: true)

      stats = Snapshot.get_stats(snapshot)

      assert stats.has_full_data == true
    end
  end

  describe "merkle tree properties" do
    test "different chains produce different merkle roots" do
      chain1 = create_test_chain(3)
      chain2 = create_test_chain_different_data(3)

      {:ok, snapshot1} = Snapshot.create("inv-test", chain1)
      {:ok, snapshot2} = Snapshot.create("inv-test", chain2)

      assert snapshot1.merkle_root != snapshot2.merkle_root
    end

    test "same chain produces same merkle root" do
      chain = create_test_chain(5)

      {:ok, snapshot1} = Snapshot.create("inv-test", chain)
      {:ok, snapshot2} = Snapshot.create("inv-test", chain)

      assert snapshot1.merkle_root == snapshot2.merkle_root
    end

    test "changing one entry changes merkle root" do
      chain = create_test_chain(5)
      {:ok, snapshot1} = Snapshot.create("inv-test", chain)

      # Modify one entry
      modified_chain =
        List.update_at(chain, 2, fn entry ->
          %{entry | data: %{modified: true}}
        end)

      {:ok, snapshot2} = Snapshot.create("inv-test", modified_chain)

      assert snapshot1.merkle_root != snapshot2.merkle_root
    end

    test "merkle root changes with different hash ordering" do
      # Create chain with specific ordering
      chain1 = create_test_chain(4)

      # Create chain with reversed data (different hashes)
      chain2 = Enum.reverse(create_test_chain_different_data(4))

      {:ok, snapshot1} = Snapshot.create("inv-test", chain1)
      {:ok, snapshot2} = Snapshot.create("inv-test", chain2)

      # Different hash ordering should produce different root
      assert snapshot1.merkle_root != snapshot2.merkle_root
    end
  end

  describe "integration with Vault" do
    test "creates snapshot from Vault chain" do
      {:ok, vault} = Vault.start_link(investigation_id: "test-snap-vault")

      # Store evidence
      for i <- 1..5 do
        evidence = %{
          type: :document,
          content: %{page: i},
          source: "Registry"
        }

        {:ok, _entry} = Vault.store_evidence(vault, evidence)
      end

      # Create snapshot
      {:ok, snapshot} = Vault.create_snapshot(vault)

      assert snapshot.chain_length == 5
      assert Snapshot.verify(snapshot) == {:ok, :valid}

      stop_vault(vault)
    end
  end

  # Helper Functions

  defp create_test_chain(length) do
    Enum.reduce(1..length, [], fn i, acc ->
      previous_entry = List.last(acc)
      previous_hash = if previous_entry, do: previous_entry.hash, else: nil
      entry = create_test_entry(length(acc), previous_hash, %{index: i})
      acc ++ [entry]
    end)
  end

  defp create_test_chain_different_data(length) do
    Enum.reduce(1..length, [], fn i, acc ->
      previous_entry = List.last(acc)
      previous_hash = if previous_entry, do: previous_entry.hash, else: nil
      entry = create_test_entry(length(acc), previous_hash, %{different: i * 10})
      acc ++ [entry]
    end)
  end

  defp create_test_entry(index, previous_hash, content) do
    timestamp = DateTime.utc_now() |> DateTime.add(index, :second)
    data = %{type: :test, content: content, source: "Test"}

    hash = compute_test_hash(data, previous_hash, timestamp)

    %{
      id: "test-evidence-#{index}-#{:erlang.unique_integer([:positive])}",
      data: data,
      hash: hash,
      previous_hash: previous_hash,
      timestamp: timestamp,
      chain_index: index,
      metadata: %{}
    }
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
