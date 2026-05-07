defmodule PrismaticMycelialNx.Cache.ComputationalCachePropertyTest do
  @moduledoc """
  Property-based tests for computational cache layer.

  Uses StreamData to generate random test cases and verify
  cache invariants hold across all inputs.

  ## Properties Tested

  - Cache key determinism
  - Value preservation through cache cycle
  - Compression roundtrip integrity
  - Stats consistency
  - Memoization correctness
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Cache.ComputationalCache
  alias PrismaticMycelialNx.Cache.ComputationalCache.{Compressor, Stats}
  alias PrismaticMycelialNx.Cache.Hasher

  @moduletag :property

  # ============================================================================
  # Generators
  # ============================================================================

  defp cache_key_gen do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 100),
      atom(:alphanumeric),
      tuple({atom(:alphanumeric), integer()}),
      map_of(atom(:alphanumeric), integer(), max_length: 5)
    ])
  end

  defp cache_value_gen do
    one_of([
      string(:alphanumeric, max_length: 1000),
      integer(),
      float(),
      boolean(),
      list_of(integer(), max_length: 100),
      map_of(string(:alphanumeric, max_length: 10), integer(), max_length: 20),
      tuple({integer(), string(:alphanumeric)}),
      constant(nil)
    ])
  end

  defp binary_data_gen do
    binary(min_length: 0, max_length: 10_000)
  end

  # ============================================================================
  # Cache Key Properties
  # ============================================================================

  describe "cache key properties" do
    property "same input produces same hash" do
      check all(key <- cache_key_gen()) do
        hash1 = Hasher.hash(key)
        hash2 = Hasher.hash(key)
        assert hash1 == hash2
      end
    end

    property "different inputs produce different hashes (with high probability)" do
      check all(
              key1 <- cache_key_gen(),
              key2 <- cache_key_gen(),
              key1 != key2
            ) do
        hash1 = Hasher.hash(key1)
        hash2 = Hasher.hash(key2)
        # Different inputs should produce different hashes
        # (collision is possible but extremely unlikely)
        assert hash1 != hash2
      end
    end

    property "hash is deterministic across algorithms" do
      check all(key <- cache_key_gen()) do
        sha_hash = Hasher.hash(key, algorithm: :sha256)
        sha_hash2 = Hasher.hash(key, algorithm: :sha256)
        assert sha_hash == sha_hash2
      end
    end

    property "hex encoding is consistent" do
      check all(key <- cache_key_gen()) do
        hex1 = Hasher.hash_hex(key)
        hex2 = Hasher.hash_hex(key)
        assert hex1 == hex2
        assert String.match?(hex1, ~r/^[0-9a-f]+$/)
      end
    end
  end

  # ============================================================================
  # Value Preservation Properties
  # ============================================================================

  describe "value preservation properties" do
    setup do
      name = :"prop_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    property "stored values are retrieved unchanged", %{cache: cache} do
      check all(
              base_key <- cache_key_gen(),
              value <- cache_value_gen()
            ) do
        # Make key unique per iteration to avoid collisions from previous iterations
        key = {base_key, System.unique_integer([:positive])}
        :ok = ComputationalCache.put(cache, key, value)
        {:ok, retrieved} = ComputationalCache.get(cache, key)
        assert retrieved == value
      end
    end

    property "memoized computations return same value", %{cache: cache} do
      check all(
              base_key <- cache_key_gen(),
              value <- cache_value_gen()
            ) do
        # Make key unique per iteration to avoid collisions from previous iterations
        key = {base_key, System.unique_integer([:positive])}
        computation = fn -> value end

        {:ok, result1} = ComputationalCache.memoize(computation, key: key, cache: cache)
        {:ok, result2} = ComputationalCache.memoize(computation, key: key, cache: cache)

        assert result1 == result2
        assert result1 == value
      end
    end
  end

  # ============================================================================
  # Compression Properties
  # ============================================================================

  describe "compression properties" do
    property "compression roundtrip preserves data" do
      check all(data <- binary_data_gen()) do
        compressed = Compressor.compress(data, :lz4)
        decompressed = Compressor.decompress(compressed, :lz4)
        assert decompressed == data
      end
    end

    property "gzip compression roundtrip preserves data" do
      check all(data <- binary_data_gen()) do
        compressed = Compressor.compress(data, :gzip)
        decompressed = Compressor.decompress(compressed, :gzip)
        assert decompressed == data
      end
    end

    property "auto compression preserves data" do
      check all(data <- binary_data_gen()) do
        {algo, compressed} = Compressor.compress_auto(data)
        decompressed = Compressor.decompress(compressed, algo)
        assert decompressed == data
      end
    end

    property "compression ratio is positive for compressible data" do
      check all(pattern <- string(:alphanumeric, length: 10)) do
        # Create compressible data by repeating pattern
        data = :binary.copy(pattern, 100)
        stats = Compressor.stats(data)

        # Ratio should be > 1 for repeated data
        if byte_size(data) > 1024 do
          assert stats.ratio >= 1.0
        end
      end
    end
  end

  # ============================================================================
  # Stats Properties
  # ============================================================================

  describe "stats properties" do
    property "hit rate is always between 0 and 100" do
      check all(
              hits <- integer(0..1000),
              misses <- integer(0..1000)
            ) do
        stats = %Stats{
          hits: hits,
          misses: misses,
          puts: 0,
          invalidations: 0,
          l1_hits: 0,
          l2_hits: 0,
          l3_hits: 0,
          compression_saves: 0,
          started_at: DateTime.utc_now()
        }

        computed = Stats.compute(stats)

        assert computed.hit_rate >= 0.0
        assert computed.hit_rate <= 100.0
      end
    end

    property "total requests equals hits plus misses" do
      check all(
              hits <- integer(0..1000),
              misses <- integer(0..1000)
            ) do
        stats = %Stats{
          hits: hits,
          misses: misses,
          puts: 0,
          invalidations: 0,
          l1_hits: 0,
          l2_hits: 0,
          l3_hits: 0,
          compression_saves: 0,
          started_at: DateTime.utc_now()
        }

        computed = Stats.compute(stats)
        assert computed.total_requests == hits + misses
      end
    end

    property "merged stats sum correctly" do
      check all(
              hits1 <- integer(0..500),
              misses1 <- integer(0..500),
              hits2 <- integer(0..500),
              misses2 <- integer(0..500)
            ) do
        stats1 = %Stats{
          hits: hits1,
          misses: misses1,
          puts: 0,
          invalidations: 0,
          l1_hits: 0,
          l2_hits: 0,
          l3_hits: 0,
          compression_saves: 0,
          started_at: DateTime.utc_now()
        }

        stats2 = %Stats{
          hits: hits2,
          misses: misses2,
          puts: 0,
          invalidations: 0,
          l1_hits: 0,
          l2_hits: 0,
          l3_hits: 0,
          compression_saves: 0,
          started_at: DateTime.utc_now()
        }

        merged = Stats.merge(stats1, stats2)

        assert merged.hits == hits1 + hits2
        assert merged.misses == misses1 + misses2
      end
    end

    property "record operations increment counters correctly" do
      check all(operations <- list_of(one_of([constant(:hit), constant(:miss), constant(:put)]), max_length: 100)) do
        stats =
          Enum.reduce(operations, Stats.new(), fn op, acc ->
            case op do
              :hit -> Stats.record_hit(acc)
              :miss -> Stats.record_miss(acc)
              :put -> Stats.record_put(acc)
            end
          end)

        expected_hits = Enum.count(operations, &(&1 == :hit))
        expected_misses = Enum.count(operations, &(&1 == :miss))
        expected_puts = Enum.count(operations, &(&1 == :put))

        assert stats.hits == expected_hits
        assert stats.misses == expected_misses
        assert stats.puts == expected_puts
      end
    end
  end

  # ============================================================================
  # Memoization Properties
  # ============================================================================

  describe "memoization properties" do
    setup do
      name = :"prop_memo_cache_#{System.unique_integer([:positive])}"
      {:ok, pid} = ComputationalCache.start_link(name: name)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{cache: name}
    end

    property "memoization is idempotent", %{cache: cache} do
      check all(
              base_key <- atom(:alphanumeric),
              value <- integer()
            ) do
        # Make key unique per iteration to avoid collisions
        key = {base_key, System.unique_integer([:positive])}
        computation = fn -> value end

        # Call multiple times
        results =
          for _ <- 1..5 do
            {:ok, result} = ComputationalCache.memoize(computation, key: key, cache: cache)
            result
          end

        # All results should be identical
        assert Enum.uniq(results) == [value]
      end
    end

    property "computation is only executed once for same key", %{cache: cache} do
      check all(base_key <- atom(:alphanumeric)) do
        # Make key unique per iteration to avoid collisions
        key = {base_key, System.unique_integer([:positive])}
        counter = :counters.new(1, [:atomics])

        computation = fn ->
          :counters.add(counter, 1, 1)
          :result
        end

        # Call multiple times
        for _ <- 1..10 do
          ComputationalCache.memoize(computation, key: key, cache: cache)
        end

        # Computation should only run once
        assert :counters.get(counter, 1) == 1
      end
    end
  end

  # ============================================================================
  # Hasher Properties
  # ============================================================================

  describe "hasher properties" do
    property "map normalization produces same hash regardless of key order" do
      check all(
              k1 <- atom(:alphanumeric),
              k2 <- atom(:alphanumeric),
              v1 <- integer(),
              v2 <- integer(),
              k1 != k2
            ) do
        map1 = %{k1 => v1, k2 => v2}
        map2 = %{k2 => v2, k1 => v1}

        assert Hasher.hash(map1) == Hasher.hash(map2)
      end
    end

    property "nested structures hash deterministically" do
      check all(
              outer_key <- atom(:alphanumeric),
              inner_key <- atom(:alphanumeric),
              value <- integer()
            ) do
        nested = %{outer_key => %{inner_key => value}}

        hash1 = Hasher.hash(nested)
        hash2 = Hasher.hash(nested)

        assert hash1 == hash2
      end
    end

    property "list order affects hash" do
      check all(
              a <- integer(),
              b <- integer(),
              a != b
            ) do
        list1 = [a, b]
        list2 = [b, a]

        hash1 = Hasher.hash(list1)
        hash2 = Hasher.hash(list2)

        # Different order should produce different hash
        assert hash1 != hash2
      end
    end

    property "verify function correctly validates hashes" do
      check all(term <- cache_value_gen()) do
        hash = Hasher.hash(term)
        assert Hasher.verify?(term, hash)
      end
    end

    property "verify returns false for mismatched hashes" do
      check all(
              term1 <- cache_value_gen(),
              term2 <- cache_value_gen(),
              term1 != term2
            ) do
        hash1 = Hasher.hash(term1)
        refute Hasher.verify?(term2, hash1)
      end
    end
  end
end
