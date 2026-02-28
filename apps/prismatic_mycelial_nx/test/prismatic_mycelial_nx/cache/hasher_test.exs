defmodule PrismaticMycelialNx.Cache.HasherTest do
  @moduledoc """
  Unit tests for the content-based hasher.
  """
  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Cache.Hasher

  describe "hash/2" do
    test "produces consistent hash for same input" do
      data = %{x: 1, y: 2, z: [1, 2, 3]}

      hash1 = Hasher.hash(data)
      hash2 = Hasher.hash(data)

      assert hash1 == hash2
    end

    test "produces different hash for different input" do
      hash1 = Hasher.hash(%{x: 1})
      hash2 = Hasher.hash(%{x: 2})

      assert hash1 != hash2
    end

    test "normalizes map key order" do
      # Maps with same keys in different order should produce same hash
      hash1 = Hasher.hash(%{a: 1, b: 2, c: 3})
      hash2 = Hasher.hash(%{c: 3, a: 1, b: 2})

      assert hash1 == hash2
    end

    test "returns 32-byte hash with default algorithm" do
      hash = Hasher.hash("test data")
      assert byte_size(hash) == 32
    end

    test "supports different algorithms" do
      data = "test"

      sha_hash = Hasher.hash(data, algorithm: :sha256)
      blake_hash = Hasher.hash(data, algorithm: :blake2b)

      # Different algorithms should produce different hashes
      assert sha_hash != blake_hash
    end

    test "handles nested structures" do
      nested = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3]
          }
        }
      }

      hash = Hasher.hash(nested)
      assert is_binary(hash)
      assert byte_size(hash) > 0
    end

    test "handles tuples" do
      hash = Hasher.hash({:ok, "value", 123})
      assert is_binary(hash)
    end

    test "handles lists" do
      hash = Hasher.hash([1, 2, 3, "four", :five])
      assert is_binary(hash)
    end

    test "handles structs" do
      # Use a built-in struct like DateTime
      struct = DateTime.utc_now()
      hash = Hasher.hash(struct)
      assert is_binary(hash)
    end
  end

  describe "hash_hex/2" do
    test "returns hexadecimal string" do
      hex = Hasher.hash_hex("test")

      assert is_binary(hex)
      assert String.match?(hex, ~r/^[0-9a-f]+$/)
    end

    test "returns 64 characters for SHA-256" do
      hex = Hasher.hash_hex("test")
      assert String.length(hex) == 64
    end
  end

  describe "hash_short/2" do
    test "returns first 16 hex characters" do
      short = Hasher.hash_short("test")

      assert is_binary(short)
      assert String.length(short) == 16
      assert String.match?(short, ~r/^[0-9a-f]+$/)
    end

    test "is prefix of full hex hash" do
      full = Hasher.hash_hex("test")
      short = Hasher.hash_short("test")

      assert String.starts_with?(full, short)
    end
  end

  describe "combine/2" do
    test "combines multiple hashes" do
      h1 = Hasher.hash("a")
      h2 = Hasher.hash("b")
      h3 = Hasher.hash("c")

      combined = Hasher.combine([h1, h2, h3])

      assert is_binary(combined)
      assert byte_size(combined) == 32
    end

    test "produces different result for different order" do
      h1 = Hasher.hash("a")
      h2 = Hasher.hash("b")

      combined1 = Hasher.combine([h1, h2])
      combined2 = Hasher.combine([h2, h1])

      assert combined1 != combined2
    end

    test "handles empty list" do
      combined = Hasher.combine([])
      assert is_binary(combined)
    end

    test "handles single hash" do
      h1 = Hasher.hash("a")
      combined = Hasher.combine([h1])
      assert is_binary(combined)
    end
  end

  describe "verify?/3" do
    test "verifies matching hash" do
      data = %{x: 1, y: 2}
      hash = Hasher.hash(data)

      assert Hasher.verify?(data, hash)
    end

    test "rejects non-matching hash" do
      data = %{x: 1, y: 2}
      wrong_hash = Hasher.hash(%{x: 1, y: 3})

      refute Hasher.verify?(data, wrong_hash)
    end

    test "uses constant-time comparison" do
      # While we can't directly test constant-time behavior,
      # we can verify it works correctly
      data = "test"
      hash = Hasher.hash(data)

      assert Hasher.verify?(data, hash)
      refute Hasher.verify?("test2", hash)
    end

    test "rejects hash of different length" do
      data = "test"
      short_hash = <<1, 2, 3, 4>>

      refute Hasher.verify?(data, short_hash)
    end
  end

  describe "determinism" do
    test "same input always produces same output" do
      inputs = [
        "string",
        123,
        12.34,
        :atom,
        [1, 2, 3],
        %{a: 1, b: 2},
        {"tuple", :elements},
        MapSet.new([1, 2, 3])
      ]

      for input <- inputs do
        hash1 = Hasher.hash(input)
        hash2 = Hasher.hash(input)
        assert hash1 == hash2, "Hash not deterministic for #{inspect(input)}"
      end
    end
  end
end
