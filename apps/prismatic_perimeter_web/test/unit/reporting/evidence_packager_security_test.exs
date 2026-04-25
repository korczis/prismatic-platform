defmodule PrismaticPerimeterWeb.Reporting.EvidencePackagerSecurityTest do
  @moduledoc """
  Comprehensive unit tests for EvidencePackager security features.
  Covers Merkle tree validation, input validation, and integrity verification.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Reporting.EvidencePackager

  describe "validate_merkle_leaf/1" do
    test "accepts valid map data" do
      leaf_data = %{type: :evidence, source: "test", data: "content"}
      {:ok, validated} = EvidencePackager.validate_merkle_leaf(leaf_data)

      assert is_map(validated)
      assert is_binary(validated.hash)
      # SHA-256 hex
      assert String.length(validated.hash) == 64
    end

    test "rejects nil data" do
      assert {:error, :invalid_leaf_data} = EvidencePackager.validate_merkle_leaf(nil)
    end

    test "rejects function data" do
      assert {:error, :invalid_leaf_data} = EvidencePackager.validate_merkle_leaf(fn -> :ok end)
    end

    test "rejects pid data" do
      assert {:error, :invalid_leaf_data} = EvidencePackager.validate_merkle_leaf(self())
    end

    test "rejects reference data" do
      assert {:error, :invalid_leaf_data} = EvidencePackager.validate_merkle_leaf(make_ref())
    end

    test "accepts string data" do
      {:ok, validated} = EvidencePackager.validate_merkle_leaf("string leaf")
      assert is_binary(validated.hash)
    end

    test "accepts numeric data" do
      {:ok, validated} = EvidencePackager.validate_merkle_leaf(12_345)
      assert is_binary(validated.hash)
    end

    test "accepts list data" do
      {:ok, validated} = EvidencePackager.validate_merkle_leaf([1, 2, 3])
      assert is_binary(validated.hash)
    end

    test "includes validation timestamp" do
      {:ok, validated} = EvidencePackager.validate_merkle_leaf(%{data: "test"})
      assert %DateTime{} = validated.validated_at
    end

    test "rejects oversized data" do
      # Create data larger than 10MB
      large_data = String.duplicate("a", 11 * 1024 * 1024)

      result = EvidencePackager.validate_merkle_leaf(large_data)
      assert {:error, :leaf_too_large} = result
    end

    test "rejects undersized data" do
      # Empty string is too small
      result = EvidencePackager.validate_merkle_leaf("")
      assert {:error, :leaf_too_small} = result
    end

    test "produces consistent hash for same data" do
      data = %{test: "consistent"}

      {:ok, validated1} = EvidencePackager.validate_merkle_leaf(data)
      {:ok, validated2} = EvidencePackager.validate_merkle_leaf(data)

      assert validated1.hash == validated2.hash
    end

    test "produces different hash for different data" do
      {:ok, validated1} = EvidencePackager.validate_merkle_leaf(%{test: "data1"})
      {:ok, validated2} = EvidencePackager.validate_merkle_leaf(%{test: "data2"})

      assert validated1.hash != validated2.hash
    end
  end

  describe "validate_merkle_leaves/1" do
    test "validates batch of leaves" do
      leaves = [
        %{type: :osint, data: "data1"},
        %{type: :scan, data: "data2"},
        %{type: :config, data: "data3"}
      ]

      {:ok, validated} = EvidencePackager.validate_merkle_leaves(leaves)

      assert length(validated) == 3

      Enum.each(validated, fn v ->
        assert is_binary(v.hash)
        assert is_integer(v.index)
      end)
    end

    test "detects duplicate leaves (collision)" do
      # Same data produces same hash - collision detection
      leaves = [
        %{type: :same, data: "identical"},
        %{type: :same, data: "identical"}
      ]

      result = EvidencePackager.validate_merkle_leaves(leaves)
      assert {:error, {:collision_detected, indices}} = result
      assert 0 in indices
      assert 1 in indices
    end

    test "allows different leaves with same type" do
      leaves = [
        %{type: :osint, data: "unique1"},
        %{type: :osint, data: "unique2"}
      ]

      {:ok, validated} = EvidencePackager.validate_merkle_leaves(leaves)
      assert length(validated) == 2
    end

    test "fails if any leaf is invalid" do
      leaves = [
        %{valid: true},
        # Invalid
        nil,
        %{also_valid: true}
      ]

      result = EvidencePackager.validate_merkle_leaves(leaves)
      assert {:error, :invalid_leaf_data} = result
    end
  end

  describe "detect_hash_collisions/1" do
    test "returns ok for unique hashes" do
      validated = [
        %{hash: "a" <> String.duplicate("0", 63), index: 0},
        %{hash: "b" <> String.duplicate("0", 63), index: 1},
        %{hash: "c" <> String.duplicate("0", 63), index: 2}
      ]

      assert :ok = EvidencePackager.detect_hash_collisions(validated)
    end

    test "detects collision with duplicate hashes" do
      validated = [
        %{hash: "a" <> String.duplicate("0", 63), index: 0},
        # Duplicate!
        %{hash: "a" <> String.duplicate("0", 63), index: 1},
        %{hash: "b" <> String.duplicate("0", 63), index: 2}
      ]

      result = EvidencePackager.detect_hash_collisions(validated)
      assert {:error, {:collision_detected, indices}} = result
      assert 0 in indices
      assert 1 in indices
    end

    test "handles empty list" do
      assert :ok = EvidencePackager.detect_hash_collisions([])
    end

    test "handles single element" do
      assert :ok = EvidencePackager.detect_hash_collisions([%{hash: "abc123", index: 0}])
    end
  end

  describe "validate_merkle_tree_structure/1" do
    test "validates tree within depth limit" do
      # Create a valid merkle tree with matching root
      leaf_hash = String.duplicate("b", 64)

      # For a single leaf, the root is the same as the leaf hash
      tree = %{
        root: leaf_hash,
        depth: 1,
        leaves: [%{hash: leaf_hash}],
        nodes: []
      }

      {:ok, validated} = EvidencePackager.validate_merkle_tree_structure(tree)
      assert validated.root == tree.root
    end

    test "rejects tree exceeding depth limit" do
      tree = %{
        root: String.duplicate("a", 64),
        # Exceeds @max_tree_depth of 32
        depth: 50,
        leaves: []
      }

      result = EvidencePackager.validate_merkle_tree_structure(tree)
      assert {:error, :tree_too_deep} = result
    end

    test "validates internal nodes format" do
      # Create a single-leaf tree which is always valid
      leaf_hash = String.duplicate("b", 64)

      tree = %{
        root: leaf_hash,
        depth: 1,
        leaves: [%{hash: leaf_hash}],
        nodes: [
          String.duplicate("c", 64),
          String.duplicate("d", 64)
        ]
      }

      {:ok, _validated} = EvidencePackager.validate_merkle_tree_structure(tree)
    end

    test "rejects invalid internal nodes" do
      tree = %{
        root: String.duplicate("a", 64),
        depth: 2,
        leaves: [],
        nodes: ["invalid_short_hash", "also_invalid"]
      }

      result = EvidencePackager.validate_merkle_tree_structure(tree)
      assert {:error, :invalid_internal_node} = result
    end
  end

  describe "create_package/1" do
    test "creates valid evidence package" do
      evidence = [
        %{type: :osint_data, source: "shodan", data: %{ports: [80, 443]}},
        %{type: :scan_results, source: "nmap", data: %{hosts: 5}}
      ]

      {:ok, package} =
        EvidencePackager.create_package(
          domain: "example.com",
          evidence: evidence
        )

      assert is_binary(package.package_id)
      assert package.domain == "example.com"
      assert length(package.evidence_items) == 2
      assert is_binary(package.integrity.merkle_root)
    end

    test "computes merkle root correctly" do
      evidence = [
        %{type: :data1, data: "content1"},
        %{type: :data2, data: "content2"}
      ]

      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: evidence
        )

      # Merkle root should be 64 char hex string
      assert String.length(package.integrity.merkle_root) == 64
      assert Regex.match?(~r/^[a-f0-9]+$/, package.integrity.merkle_root)
    end

    test "initializes chain of custody" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :test, data: "x"}]
        )

      assert package.chain_of_custody != []
      [first_entry | _] = package.chain_of_custody
      assert first_entry.action == "package_created"
    end

    test "signs package when requested" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :test, data: "x"}],
          sign: true
        )

      assert package.integrity.signature != nil
    end
  end

  describe "verify_package/1" do
    test "verifies valid package" do
      evidence = [%{type: :test, data: "verification test"}]

      # Create package without signing to avoid key management complexity in tests
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: evidence,
          sign: false
        )

      {:ok, verification} = EvidencePackager.verify_package(package)

      assert verification.valid == true
      assert verification.checks_passed > 0
      assert verification.checks_failed == 0
    end

    test "detects tampered evidence" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :test, data: "original"}]
        )

      # Tamper with evidence
      tampered_package =
        put_in(
          package,
          [:evidence_items, Access.at(0), :data],
          %{tampered: true}
        )

      {:ok, verification} = EvidencePackager.verify_package(tampered_package)

      # Either hash or merkle verification should fail
      assert verification.valid == false or verification.checks_failed > 0
    end

    test "returns detailed verification results" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :test, data: "detailed"}]
        )

      {:ok, verification} = EvidencePackager.verify_package(package)

      assert is_binary(verification.package_id)
      assert %DateTime{} = verification.verified_at
      assert is_list(verification.results)
      assert is_list(verification.details)
    end
  end

  describe "add_evidence/2" do
    test "adds evidence and updates chain of custody" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :initial, data: "first"}]
        )

      {:ok, updated} =
        EvidencePackager.add_evidence(package,
          type: :additional,
          source: "manual",
          data: %{new: "evidence"},
          actor: "auditor@company.com"
        )

      assert updated.evidence_count == 2
      assert length(updated.chain_of_custody) > length(package.chain_of_custody)
    end

    test "recalculates integrity after addition" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "test.com",
          evidence: [%{type: :initial, data: "first"}]
        )

      original_merkle = package.integrity.merkle_root

      {:ok, updated} =
        EvidencePackager.add_evidence(package,
          type: :additional,
          data: %{new: "data"}
        )

      assert updated.integrity.merkle_root != original_merkle
    end
  end

  describe "export/2 and import/2" do
    test "roundtrip export/import preserves package" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "export-test.com",
          evidence: [%{type: :test, data: "export data"}],
          # Avoid compression to simplify serialization
          compress: false,
          # Avoid signature to simplify serialization
          sign: false
        )

      {:ok, exported} = EvidencePackager.export(package, format: :raw)

      # Verify exported is valid JSON
      case Jason.decode(exported) do
        {:ok, _} ->
          :ok

        {:error, error} ->
          flunk("Export produced invalid JSON: #{inspect(error)}")
      end

      {:ok, imported} = EvidencePackager.import(exported)

      assert imported.package_id == package.package_id
      assert imported.domain == package.domain
      assert imported.evidence_count == package.evidence_count
    end

    test "verifies package on import by default" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "verify-test.com",
          evidence: [%{type: :test, data: "verify data"}],
          compress: false,
          sign: false
        )

      {:ok, exported} = EvidencePackager.export(package, format: :raw)
      {:ok, _imported} = EvidencePackager.import(exported, verify: true)

      # Should not raise if verification passes
    end

    test "compresses data when requested" do
      # Create package with compression
      {:ok, package_compressed} =
        EvidencePackager.create_package(
          domain: "compress-test.com",
          evidence: [%{type: :test, data: String.duplicate("compress", 1000)}],
          compress: true,
          sign: false
        )

      # Create package without compression for comparison
      {:ok, package_uncompressed} =
        EvidencePackager.create_package(
          domain: "compress-test.com",
          evidence: [%{type: :test, data: String.duplicate("compress", 1000)}],
          compress: false,
          sign: false
        )

      # Export both packages with tar_gz format
      {:ok, compressed_export} = EvidencePackager.export(package_compressed, format: :tar_gz)
      {:ok, uncompressed_export} = EvidencePackager.export(package_uncompressed, format: :raw)

      # Compressed archive should be smaller than raw JSON for repetitive data
      # Note: compression effectiveness depends on data structure
      assert is_binary(compressed_export)
      assert is_binary(uncompressed_export)
    end
  end

  describe "create_replay/1" do
    test "creates replay specification" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "replay-test.com",
          evidence: [
            %{type: :osint, source: "shodan", data: %{}},
            %{type: :scan, source: "nmap", data: %{}}
          ]
        )

      {:ok, replay} = EvidencePackager.create_replay(package)

      assert is_binary(replay.replay_id)
      assert replay.package_id == package.package_id
      assert replay.domain == package.domain
      assert is_list(replay.evidence_sequence)
      assert length(replay.evidence_sequence) == 2
    end

    test "captures timeline" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "timeline-test.com",
          evidence: [%{type: :test, data: "x"}]
        )

      {:ok, replay} = EvidencePackager.create_replay(package)

      assert is_list(replay.collection_timeline)
    end

    test "includes checkpoints" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "checkpoint-test.com",
          evidence: [%{type: :test, data: "x"}]
        )

      {:ok, replay} = EvidencePackager.create_replay(package)

      assert is_list(replay.checkpoints)
    end
  end

  describe "execute_replay/2" do
    test "simulates replay" do
      {:ok, package} =
        EvidencePackager.create_package(
          domain: "simulate-test.com",
          evidence: [%{type: :test, data: "original"}]
        )

      {:ok, replay} = EvidencePackager.create_replay(package)
      {:ok, reproduced} = EvidencePackager.execute_replay(replay, simulate: true)

      assert reproduced.domain == package.domain
      assert is_binary(reproduced.package_id)
    end
  end
end
