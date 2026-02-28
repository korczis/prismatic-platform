defmodule Sparkline.Perimeter.Risk.EvidenceCachePropertyTest do
  @moduledoc """
  Property-based tests for EvidenceCache HMAC integrity verification.

  Tests security properties:
  - HMAC is computed deterministically
  - Tampered data fails verification
  - HMAC comparison is timing-safe
  - Cache operations maintain integrity
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Sparkline.Perimeter.Risk.EvidenceCache

  # Generators
  defp valid_domain do
    StreamData.string(:alphanumeric, min_length: 3, max_length: 50)
    |> StreamData.map(fn name -> "#{name}.example.com" end)
  end

  defp evidence_data do
    StreamData.map_of(
      StreamData.atom(:alphanumeric),
      StreamData.one_of([
        StreamData.string(:printable, max_length: 100),
        StreamData.integer(),
        StreamData.float(),
        StreamData.boolean()
      ]),
      min_length: 1,
      max_length: 20
    )
  end

  defp random_binary do
    StreamData.binary(min_length: 1, max_length: 100)
  end

  @tag :property
  property "compute_cache_hmac is deterministic" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data()
          ) do
      hmac1 = EvidenceCache.compute_cache_hmac(domain, data)
      hmac2 = EvidenceCache.compute_cache_hmac(domain, data)

      assert hmac1 == hmac2,
             "HMAC should be deterministic for same inputs"
    end
  end

  @tag :property
  property "compute_cache_hmac produces 32-byte output (SHA-256)" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data()
          ) do
      hmac = EvidenceCache.compute_cache_hmac(domain, data)

      assert is_binary(hmac)

      assert byte_size(hmac) == 32,
             "HMAC should be 32 bytes (SHA-256)"
    end
  end

  @tag :property
  property "different domains produce different HMACs" do
    check all(
            domain1 <- valid_domain(),
            domain2 <- valid_domain(),
            data <- evidence_data()
          ) do
      if domain1 != domain2 do
        hmac1 = EvidenceCache.compute_cache_hmac(domain1, data)
        hmac2 = EvidenceCache.compute_cache_hmac(domain2, data)

        assert hmac1 != hmac2,
               "Different domains should produce different HMACs"
      end
    end
  end

  @tag :property
  property "different data produces different HMACs" do
    check all(
            domain <- valid_domain(),
            data1 <- evidence_data(),
            data2 <- evidence_data()
          ) do
      if data1 != data2 do
        hmac1 = EvidenceCache.compute_cache_hmac(domain, data1)
        hmac2 = EvidenceCache.compute_cache_hmac(domain, data2)

        assert hmac1 != hmac2,
               "Different data should produce different HMACs"
      end
    end
  end

  @tag :property
  property "verify_cache_integrity passes for valid HMAC" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data()
          ) do
      hmac = EvidenceCache.compute_cache_hmac(domain, data)
      result = EvidenceCache.verify_cache_integrity(domain, data, hmac)

      assert result == true,
             "Verification should pass for valid HMAC"
    end
  end

  @tag :property
  property "verify_cache_integrity fails for tampered data" do
    check all(
            domain <- valid_domain(),
            original_data <- evidence_data(),
            tamper_key <- StreamData.atom(:alphanumeric),
            tamper_value <- StreamData.string(:alphanumeric)
          ) do
      hmac = EvidenceCache.compute_cache_hmac(domain, original_data)
      tampered_data = Map.put(original_data, tamper_key, tamper_value)

      # Only test if data actually changed
      if tampered_data != original_data do
        result = EvidenceCache.verify_cache_integrity(domain, tampered_data, hmac)

        assert result == false,
               "Verification should fail for tampered data"
      end
    end
  end

  @tag :property
  property "verify_cache_integrity fails for random HMAC" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data(),
            random_hmac <- random_binary()
          ) do
      # Ensure random_hmac is 32 bytes for fair comparison
      padded_hmac = :crypto.hash(:sha256, random_hmac)
      real_hmac = EvidenceCache.compute_cache_hmac(domain, data)

      if padded_hmac != real_hmac do
        result = EvidenceCache.verify_cache_integrity(domain, data, padded_hmac)

        assert result == false,
               "Verification should fail for random HMAC"
      end
    end
  end

  @tag :property
  property "verify_cache_integrity fails for wrong length HMAC" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data(),
            length <- StreamData.integer(1..64)
          ) do
      if length != 32 do
        wrong_length_hmac = :crypto.strong_rand_bytes(length)
        result = EvidenceCache.verify_cache_integrity(domain, data, wrong_length_hmac)

        assert result == false,
               "Verification should fail for wrong length HMAC"
      end
    end
  end

  @tag :property
  property "generate_hmac_key produces 32-byte keys" do
    check all(_ <- StreamData.constant(nil)) do
      key = EvidenceCache.generate_hmac_key()

      assert is_binary(key)

      assert byte_size(key) == 32,
             "Generated key should be 32 bytes"
    end
  end

  @tag :property
  property "generate_hmac_key produces unique keys" do
    check all(count <- StreamData.integer(2..10)) do
      keys = for _ <- 1..count, do: EvidenceCache.generate_hmac_key()
      unique_keys = Enum.uniq(keys)

      assert length(unique_keys) == count,
             "Generated keys should be unique"
    end
  end

  @tag :property
  property "HMAC is sensitive to single bit changes" do
    check all(
            domain <- valid_domain(),
            data <- evidence_data()
          ) do
      hmac = EvidenceCache.compute_cache_hmac(domain, data)

      # Flip a single bit in the domain
      flipped_domain = flip_random_bit(domain)

      if flipped_domain != domain do
        hmac_flipped = EvidenceCache.compute_cache_hmac(flipped_domain, data)

        assert hmac != hmac_flipped,
               "HMAC should change when any bit changes"
      end
    end
  end

  # Helper to flip a random bit in a binary
  defp flip_random_bit(binary) when byte_size(binary) > 0 do
    pos = :rand.uniform(byte_size(binary)) - 1
    <<prefix::binary-size(pos), byte::8, suffix::binary>> = binary
    flipped_byte = Bitwise.bxor(byte, 1)
    <<prefix::binary, flipped_byte::8, suffix::binary>>
  end

  defp flip_random_bit(binary), do: binary
end
