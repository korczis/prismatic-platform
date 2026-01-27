defmodule PrismaticMycelialNx.Cache.HasherPropertyTest do
  @moduledoc """
  Property-based tests for the content hasher using StreamData.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Cache.Hasher

  describe "hash determinism" do
    property "same input always produces same hash" do
      check all term <- any_term() do
        hash1 = Hasher.hash(term)
        hash2 = Hasher.hash(term)

        assert hash1 == hash2
      end
    end

    property "hash is consistent across multiple calls" do
      check all term <- any_term(),
                n <- integer(2..10) do
        hashes = for _ <- 1..n, do: Hasher.hash(term)

        # All hashes should be identical
        assert Enum.uniq(hashes) |> length() == 1
      end
    end
  end

  describe "hash uniqueness" do
    property "different inputs usually produce different hashes" do
      check all term1 <- any_term(),
                term2 <- any_term(),
                term1 != term2 do
        hash1 = Hasher.hash(term1)
        hash2 = Hasher.hash(term2)

        # Different inputs should produce different hashes
        # (hash collisions are theoretically possible but extremely unlikely)
        assert hash1 != hash2
      end
    end
  end

  describe "hash format" do
    property "hash is always 32 bytes (SHA-256)" do
      check all term <- any_term() do
        hash = Hasher.hash(term)

        assert is_binary(hash)
        assert byte_size(hash) == 32
      end
    end

    property "hash_hex is always 64 characters" do
      check all term <- any_term() do
        hex = Hasher.hash_hex(term)

        assert is_binary(hex)
        assert String.length(hex) == 64
        assert String.match?(hex, ~r/^[0-9a-f]+$/)
      end
    end

    property "hash_short is always 16 characters" do
      check all term <- any_term() do
        short = Hasher.hash_short(term)

        assert is_binary(short)
        assert String.length(short) == 16
        assert String.match?(short, ~r/^[0-9a-f]+$/)
      end
    end
  end

  describe "map normalization" do
    property "map key order does not affect hash" do
      check all key1 <- atom(:alphanumeric),
                key2 <- atom(:alphanumeric),
                key3 <- atom(:alphanumeric),
                value1 <- integer(),
                value2 <- integer(),
                value3 <- integer(),
                key1 != key2 and key2 != key3 and key1 != key3 do
        # Create maps with same keys in different orders
        map1 = %{key1 => value1, key2 => value2, key3 => value3}
        map2 = %{key3 => value3, key1 => value1, key2 => value2}
        map3 = %{key2 => value2, key3 => value3, key1 => value1}

        hash1 = Hasher.hash(map1)
        hash2 = Hasher.hash(map2)
        hash3 = Hasher.hash(map3)

        assert hash1 == hash2
        assert hash2 == hash3
      end
    end
  end

  describe "verify?/3" do
    property "verify? returns true for matching term and hash" do
      check all term <- any_term() do
        hash = Hasher.hash(term)
        assert Hasher.verify?(term, hash)
      end
    end

    property "verify? returns false for non-matching term" do
      check all term1 <- any_term(),
                term2 <- any_term(),
                term1 != term2 do
        hash1 = Hasher.hash(term1)

        # term2 should not verify against term1's hash
        refute Hasher.verify?(term2, hash1)
      end
    end

    property "verify? returns false for truncated hash" do
      check all term <- any_term() do
        hash = Hasher.hash(term)
        truncated = binary_part(hash, 0, byte_size(hash) - 1)

        refute Hasher.verify?(term, truncated)
      end
    end
  end

  describe "combine/2" do
    property "combine produces consistent results" do
      check all hashes <- list_of(binary(length: 32), min_length: 1, max_length: 10) do
        combined1 = Hasher.combine(hashes)
        combined2 = Hasher.combine(hashes)

        assert combined1 == combined2
      end
    end

    property "combine produces 32-byte hash" do
      check all hashes <- list_of(binary(length: 32), min_length: 1, max_length: 10) do
        combined = Hasher.combine(hashes)

        assert is_binary(combined)
        assert byte_size(combined) == 32
      end
    end

    property "combine is order-sensitive" do
      check all h1 <- binary(length: 32),
                h2 <- binary(length: 32),
                h1 != h2 do
        combined1 = Hasher.combine([h1, h2])
        combined2 = Hasher.combine([h2, h1])

        # Different order should produce different result
        assert combined1 != combined2
      end
    end
  end

  describe "algorithm support" do
    property "blake2b produces valid hash" do
      check all term <- any_term() do
        hash = Hasher.hash(term, algorithm: :blake2b)

        assert is_binary(hash)
        # BLAKE2b with default size is 64 bytes
        assert byte_size(hash) == 64
      end
    end
  end

  # Custom generators for any term
  defp any_term do
    one_of([
      integer(),
      float(),
      atom(:alphanumeric),
      string(:printable, max_length: 100),
      binary(max_length: 50),
      list_of(integer(), max_length: 20),
      map_of(atom(:alphanumeric), integer(), max_length: 10),
      tuple({integer(), string(:alphanumeric)})
    ])
  end
end
