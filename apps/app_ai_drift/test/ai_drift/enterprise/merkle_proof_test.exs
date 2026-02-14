defmodule AppAiDrift.Enterprise.MerkleProofTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.CryptoUtils

  describe "Merkle tree determinism proof" do
    test "builds Merkle root from 3 fixed SHA-512 hashes" do
      # Create three fixed SHA-512 hashes
      hash1 = :crypto.hash(:sha512, "leaf1") |> Base.encode16(case: :lower)
      hash2 = :crypto.hash(:sha512, "leaf2") |> Base.encode16(case: :lower)
      hash3 = :crypto.hash(:sha512, "leaf3") |> Base.encode16(case: :lower)

      # Build Merkle tree
      tree = CryptoUtils.build_merkle_tree([hash1, hash2, hash3])

      # Should have a root hash
      assert is_map(tree)
      assert Map.has_key?(tree, :root)
      assert is_binary(tree.root)

      # Root should be 128 characters (SHA-512 in hex)
      assert String.length(tree.root) == 128

      # Print actual SHA-512 hashes for verification
      IO.puts("\nMerkle Tree Test - 3 Fixed Hashes:")
      IO.puts("Leaf 1 SHA-512: #{String.slice(hash1, 0, 64)}...")
      IO.puts("Leaf 2 SHA-512: #{String.slice(hash2, 0, 64)}...")
      IO.puts("Leaf 3 SHA-512: #{String.slice(hash3, 0, 64)}...")
      IO.puts("Merkle Root: #{String.slice(tree.root, 0, 64)}...")
    end

    test "produces same root when run twice with same inputs" do
      # Create fixed hashes
      hashes = [
        :crypto.hash(:sha512, "data1") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "data2") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "data3") |> Base.encode16(case: :lower)
      ]

      # Build tree twice
      tree1 = CryptoUtils.build_merkle_tree(hashes)
      tree2 = CryptoUtils.build_merkle_tree(hashes)

      # Should produce identical roots
      assert tree1.root == tree2.root

      IO.puts("\nDeterminism Test:")
      IO.puts("First run root:  #{String.slice(tree1.root, 0, 64)}...")
      IO.puts("Second run root: #{String.slice(tree2.root, 0, 64)}...")
      IO.puts("Roots match: #{tree1.root == tree2.root}")
    end

    test "modifying one leaf changes the root" do
      # Original hashes
      original_hashes = [
        :crypto.hash(:sha512, "leaf1") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "leaf2") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "leaf3") |> Base.encode16(case: :lower)
      ]

      # Modified hashes (change middle leaf)
      modified_hashes = [
        :crypto.hash(:sha512, "leaf1") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "modified_leaf2") |> Base.encode16(case: :lower),
        :crypto.hash(:sha512, "leaf3") |> Base.encode16(case: :lower)
      ]

      # Build both trees
      original_tree = CryptoUtils.build_merkle_tree(original_hashes)
      modified_tree = CryptoUtils.build_merkle_tree(modified_hashes)

      # Roots should be different
      refute original_tree.root == modified_tree.root

      IO.puts("\nLeaf Modification Test:")
      IO.puts("Original root: #{String.slice(original_tree.root, 0, 64)}...")
      IO.puts("Modified root: #{String.slice(modified_tree.root, 0, 64)}...")
      IO.puts("Roots differ: #{original_tree.root != modified_tree.root}")
    end

    test "actual SHA-512 output verification" do
      # Verify we're getting real SHA-512 hashes
      input = "test data"
      hash = :crypto.hash(:sha512, input) |> Base.encode16(case: :lower)

      # SHA-512 produces exactly 64 bytes = 128 hex characters
      assert String.length(hash) == 128
      assert hash =~ ~r/^[0-9a-f]+$/

      # Known SHA-512 of "test data"
      expected =
        "0e1e21ecf105ec853d24d728867ad70613c21663a4693074b2a3619c1bd39d66b588c33723bb466c72424e80e3ca63c249078ab347bab9428500e7ee43059d0d"

      assert hash == expected

      IO.puts("\nSHA-512 Verification:")
      IO.puts("Input: '#{input}'")
      IO.puts("SHA-512: #{hash}")
      IO.puts("Length: #{String.length(hash)} characters")
    end
  end

  describe "Merkle tree implementation details" do
    test "handles empty list edge case" do
      tree = CryptoUtils.build_merkle_tree([])
      assert is_map(tree)
      assert tree.root == ""
      assert tree.tree.depth == 0
    end

    test "handles single hash edge case" do
      hash = :crypto.hash(:sha512, "single") |> Base.encode16(case: :lower)
      tree = CryptoUtils.build_merkle_tree([hash])

      assert is_map(tree)
      assert tree.root == hash
      assert tree.tree.depth == 1
    end

    test "builds proper binary tree structure" do
      # Test with power of 2 (4 leaves)
      hashes =
        Enum.map(1..4, fn i ->
          :crypto.hash(:sha512, "leaf#{i}") |> Base.encode16(case: :lower)
        end)

      tree = CryptoUtils.build_merkle_tree(hashes)

      # Should have depth of 3 (leaves -> level1 -> root)
      assert tree.tree.depth == 3
      assert length(tree.tree.leaves) == 4

      IO.puts("\nBinary Tree Structure (4 leaves):")
      IO.puts("Tree depth: #{tree.tree.depth}")
      IO.puts("Number of leaves: #{length(tree.tree.leaves)}")
      IO.puts("Root: #{String.slice(tree.root, 0, 64)}...")
    end
  end
end
