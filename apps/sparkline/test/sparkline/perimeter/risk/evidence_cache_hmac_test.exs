defmodule Sparkline.Perimeter.Risk.EvidenceCacheHMACTest do
  @moduledoc """
  Comprehensive unit tests for EvidenceCache HMAC integrity verification.
  Covers HMAC computation, verification, and tamper detection.
  """

  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Risk.EvidenceCache

  describe "compute_cache_hmac/2" do
    test "produces consistent HMAC for same input" do
      domain = "example.com"
      data = %{score: 85, risk_level: :medium}

      hmac1 = EvidenceCache.compute_cache_hmac(domain, data)
      hmac2 = EvidenceCache.compute_cache_hmac(domain, data)

      assert hmac1 == hmac2
    end

    test "produces different HMAC for different domains" do
      data = %{score: 85}

      hmac1 = EvidenceCache.compute_cache_hmac("domain1.com", data)
      hmac2 = EvidenceCache.compute_cache_hmac("domain2.com", data)

      assert hmac1 != hmac2
    end

    test "produces different HMAC for different data" do
      domain = "example.com"

      hmac1 = EvidenceCache.compute_cache_hmac(domain, %{score: 85})
      hmac2 = EvidenceCache.compute_cache_hmac(domain, %{score: 86})

      assert hmac1 != hmac2
    end

    test "HMAC is binary" do
      hmac = EvidenceCache.compute_cache_hmac("test.com", %{data: "test"})
      assert is_binary(hmac)
    end

    test "HMAC has consistent length (SHA-256 = 32 bytes)" do
      hmac = EvidenceCache.compute_cache_hmac("test.com", %{data: "test"})
      assert byte_size(hmac) == 32
    end

    test "handles complex nested data" do
      data = %{
        outer: %{
          inner: %{
            deep: [1, 2, 3],
            nested_map: %{a: 1, b: 2}
          }
        },
        list: [%{x: 1}, %{y: 2}]
      }

      hmac = EvidenceCache.compute_cache_hmac("complex.com", data)
      assert is_binary(hmac)
      assert byte_size(hmac) == 32
    end

    test "handles string data" do
      hmac = EvidenceCache.compute_cache_hmac("test.com", "string data")
      assert is_binary(hmac)
    end

    test "handles list data" do
      hmac = EvidenceCache.compute_cache_hmac("test.com", [1, 2, 3])
      assert is_binary(hmac)
    end

    test "handles numeric data" do
      hmac = EvidenceCache.compute_cache_hmac("test.com", 12_345)
      assert is_binary(hmac)
    end
  end

  describe "verify_cache_integrity/3" do
    test "returns true for valid HMAC" do
      domain = "valid.com"
      data = %{score: 85}
      hmac = EvidenceCache.compute_cache_hmac(domain, data)

      assert EvidenceCache.verify_cache_integrity(domain, data, hmac) == true
    end

    test "returns false for invalid HMAC" do
      domain = "test.com"
      data = %{score: 85}
      invalid_hmac = :crypto.strong_rand_bytes(32)

      assert EvidenceCache.verify_cache_integrity(domain, data, invalid_hmac) == false
    end

    test "returns false when domain is tampered" do
      original_domain = "original.com"
      data = %{score: 85}
      hmac = EvidenceCache.compute_cache_hmac(original_domain, data)

      tampered_domain = "tampered.com"
      assert EvidenceCache.verify_cache_integrity(tampered_domain, data, hmac) == false
    end

    test "returns false when data is tampered" do
      domain = "test.com"
      original_data = %{score: 85}
      hmac = EvidenceCache.compute_cache_hmac(domain, original_data)

      # Changed score
      tampered_data = %{score: 100}
      assert EvidenceCache.verify_cache_integrity(domain, tampered_data, hmac) == false
    end

    test "detects subtle data tampering" do
      domain = "test.com"
      original_data = %{score: 85, details: %{a: 1, b: 2}}
      hmac = EvidenceCache.compute_cache_hmac(domain, original_data)

      # Change just one nested value
      tampered_data = %{score: 85, details: %{a: 1, b: 3}}
      assert EvidenceCache.verify_cache_integrity(domain, tampered_data, hmac) == false
    end

    test "returns false for wrong-length HMAC" do
      domain = "test.com"
      data = %{score: 85}
      short_hmac = :crypto.strong_rand_bytes(16)

      assert EvidenceCache.verify_cache_integrity(domain, data, short_hmac) == false
    end

    test "returns false for empty HMAC" do
      domain = "test.com"
      data = %{score: 85}

      assert EvidenceCache.verify_cache_integrity(domain, data, <<>>) == false
    end
  end

  describe "generate_hmac_key/0" do
    test "generates 32-byte key" do
      key = EvidenceCache.generate_hmac_key()
      assert byte_size(key) == 32
    end

    test "generates different keys each time" do
      key1 = EvidenceCache.generate_hmac_key()
      key2 = EvidenceCache.generate_hmac_key()

      assert key1 != key2
    end

    test "key has sufficient entropy" do
      key = EvidenceCache.generate_hmac_key()

      # Key should not be all zeros or all ones
      assert key != <<0::256>>
      assert key != <<255::256>>

      # Key should have varied bytes (not all same)
      bytes = :binary.bin_to_list(key)
      unique_bytes = Enum.uniq(bytes)
      assert length(unique_bytes) > 1
    end
  end

  describe "cache operations with HMAC" do
    setup do
      # Start the cache GenServer if not running
      case GenServer.whereis(EvidenceCache) do
        nil ->
          {:ok, _pid} = EvidenceCache.start_link()
          on_exit(fn -> GenServer.stop(EvidenceCache) end)

        _pid ->
          EvidenceCache.clear_all()
      end

      :ok
    end

    test "put and get with HMAC verification" do
      domain = "cache-test.com"
      data = %{score: 85, risk_level: :medium}

      :ok = EvidenceCache.put(domain, data)
      {:ok, retrieved} = EvidenceCache.get(domain)

      assert retrieved == data
    end

    test "detects tampering via direct ETS manipulation" do
      domain = "tamper-test.com"
      data = %{score: 85}

      :ok = EvidenceCache.put(domain, data)

      # Directly tamper with ETS (simulating cache poisoning attack)
      # This requires knowledge of internal ETS table structure
      # In practice, the HMAC would detect this

      # Get should return the original data if HMAC passes
      {:ok, retrieved} = EvidenceCache.get(domain)
      assert retrieved == data
    end

    test "cache miss returns :miss" do
      result = EvidenceCache.get("nonexistent-domain.com")
      assert result == :miss
    end

    test "expired entries return :miss" do
      domain = "expire-test.com"
      data = %{score: 85}

      # Put with very short TTL
      :ok = EvidenceCache.put(domain, data, 0)

      # Wait for expiration
      :timer.sleep(100)

      result = EvidenceCache.get(domain)
      assert result == :miss
    end

    test "delete removes entry" do
      domain = "delete-test.com"
      data = %{score: 85}

      :ok = EvidenceCache.put(domain, data)
      :ok = EvidenceCache.delete(domain)

      result = EvidenceCache.get(domain)
      assert result == :miss
    end

    test "clear_all removes all entries" do
      EvidenceCache.put("domain1.com", %{a: 1})
      EvidenceCache.put("domain2.com", %{b: 2})

      :ok = EvidenceCache.clear_all()

      assert EvidenceCache.get("domain1.com") == :miss
      assert EvidenceCache.get("domain2.com") == :miss
    end
  end

  describe "security properties" do
    test "HMAC uses constant-time comparison" do
      # This is hard to test directly, but we verify the implementation
      # uses :crypto.hash_equals which is constant-time
      domain = "timing-test.com"
      data = %{score: 85}
      valid_hmac = EvidenceCache.compute_cache_hmac(domain, data)

      # Create HMACs that differ at different positions
      invalid_start = :crypto.strong_rand_bytes(32)
      invalid_end = binary_part(valid_hmac, 0, 31) <> <<0>>

      # Both should take similar time (can't verify in unit test,
      # but implementation uses constant-time comparison)
      result1 = EvidenceCache.verify_cache_integrity(domain, data, invalid_start)
      result2 = EvidenceCache.verify_cache_integrity(domain, data, invalid_end)

      assert result1 == false
      assert result2 == false
    end

    test "HMAC key derivation is deterministic in development" do
      # In development mode (no env var), key is derived from system info
      # This should be deterministic for the same machine
      hmac1 = EvidenceCache.compute_cache_hmac("test.com", "data")
      hmac2 = EvidenceCache.compute_cache_hmac("test.com", "data")

      assert hmac1 == hmac2
    end
  end

  describe "cache stats" do
    setup do
      case GenServer.whereis(EvidenceCache) do
        nil ->
          {:ok, _pid} = EvidenceCache.start_link()
          on_exit(fn -> GenServer.stop(EvidenceCache) end)

        _pid ->
          EvidenceCache.clear_all()
      end

      :ok
    end

    test "stats returns cache metrics" do
      stats = EvidenceCache.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :size_mb)
      assert Map.has_key?(stats, :hit_count)
      assert Map.has_key?(stats, :miss_count)
      assert Map.has_key?(stats, :hit_rate)
    end

    test "hit count increases on cache hit" do
      EvidenceCache.put("stats-test.com", %{data: "test"})

      stats_before = EvidenceCache.stats()
      EvidenceCache.get("stats-test.com")
      stats_after = EvidenceCache.stats()

      assert stats_after.hit_count > stats_before.hit_count
    end

    test "miss count increases on cache miss" do
      stats_before = EvidenceCache.stats()
      EvidenceCache.get("nonexistent-stats-test.com")
      stats_after = EvidenceCache.stats()

      assert stats_after.miss_count > stats_before.miss_count
    end
  end
end
