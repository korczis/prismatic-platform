defmodule AppAiDrift.Enterprise.CryptoUtilsTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.CryptoUtils

  describe "sha512_hash/1" do
    test "generates 128-character hex string" do
      result = CryptoUtils.sha512_hash(%{test: "input"})

      assert String.length(result) == 128
      assert result =~ ~r/^[0-9a-f]+$/
    end

    test "produces deterministic output" do
      input = %{data: "deterministic test data"}

      hash1 = CryptoUtils.sha512_hash(input)
      hash2 = CryptoUtils.sha512_hash(input)

      assert hash1 == hash2
    end

    test "different inputs produce different hashes" do
      hash1 = CryptoUtils.sha512_hash(%{input: 1})
      hash2 = CryptoUtils.sha512_hash(%{input: 2})

      refute hash1 == hash2
    end

    test "handles map data correctly" do
      map_data = %{a: 1, b: 2, c: 3}
      result = CryptoUtils.sha512_hash(map_data)

      assert String.length(result) == 128
      assert is_binary(result)
    end

    test "empty map produces valid hash" do
      result = CryptoUtils.sha512_hash(%{})

      assert String.length(result) == 128
      # Hash of canonical empty map {}
      assert is_binary(result)
    end
  end

  describe "build_merkle_tree/1" do
    test "builds deterministic Merkle tree from hashes" do
      hashes = [
        "abc123",
        "def456",
        "ghi789"
      ]

      tree = CryptoUtils.build_merkle_tree(hashes)

      # Should return a map with root and tree structure
      assert is_map(tree)
      assert Map.has_key?(tree, :root)
      assert Map.has_key?(tree, :tree)
    end

    test "empty list returns valid structure" do
      tree = CryptoUtils.build_merkle_tree([])
      assert is_map(tree)
      assert tree.root == ""
    end

    test "single hash returns root" do
      tree = CryptoUtils.build_merkle_tree(["single"])
      assert is_map(tree)
      assert tree.root == "single"
    end
  end

  describe "Merkle tree properties" do
    test "Merkle root changes when any leaf changes" do
      # Verify that changing any leaf results in a different root hash
      hashes1 = ["hash1", "hash2", "hash3"]
      hashes2 = ["hash1", "hash2", "modified"]

      tree1 = CryptoUtils.build_merkle_tree(hashes1)
      tree2 = CryptoUtils.build_merkle_tree(hashes2)

      # Different leaves should produce different roots
      refute tree1.root == tree2.root
    end

    test "Merkle tree is deterministic for same inputs" do
      hashes = [
        CryptoUtils.sha512_hash(%{data: 1}),
        CryptoUtils.sha512_hash(%{data: 2}),
        CryptoUtils.sha512_hash(%{data: 3})
      ]

      tree1 = CryptoUtils.build_merkle_tree(hashes)
      tree2 = CryptoUtils.build_merkle_tree(hashes)

      assert tree1 == tree2
    end

    test "Merkle tree handles power-of-2 leaf counts" do
      # 4 leaves (2^2)
      hashes_4 = Enum.map(1..4, &CryptoUtils.sha512_hash(%{leaf: &1}))
      tree_4 = CryptoUtils.build_merkle_tree(hashes_4)

      # 8 leaves (2^3)
      hashes_8 = Enum.map(1..8, &CryptoUtils.sha512_hash(%{leaf: &1}))
      tree_8 = CryptoUtils.build_merkle_tree(hashes_8)

      assert is_map(tree_4)
      assert is_map(tree_8)
      assert tree_4.tree.depth > 0
      assert tree_8.tree.depth > 0
    end

    test "Merkle tree handles non-power-of-2 leaf counts" do
      # 3 leaves (requires padding or duplication)
      hashes_3 = Enum.map(1..3, &CryptoUtils.sha512_hash(%{leaf: &1}))
      tree_3 = CryptoUtils.build_merkle_tree(hashes_3)

      # 5 leaves
      hashes_5 = Enum.map(1..5, &CryptoUtils.sha512_hash(%{leaf: &1}))
      tree_5 = CryptoUtils.build_merkle_tree(hashes_5)

      assert is_map(tree_3)
      assert is_map(tree_5)
      assert tree_3.tree.depth > 0
      assert tree_5.tree.depth > 0
    end
  end

  describe "real SHA-512 verification" do
    test "verifies actual SHA-512 output format" do
      # Test with map inputs (sha512_hash takes maps, not strings)
      test_cases = [
        {%{text: "hello"},
         :crypto.hash(:sha512, Jason.encode!(%{text: "hello"}, sort_keys: true))
         |> Base.encode16(case: :lower)},
        {%{text: "world"},
         :crypto.hash(:sha512, Jason.encode!(%{text: "world"}, sort_keys: true))
         |> Base.encode16(case: :lower)}
      ]

      for {input, expected} <- test_cases do
        actual = CryptoUtils.sha512_hash(input)

        assert actual == expected,
               "SHA-512 of '#{inspect(input)}' should be #{expected}, got #{actual}"
      end
    end

    test "verifies SHA-512 produces exactly 64 bytes (128 hex chars)" do
      data = %{test: "data for hash verification"}
      hash_hex = CryptoUtils.sha512_hash(data)

      # Hex string should be exactly 128 characters
      assert String.length(hash_hex) == 128

      # When decoded, should be 64 bytes
      {:ok, binary} = Base.decode16(hash_hex, case: :lower)
      assert byte_size(binary) == 64
    end
  end
end
