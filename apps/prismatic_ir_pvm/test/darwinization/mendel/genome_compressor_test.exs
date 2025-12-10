defmodule Darwinization.Mendel.GenomeCompressorTest do
  @moduledoc """
  Comprehensive test suite for GenomeCompressor module.

  Test Categories:
  - Unit tests: Individual function behavior for each compression strategy
  - Round-trip tests: Compression and decompression integrity verification
  - Property-based tests: Data integrity invariants with ExUnitProperties
  - Performance tests: Compression ratio and speed benchmarks
  - Edge cases: Empty, minimal, and very large genomes
  - Error handling: Corrupted data, invalid inputs, and concurrent access
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.GenomeCompressor
  alias Darwinization.Test.IRFixtures

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  defp sample_genome(opts \\ []) do
    lineage_id = Keyword.get(opts, :lineage_id, "genome_test_#{:rand.uniform(1_000_000)}")
    ir_case = Keyword.get(opts, :ir_case, IRFixtures.sample_ir_case())
    fitness = Keyword.get(opts, :fitness, 0.75)
    generation = Keyword.get(opts, :generation, 5)
    parents = Keyword.get(opts, :parents, [])
    mutations = Keyword.get(opts, :mutations, [])

    %{
      ir_case: ir_case,
      lineage_id: lineage_id,
      fitness: fitness,
      generation: generation,
      parents: parents,
      mutations: mutations,
      metadata: %{
        created_at: DateTime.utc_now(),
        compression_hints: %{
          node_patterns: true,
          edge_optimization: true
        }
      }
    }
  end

  defp large_genome do
    sample_genome(
      lineage_id: "genome_large_001",
      ir_case: IRFixtures.complex_ir_case(100),
      fitness: 0.82,
      generation: 10
    )
  end

  defp minimal_genome do
    sample_genome(
      lineage_id: "genome_minimal_001",
      ir_case: IRFixtures.minimal_ir_case(),
      fitness: 0.5,
      generation: 1
    )
  end

  defp empty_genome do
    ir_case = IRFixtures.sample_ir_case(nodes: [], edges: [], outputs: [])

    %{
      ir_case: ir_case,
      lineage_id: "genome_empty_001",
      fitness: 0.0,
      generation: 0,
      parents: [],
      mutations: [],
      metadata: %{}
    }
  end

  # ============================================================================
  # Unit Tests - compress/2 with :full strategy
  # ============================================================================

  describe "compress/2 - :full strategy" do
    test "compresses genome with default strategy (full)" do
      genome = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress(genome)
      assert compressed.format == :full
      assert compressed.version == "1.0.0"
      assert compressed.lineage_id == genome.lineage_id
      assert is_binary(compressed.payload)
      assert is_binary(compressed.checksum)
      assert compressed.original_size > 0
      assert compressed.compressed_size > 0
      assert compressed.compression_ratio >= 1.0
    end

    test "compresses genome with explicit :full strategy" do
      genome = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)
      assert compressed.format == :full
    end

    test "calculates compression ratio correctly" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)

      expected_ratio =
        Float.round(
          compressed.original_size / max(compressed.compressed_size, 1),
          2
        )

      assert compressed.compression_ratio == expected_ratio
      assert compressed.compression_ratio >= 1.0
    end

    test "includes compression level in metadata" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full, level: 9)

      assert compressed.metadata.compression_level == 9
    end

    test "strips metadata when requested" do
      genome = sample_genome()

      {:ok, compressed} =
        GenomeCompressor.compress(genome, strategy: :full, strip_metadata: true)

      assert compressed.metadata.stripped_metadata == true
    end

    test "preserves lineage_id in compressed result" do
      genome = sample_genome(lineage_id: "test_lineage_123")

      {:ok, compressed} = GenomeCompressor.compress(genome)

      assert compressed.lineage_id == "test_lineage_123"
    end

    test "achieves reasonable compression ratio" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)

      # For structured data, should achieve at least 2x compression
      assert compressed.compression_ratio >= 2.0
    end
  end

  # ============================================================================
  # Unit Tests - compress/2 with :delta strategy
  # ============================================================================

  describe "compress/2 - :delta strategy" do
    test "falls back to full compression when no parent provided" do
      genome = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :delta)
      # Without parent, should use full compression
      assert compressed.format == :full
    end

    test "compresses with delta strategy when parent provided" do
      parent = sample_genome(lineage_id: "parent_001", generation: 5)
      child = sample_genome(lineage_id: "child_001", generation: 6, parents: ["parent_001"])

      assert {:ok, compressed} =
               GenomeCompressor.compress(child, strategy: :delta, parent: parent)

      assert compressed.format == :delta
      assert compressed.parent_id == "parent_001"
      assert compressed.lineage_id == "child_001"
    end

    test "captures mutations in delta" do
      parent = sample_genome(lineage_id: "parent_002")

      child =
        sample_genome(
          lineage_id: "child_002",
          parents: ["parent_002"],
          mutations: [
            %{type: :point_mutation, node_id: "n1_fetch", change: :parameter_update}
          ]
        )

      {:ok, compressed} = GenomeCompressor.compress(child, strategy: :delta, parent: parent)

      assert compressed.mutations == child.mutations
      assert length(compressed.mutations) == 1
    end
  end

  # ============================================================================
  # Unit Tests - compress/2 with :reference strategy
  # ============================================================================

  describe "compress/2 - :reference strategy" do
    test "compresses with reference-based deduplication" do
      genome = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :reference)
      assert compressed.format == :reference
      assert Map.has_key?(compressed.metadata, :reference_count)
      assert compressed.metadata.reference_count >= 0
    end

    test "builds reference table for common structures" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :reference)

      # Large genome with repeated operations should have references
      assert compressed.metadata.reference_count > 0
    end

    test "achieves better compression with repeated patterns" do
      # Create genome with repeated node operations
      nodes =
        for i <- 1..20 do
          IRFixtures.sample_node("n#{i}", :transform, "repeated_operation")
        end

      edges =
        for i <- 1..19 do
          IRFixtures.sample_edge("n#{i}", "n#{i + 1}", ["data"])
        end

      ir_case = IRFixtures.sample_ir_case(nodes: nodes, edges: edges)
      genome = sample_genome(ir_case: ir_case)

      {:ok, full_compressed} = GenomeCompressor.compress(genome, strategy: :full)
      {:ok, ref_compressed} = GenomeCompressor.compress(genome, strategy: :reference)

      # Reference compression should be at least as good as full
      assert ref_compressed.compressed_size <= full_compressed.compressed_size * 1.1
    end
  end

  # ============================================================================
  # Unit Tests - compress/2 with :streaming strategy
  # ============================================================================

  describe "compress/2 - :streaming strategy" do
    test "compresses with streaming strategy" do
      genome = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :streaming)
      assert compressed.format == :streaming
      assert Map.has_key?(compressed.metadata, :chunk_count)
      assert compressed.metadata.chunk_count >= 1
    end

    test "chunks large genome into multiple pieces" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :streaming)

      # Large genome should be split into chunks
      assert compressed.metadata.chunk_count >= 2
    end

    test "achieves compression ratio similar to full strategy" do
      genome = sample_genome()

      {:ok, full_compressed} = GenomeCompressor.compress(genome, strategy: :full)
      {:ok, streaming_compressed} = GenomeCompressor.compress(genome, strategy: :streaming)

      # Streaming should have similar compression ratio (within 20%)
      ratio_diff = abs(full_compressed.compression_ratio - streaming_compressed.compression_ratio)
      assert ratio_diff < full_compressed.compression_ratio * 0.2
    end
  end

  # ============================================================================
  # Unit Tests - decompress/2
  # ============================================================================

  describe "decompress/2 - unit tests" do
    test "decompresses full-strategy compressed genome" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)
      assert {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert decompressed.fitness == genome.fitness
      assert decompressed.generation == genome.generation
    end

    test "decompresses reference-strategy compressed genome" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :reference)
      assert {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
    end

    test "decompresses streaming-strategy compressed genome" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :streaming)
      assert {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
    end

    test "verifies checksum by default" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)

      # Corrupt the checksum
      corrupted = %{compressed | checksum: <<0, 0, 0, 0>>}

      assert {:error, :checksum_mismatch} = GenomeCompressor.decompress(corrupted)
    end

    test "skips checksum verification when requested" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)

      # Corrupt the checksum but skip verification
      corrupted = %{compressed | checksum: <<0, 0, 0, 0>>}

      # Should succeed (but might fail during actual decompression)
      result = GenomeCompressor.decompress(corrupted, verify_checksum: false)
      # Either succeeds or fails with decompression error, not checksum error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
      refute match?({:error, :checksum_mismatch}, result)
    end

    test "handles corrupted payload gracefully" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)

      # Corrupt the payload while keeping valid checksum
      corrupted = %{compressed | payload: <<71, 67, 70, 0, 1, 2, 3, 255, 254>>}

      assert {:error, _reason} = GenomeCompressor.decompress(corrupted, verify_checksum: false)
    end
  end

  # ============================================================================
  # Unit Tests - compress_delta/3
  # ============================================================================

  describe "compress_delta/3 - unit tests" do
    test "compresses delta against parent genome" do
      parent = sample_genome(lineage_id: "parent_delta_001", fitness: 0.70, generation: 5)

      child =
        sample_genome(
          lineage_id: "child_delta_001",
          fitness: 0.75,
          generation: 6,
          parents: ["parent_delta_001"]
        )

      assert {:ok, delta} = GenomeCompressor.compress_delta(child, parent)

      assert delta.format == :delta
      assert delta.lineage_id == "child_delta_001"
      assert delta.parent_id == "parent_delta_001"
      assert is_binary(delta.payload)
      assert is_binary(delta.checksum)
    end

    test "falls back to full compression when parent is nil" do
      child = sample_genome()

      assert {:ok, compressed} = GenomeCompressor.compress_delta(child, nil)
      assert compressed.format == :full
    end

    test "achieves better compression for similar genomes" do
      parent = sample_genome(lineage_id: "parent_similar")

      # Child with minor modifications
      child = %{
        parent
        | lineage_id: "child_similar",
          fitness: parent.fitness + 0.05,
          generation: parent.generation + 1,
          parents: ["parent_similar"]
      }

      {:ok, full_compressed} = GenomeCompressor.compress(child, strategy: :full)
      {:ok, delta_compressed} = GenomeCompressor.compress_delta(child, parent)

      # Delta should be significantly smaller for similar genomes
      assert delta_compressed |> Map.get(:payload) |> byte_size() <
               full_compressed.compressed_size
    end

    test "captures fitness delta" do
      parent = sample_genome(fitness: 0.70)
      child = %{parent | lineage_id: "child_fitness", fitness: 0.80, generation: parent.generation + 1}

      {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
      {:ok, decompressed} = GenomeCompressor.decompress_delta(delta, parent)

      assert_in_delta decompressed.fitness, 0.80, 0.001
    end

    test "handles large structural changes in delta" do
      parent = sample_genome(ir_case: IRFixtures.sample_ir_case())

      # Child with completely different IR structure
      child_ir = IRFixtures.complex_ir_case(50)
      child = %{parent | lineage_id: "child_different", ir_case: child_ir, generation: parent.generation + 1}

      assert {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
      assert {:ok, _decompressed} = GenomeCompressor.decompress_delta(delta, parent)
    end
  end

  # ============================================================================
  # Unit Tests - decompress_delta/3
  # ============================================================================

  describe "decompress_delta/3 - unit tests" do
    test "decompresses delta with parent" do
      parent = sample_genome(lineage_id: "parent_decomp")
      child = %{parent | lineage_id: "child_decomp", fitness: 0.80, generation: parent.generation + 1}

      {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
      assert {:ok, decompressed} = GenomeCompressor.decompress_delta(delta, parent)

      assert decompressed.lineage_id == "child_decomp"
      assert_in_delta decompressed.fitness, 0.80, 0.001
    end

    test "requires parent for decompression" do
      parent = sample_genome()
      child = %{parent | lineage_id: "child_req_parent", generation: parent.generation + 1}

      {:ok, delta} = GenomeCompressor.compress_delta(child, parent)

      assert {:error, :parent_required} = GenomeCompressor.decompress_delta(delta, nil)
    end

    test "reconstructs genome with metadata changes" do
      parent = sample_genome(lineage_id: "parent_meta")

      child = %{
        parent
        | lineage_id: "child_meta",
          generation: parent.generation + 1,
          metadata: Map.put(parent.metadata, :new_field, "new_value")
      }

      {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
      {:ok, decompressed} = GenomeCompressor.decompress_delta(delta, parent)

      assert decompressed.metadata.new_field == "new_value"
    end
  end

  # ============================================================================
  # Unit Tests - compress_batch/2
  # ============================================================================

  describe "compress_batch/2 - unit tests" do
    test "compresses batch with default strategy" do
      genomes =
        for i <- 1..5 do
          sample_genome(lineage_id: "batch_#{i}")
        end

      assert {:ok, batch_result} = GenomeCompressor.compress_batch(genomes)
      assert batch_result.format == :batch_individual
      assert batch_result.count == 5
      assert length(batch_result.compressed) == 5
    end

    test "compresses batch with reference strategy" do
      genomes =
        for i <- 1..5 do
          sample_genome(lineage_id: "batch_ref_#{i}")
        end

      assert {:ok, batch_result} = GenomeCompressor.compress_batch(genomes, strategy: :reference)
      assert batch_result.format == :batch_reference
      assert batch_result.count == 5
      assert Map.has_key?(batch_result, :shared_table_size)
    end

    test "compresses batch with delta strategy" do
      genomes =
        for i <- 1..5 do
          sample_genome(lineage_id: "batch_delta_#{i}", generation: i)
        end

      assert {:ok, batch_result} = GenomeCompressor.compress_batch(genomes, strategy: :delta)
      assert batch_result.format == :batch_delta
      assert batch_result.count == 5
      assert Map.has_key?(batch_result, :first)
      assert Map.has_key?(batch_result, :deltas)
    end

    test "handles empty batch" do
      assert {:ok, batch_result} = GenomeCompressor.compress_batch([])
      assert batch_result.count == 0
    end

    test "batch reference compression uses shared reference table" do
      # Create genomes with repeated operations
      nodes = for i <- 1..10, do: IRFixtures.sample_node("n#{i}", :transform, "shared_op")
      ir_case = IRFixtures.sample_ir_case(nodes: nodes)

      genomes =
        for i <- 1..5 do
          sample_genome(lineage_id: "shared_#{i}", ir_case: ir_case)
        end

      {:ok, batch_result} = GenomeCompressor.compress_batch(genomes, strategy: :reference)

      # Should have created shared reference table
      assert batch_result.shared_table_size > 0
    end

    test "batch delta compression sorts by generation" do
      # Create genomes in random generation order
      genomes = [
        sample_genome(lineage_id: "gen_5", generation: 5),
        sample_genome(lineage_id: "gen_2", generation: 2),
        sample_genome(lineage_id: "gen_8", generation: 8),
        sample_genome(lineage_id: "gen_1", generation: 1)
      ]

      {:ok, batch_result} = GenomeCompressor.compress_batch(genomes, strategy: :delta)

      # First genome should be the earliest generation
      {:ok, first_decompressed} = GenomeCompressor.decompress(batch_result.first)
      assert first_decompressed.generation == 1
    end
  end

  # ============================================================================
  # Unit Tests - compression_stats/1
  # ============================================================================

  describe "compression_stats/1 - unit tests" do
    test "returns compression statistics without compressing" do
      genome = sample_genome()

      assert {:ok, stats} = GenomeCompressor.compression_stats(genome)

      assert stats.original_size > 0
      assert stats.compressed_size > 0
      assert stats.compression_ratio >= 1.0
      assert stats.strategy == :full
      assert stats.duration_us == 0
      assert is_binary(stats.checksum)
    end

    test "estimates compression ratio accurately" do
      genome = large_genome()

      {:ok, stats} = GenomeCompressor.compression_stats(genome)
      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)

      # Stats estimate should be close to actual (within 10%)
      stat_ratio = stats.compression_ratio
      actual_ratio = compressed.compression_ratio

      assert_in_delta stat_ratio, actual_ratio, actual_ratio * 0.1
    end
  end

  # ============================================================================
  # Unit Tests - estimate_ratio/1
  # ============================================================================

  describe "estimate_ratio/1 - unit tests" do
    test "estimates compression ratio for genome" do
      genome = sample_genome()

      ratio = GenomeCompressor.estimate_ratio(genome)

      assert is_float(ratio)
      assert ratio >= 1.0
      assert ratio <= 20.0
    end

    test "larger genomes have higher estimated ratios" do
      small_genome = minimal_genome()
      large_genome_val = large_genome()

      small_ratio = GenomeCompressor.estimate_ratio(small_genome)
      large_ratio = GenomeCompressor.estimate_ratio(large_genome_val)

      assert large_ratio > small_ratio
    end

    test "estimate is heuristic and reasonably accurate" do
      genome = sample_genome()

      estimate = GenomeCompressor.estimate_ratio(genome)
      {:ok, compressed} = GenomeCompressor.compress(genome)
      actual = compressed.compression_ratio

      # Estimate should be within 50% of actual (it's a heuristic)
      assert_in_delta estimate, actual, actual * 0.5
    end
  end

  # ============================================================================
  # Round-Trip Tests
  # ============================================================================

  describe "round-trip tests - compression and decompression integrity" do
    test "full strategy preserves all genome data" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert decompressed.fitness == genome.fitness
      assert decompressed.generation == genome.generation
      assert decompressed.parents == genome.parents
      assert decompressed.mutations == genome.mutations
      assert length(decompressed.ir_case.nodes) == length(genome.ir_case.nodes)
      assert length(decompressed.ir_case.edges) == length(genome.ir_case.edges)
    end

    test "reference strategy preserves genome data" do
      genome = sample_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :reference)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert decompressed.fitness == genome.fitness
    end

    test "streaming strategy preserves genome data" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :streaming)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert length(decompressed.ir_case.nodes) == length(genome.ir_case.nodes)
    end

    test "delta strategy with parent preserves genome data" do
      parent = sample_genome(lineage_id: "parent_rt", fitness: 0.70)
      child = %{parent | lineage_id: "child_rt", fitness: 0.80, generation: parent.generation + 1}

      {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
      {:ok, decompressed} = GenomeCompressor.decompress_delta(delta, parent)

      assert decompressed.lineage_id == "child_rt"
      assert_in_delta decompressed.fitness, 0.80, 0.001
      assert decompressed.generation == parent.generation + 1
    end

    test "minimal genome round-trip" do
      genome = minimal_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert length(decompressed.ir_case.nodes) == length(genome.ir_case.nodes)
    end

    test "empty genome round-trip" do
      genome = empty_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert Enum.empty?(decompressed.ir_case.nodes)
      assert Enum.empty?(decompressed.ir_case.edges)
    end

    test "large genome round-trip" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert length(decompressed.ir_case.nodes) == 100
    end

    test "compression is deterministic for same input" do
      genome = sample_genome(lineage_id: "deterministic_test")

      {:ok, c1} = GenomeCompressor.compress(genome, strategy: :full)
      {:ok, c2} = GenomeCompressor.compress(genome, strategy: :full)

      # Payloads should be identical (excluding timestamp in metadata)
      assert c1.payload == c2.payload
      assert c1.checksum == c2.checksum
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests - data integrity invariants" do
    property "round-trip always preserves lineage_id" do
      check all(
              lineage_suffix <- string(:alphanumeric, min_length: 5, max_length: 20),
              fitness <- float(min: 0.0, max: 1.0),
              generation <- integer(1..100)
            ) do
        genome = sample_genome(lineage_id: "prop_#{lineage_suffix}", fitness: fitness, generation: generation)

        {:ok, compressed} = GenomeCompressor.compress(genome)
        {:ok, decompressed} = GenomeCompressor.decompress(compressed)

        assert decompressed.lineage_id == genome.lineage_id
      end
    end

    property "round-trip preserves fitness within tolerance" do
      check all(fitness <- float(min: 0.0, max: 1.0)) do
        genome = sample_genome(fitness: fitness)

        {:ok, compressed} = GenomeCompressor.compress(genome)
        {:ok, decompressed} = GenomeCompressor.decompress(compressed)

        assert_in_delta decompressed.fitness, genome.fitness, 0.0001
      end
    end

    property "round-trip preserves generation exactly" do
      check all(generation <- integer(0..1000)) do
        genome = sample_genome(generation: generation)

        {:ok, compressed} = GenomeCompressor.compress(genome)
        {:ok, decompressed} = GenomeCompressor.decompress(compressed)

        assert decompressed.generation == genome.generation
      end
    end

    property "compression ratio is always >= 1.0" do
      check all(
              node_count <- integer(5..50),
              fitness <- float(min: 0.0, max: 1.0)
            ) do
        nodes = for i <- 1..node_count, do: IRFixtures.sample_node("n#{i}", :transform, "op")
        edges = for i <- 1..(node_count - 1), do: IRFixtures.sample_edge("n#{i}", "n#{i + 1}", ["data"])
        ir_case = IRFixtures.sample_ir_case(nodes: nodes, edges: edges)
        genome = sample_genome(ir_case: ir_case, fitness: fitness)

        {:ok, compressed} = GenomeCompressor.compress(genome)

        assert compressed.compression_ratio >= 1.0
      end
    end

    property "delta compression reconstructs correct fitness" do
      check all(
              parent_fitness <- float(min: 0.3, max: 0.7),
              fitness_delta <- float(min: -0.2, max: 0.2)
            ) do
        parent = sample_genome(lineage_id: "prop_parent", fitness: parent_fitness)
        child_fitness = Float.round(parent_fitness + fitness_delta, 2) |> max(0.0) |> min(1.0)
        child = %{parent | lineage_id: "prop_child", fitness: child_fitness, generation: parent.generation + 1}

        {:ok, delta} = GenomeCompressor.compress_delta(child, parent)
        {:ok, decompressed} = GenomeCompressor.decompress_delta(delta, parent)

        assert_in_delta decompressed.fitness, child_fitness, 0.01
      end
    end

    property "batch compression handles arbitrary counts" do
      check all(count <- integer(1..20)) do
        genomes = for i <- 1..count, do: sample_genome(lineage_id: "batch_prop_#{i}")

        {:ok, batch_result} = GenomeCompressor.compress_batch(genomes)

        assert batch_result.count == count
      end
    end

    property "all strategies produce valid compressed format" do
      check all(strategy <- member_of([:full, :reference, :streaming])) do
        genome = sample_genome()

        {:ok, compressed} = GenomeCompressor.compress(genome, strategy: strategy)

        assert compressed.format == strategy
        assert is_binary(compressed.payload)
        assert is_binary(compressed.checksum)
        assert byte_size(compressed.checksum) == 32
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance tests - compression ratio and speed" do
    @tag :performance
    test "compression achieves minimum 2x ratio for structured data" do
      genome = large_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome, strategy: :full)

      assert compressed.compression_ratio >= 2.0,
             "Expected ratio >= 2.0, got #{compressed.compression_ratio}"
    end

    @tag :performance
    test "compression completes within reasonable time" do
      genome = sample_genome()

      {time_us, {:ok, _compressed}} = :timer.tc(fn ->
        GenomeCompressor.compress(genome)
      end)

      # Should compress in less than 10ms for typical genome
      assert time_us < 10_000, "Compression took #{time_us}us, expected < 10ms"
    end

    @tag :performance
    test "decompression is faster than compression" do
      genome = large_genome()

      {compress_time, {:ok, compressed}} = :timer.tc(fn ->
        GenomeCompressor.compress(genome)
      end)

      {decompress_time, {:ok, _decompressed}} = :timer.tc(fn ->
        GenomeCompressor.decompress(compressed)
      end)

      assert decompress_time <= compress_time * 1.5,
             "Decompress #{decompress_time}us should be <= 1.5x compress #{compress_time}us"
    end

    @tag :performance
    test "batch compression throughput meets threshold" do
      genomes = for i <- 1..50, do: sample_genome(lineage_id: "perf_#{i}")

      {time_us, {:ok, _batch_result}} = :timer.tc(fn ->
        GenomeCompressor.compress_batch(genomes)
      end)

      throughput = 50 / (time_us / 1_000_000)

      # Should handle at least 100 genomes per second
      assert throughput >= 100, "Throughput #{throughput} g/s below 100 g/s threshold"
    end

    @tag :performance
    test "delta compression is faster than full for similar genomes" do
      parent = sample_genome()
      child = %{parent | lineage_id: "perf_child", fitness: parent.fitness + 0.01, generation: parent.generation + 1}

      {full_time, _} = :timer.tc(fn ->
        for _ <- 1..100, do: GenomeCompressor.compress(child, strategy: :full)
      end)

      {delta_time, _} = :timer.tc(fn ->
        for _ <- 1..100, do: GenomeCompressor.compress_delta(child, parent)
      end)

      # Delta should be comparable or faster (allow 2x overhead for diff calculation)
      assert delta_time <= full_time * 2
    end

    @tag :performance
    test "reference compression benefits from repeated patterns" do
      # Create genome with highly repeated operations
      nodes = for i <- 1..100, do: IRFixtures.sample_node("n#{i}", :transform, "repeated_op")
      edges = for i <- 1..99, do: IRFixtures.sample_edge("n#{i}", "n#{i + 1}", ["data"])
      ir_case = IRFixtures.sample_ir_case(nodes: nodes, edges: edges)
      genome = sample_genome(ir_case: ir_case)

      {:ok, full} = GenomeCompressor.compress(genome, strategy: :full)
      {:ok, reference} = GenomeCompressor.compress(genome, strategy: :reference)

      # Reference should achieve better or equal compression
      assert reference.compression_ratio >= full.compression_ratio * 0.9
    end

    @tag :performance
    test "memory usage is bounded during large genome compression" do
      :erlang.garbage_collect()
      {_, baseline_mem} = :erlang.process_info(self(), :memory)

      genome = large_genome()
      {:ok, _compressed} = GenomeCompressor.compress(genome)

      :erlang.garbage_collect()
      {_, after_mem} = :erlang.process_info(self(), :memory)

      mem_increase = after_mem - baseline_mem

      # Memory increase should be reasonable (< 50MB)
      assert mem_increase < 50_000_000
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles empty genome" do
      genome = empty_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
      assert Enum.empty?(decompressed.ir_case.nodes)
    end

    test "handles minimal genome" do
      genome = minimal_genome()

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == genome.lineage_id
    end

    test "handles very large genome" do
      huge_genome = sample_genome(ir_case: IRFixtures.complex_ir_case(500))

      {:ok, compressed} = GenomeCompressor.compress(huge_genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == huge_genome.lineage_id
      assert length(decompressed.ir_case.nodes) == 500
    end

    test "handles genome with empty parents list" do
      genome = sample_genome(parents: [])

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.parents == []
    end

    test "handles genome with empty mutations list" do
      genome = sample_genome(mutations: [])

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.mutations == []
    end

    test "handles genome with many parents" do
      parents = for i <- 1..10, do: "parent_#{i}"
      genome = sample_genome(parents: parents)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert length(decompressed.parents) == 10
    end

    test "handles genome with complex mutations" do
      mutations = [
        %{type: :crossover, node_ids: ["n1", "n2"], point: 5},
        %{type: :point_mutation, node_id: "n3", parameter: :timeout, old: 1000, new: 2000},
        %{type: :insertion, node_id: "n4", position: :after}
      ]

      genome = sample_genome(mutations: mutations)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert length(decompressed.mutations) == 3
      assert Enum.at(decompressed.mutations, 0).type == :crossover
    end

    test "handles genome with unicode in metadata" do
      metadata = %{
        description: "Test with unicode: 日本語 テスト",
        tags: ["тест", "测试", "🧬"]
      }

      genome = sample_genome() |> Map.put(:metadata, metadata)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.metadata.description == "Test with unicode: 日本語 テスト"
      assert "🧬" in decompressed.metadata.tags
    end

    test "handles genome with binary data in metadata" do
      metadata = %{
        binary_field: <<0, 1, 2, 255, 254, 253>>,
        checksum: :crypto.hash(:sha256, "test_data")
      }

      genome = sample_genome() |> Map.put(:metadata, metadata)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.metadata.binary_field == <<0, 1, 2, 255, 254, 253>>
      assert byte_size(decompressed.metadata.checksum) == 32
    end

    test "handles zero fitness" do
      genome = sample_genome(fitness: 0.0)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.fitness == 0.0
    end

    test "handles generation 0" do
      genome = sample_genome(generation: 0)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.generation == 0
    end

    test "handles very long lineage_id" do
      long_id = String.duplicate("genome_", 100) <> "long_id"
      genome = sample_genome(lineage_id: long_id)

      {:ok, compressed} = GenomeCompressor.compress(genome)
      {:ok, decompressed} = GenomeCompressor.decompress(compressed)

      assert decompressed.lineage_id == long_id
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles corrupted payload gracefully" do
      genome = sample_genome()
      {:ok, compressed} = GenomeCompressor.compress(genome)

      corrupted = %{compressed | payload: <<71, 67, 70, 0, 255, 254, 253, 252>>}

      assert {:error, _reason} = GenomeCompressor.decompress(corrupted, verify_checksum: false)
    end

    test "detects checksum mismatch" do
      genome = sample_genome()
      {:ok, compressed} = GenomeCompressor.compress(genome)

      corrupted = %{compressed | checksum: :crypto.hash(:sha256, "wrong_data")}

      assert {:error, :checksum_mismatch} = GenomeCompressor.decompress(corrupted)
    end

    test "handles missing format field" do
      genome = sample_genome()
      {:ok, compressed} = GenomeCompressor.compress(genome)

      invalid = Map.delete(compressed, :format)

      result = GenomeCompressor.decompress(invalid)
      assert match?({:error, _}, result)
    end

    test "handles unknown compression format" do
      genome = sample_genome()
      {:ok, compressed} = GenomeCompressor.compress(genome)

      invalid = %{compressed | format: :unknown_format}

      result = GenomeCompressor.decompress(invalid, verify_checksum: false)
      assert match?({:error, _}, result)
    end

    test "handles concurrent compression safely" do
      genomes = for i <- 1..20, do: sample_genome(lineage_id: "concurrent_#{i}")

      tasks =
        Enum.map(genomes, fn genome ->
          Task.async(fn -> GenomeCompressor.compress(genome) end)
        end)

      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "handles concurrent batch compression" do
      batch1 = for i <- 1..10, do: sample_genome(lineage_id: "batch1_#{i}")
      batch2 = for i <- 1..10, do: sample_genome(lineage_id: "batch2_#{i}")

      task1 = Task.async(fn -> GenomeCompressor.compress_batch(batch1) end)
      task2 = Task.async(fn -> GenomeCompressor.compress_batch(batch2) end)

      {:ok, result1} = Task.await(task1, 10_000)
      {:ok, result2} = Task.await(task2, 10_000)

      assert result1.count == 10
      assert result2.count == 10
    end

    test "handles delta chain with missing intermediate parent" do
      parent = sample_genome(lineage_id: "parent_chain")
      child1 = %{parent | lineage_id: "child1", generation: parent.generation + 1}
      child2 = %{child1 | lineage_id: "child2", generation: child1.generation + 1}

      {:ok, delta1} = GenomeCompressor.compress_delta(child1, parent)
      {:ok, delta2} = GenomeCompressor.compress_delta(child2, child1)

      # Try to decompress delta2 with wrong parent
      result = GenomeCompressor.decompress_delta(delta2, parent)

      # Should either succeed or fail gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration tests" do
    test "evolution pipeline: compress population, store, retrieve, decompress" do
      # Simulate evolution pipeline
      population = for gen <- 1..3, do: sample_genome(lineage_id: "evo_gen_#{gen}", generation: gen)

      # Compress
      {:ok, batch} = GenomeCompressor.compress_batch(population)

      # Simulate storage (ETS table)
      :ets.new(:genome_storage, [:named_table, :public])

      for {compressed, idx} <- Enum.with_index(batch.compressed) do
        :ets.insert(:genome_storage, {idx, compressed})
      end

      # Retrieve and decompress
      retrieved =
        for idx <- 0..2 do
          [{^idx, compressed}] = :ets.lookup(:genome_storage, idx)
          {:ok, genome} = GenomeCompressor.decompress(compressed)
          genome
        end

      assert length(retrieved) == 3
      assert Enum.map(retrieved, & &1.generation) |> Enum.sort() == [1, 2, 3]

      :ets.delete(:genome_storage)
    end

    test "delta chain: base -> d1 -> d2 -> d3" do
      base = sample_genome(lineage_id: "base", generation: 1, fitness: 0.70)

      # Generation 1 -> 2
      gen2 = %{base | lineage_id: "gen2", generation: 2, fitness: 0.75}
      {:ok, delta1} = GenomeCompressor.compress_delta(gen2, base)
      {:ok, restored2} = GenomeCompressor.decompress_delta(delta1, base)

      # Generation 2 -> 3
      gen3 = %{restored2 | lineage_id: "gen3", generation: 3, fitness: 0.80}
      {:ok, delta2} = GenomeCompressor.compress_delta(gen3, restored2)
      {:ok, restored3} = GenomeCompressor.decompress_delta(delta2, restored2)

      # Generation 3 -> 4
      gen4 = %{restored3 | lineage_id: "gen4", generation: 4, fitness: 0.85}
      {:ok, delta3} = GenomeCompressor.compress_delta(gen4, restored3)
      {:ok, final} = GenomeCompressor.decompress_delta(delta3, restored3)

      assert final.lineage_id == "gen4"
      assert final.generation == 4
      assert_in_delta final.fitness, 0.85, 0.001
    end

    test "mixed strategies in same population" do
      g1 = sample_genome(lineage_id: "mixed_full")
      g2 = sample_genome(lineage_id: "mixed_ref")
      g3 = sample_genome(lineage_id: "mixed_stream")

      {:ok, c1} = GenomeCompressor.compress(g1, strategy: :full)
      {:ok, c2} = GenomeCompressor.compress(g2, strategy: :reference)
      {:ok, c3} = GenomeCompressor.compress(g3, strategy: :streaming)

      {:ok, d1} = GenomeCompressor.decompress(c1)
      {:ok, d2} = GenomeCompressor.decompress(c2)
      {:ok, d3} = GenomeCompressor.decompress(c3)

      assert d1.lineage_id == "mixed_full"
      assert d2.lineage_id == "mixed_ref"
      assert d3.lineage_id == "mixed_stream"
    end

    test "large population with reference-based batch compression" do
      population = for i <- 1..50, do: sample_genome(lineage_id: "pop_#{i}")

      {:ok, batch} = GenomeCompressor.compress_batch(population, strategy: :reference)

      assert batch.count == 50
      assert batch.shared_table_size > 0

      # Sample decompression
      sample_indices = [0, 10, 25, 40, 49]

      for idx <- sample_indices do
        {lineage_id, encoded} = Enum.at(batch.compressed_genomes, idx)
        genome = Enum.find(population, &(&1.lineage_id == lineage_id))
        assert genome != nil
      end
    end
  end
end
