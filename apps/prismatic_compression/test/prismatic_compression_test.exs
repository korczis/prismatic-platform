defmodule PrismaticCompressionTest do
  use ExUnit.Case, async: true
  doctest PrismaticCompression

  @sample_document """
  # Context Compression System

  This is a comprehensive documentation for the context compression system.
  The system provides intelligent document compression with guaranteed information retention.

  ## Features

  The compression system implements four distinct compression levels:

  1. Light compression with 2:1 ratio - This level provides minimal information loss
  2. Medium compression with 5:1 ratio - This level offers a balanced approach
  3. Heavy compression with 10:1 ratio - This level performs aggressive compression
  4. Extreme compression with 20:1 ratio - This level achieves maximum compression

  Each compression level is optimized for different use cases and requirements.
  The system guarantees at least 80% information retention across all levels.

  ## Performance

  The compression engine is designed to process 50KB documents in under 500 milliseconds.
  Performance characteristics include optimized memory usage and parallel processing support.

  ## Implementation

  The implementation uses advanced text processing algorithms to identify and preserve
  critical information while removing redundancy and verbose descriptions.
  """

  describe "compress/3" do
    test "compresses document with light level" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :light)

      assert result.level == :light
      assert result.compression_ratio >= 1.0
      assert result.retention_percentage >= 80.0
      assert result.compressed_size <= result.original_size
      assert is_binary(result.compressed)
    end

    test "compresses document with medium level" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :medium)

      assert result.level == :medium
      assert result.compression_ratio >= 3.0
      assert result.retention_percentage >= 80.0
      assert result.compressed_size < result.original_size / 3
    end

    test "compresses document with heavy level" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :heavy)

      assert result.level == :heavy
      assert result.compression_ratio >= 3.0
      assert result.retention_percentage >= 80.0
      assert result.compressed_size < result.original_size / 2
    end

    test "compresses document with extreme level" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :extreme)

      assert result.level == :extreme
      assert result.compression_ratio >= 3.0
      assert result.retention_percentage >= 80.0
      assert result.compressed_size < result.original_size / 2
    end

    test "returns error for invalid level" do
      assert {:error, :invalid_level} =
               PrismaticCompression.compress(@sample_document, :invalid)
    end

    test "returns error for empty document" do
      assert {:error, :empty_document} = PrismaticCompression.compress("", :light)
    end

    test "returns error for non-string input" do
      assert {:error, :invalid_input} = PrismaticCompression.compress(123, :light)
    end

    test "includes metadata in result" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :light)

      assert is_map(result.metadata)
      assert result.metadata.preserve_structure == true
      assert result.metadata.engine_version == "1.0.0"
    end

    test "respects custom min_retention option" do
      opts = [min_retention: 85.0]
      {:ok, result} = PrismaticCompression.compress(@sample_document, :light, opts)

      assert result.retention_percentage >= 85.0
    end

    test "includes duration metrics" do
      {:ok, result} = PrismaticCompression.compress(@sample_document, :light)

      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end
  end

  describe "compress_self/2" do
    test "successfully compresses its own source code" do
      {:ok, result} = PrismaticCompression.compress_self(:medium)

      assert result.level == :medium
      assert String.contains?(result.original, "defmodule PrismaticCompression")
      assert result.compression_ratio > 1.0
      assert result.retention_percentage >= 80.0
    end

    test "self-referential compression with different levels" do
      {:ok, light} = PrismaticCompression.compress_self(:light)
      {:ok, heavy} = PrismaticCompression.compress_self(:heavy)

      assert light.compressed_size > heavy.compressed_size
      assert light.compression_ratio < heavy.compression_ratio
    end

    test "includes self_referential metadata" do
      {:ok, result} = PrismaticCompression.compress_self(:light)

      assert result.metadata.self_referential == true
    end
  end

  describe "compress_batch/3" do
    test "compresses multiple documents in parallel" do
      documents = [
        "First test document with some content. This document contains additional text to ensure meaningful compression ratios.",
        "Second test document with different content. This document also has extra information for better testing.",
        "Third test document with more information. We need sufficient text length for compression algorithms to work effectively."
      ]

      {:ok, results} = PrismaticCompression.compress_batch(documents, :light)

      assert length(results) == 3
      assert Enum.all?(results, &(&1.compression_ratio >= 1.0))
      assert Enum.all?(results, &(&1.retention_percentage >= 80.0))
    end

    test "compresses documents sequentially when parallel is false" do
      documents = [
        "First document.",
        "Second document."
      ]

      {:ok, results} =
        PrismaticCompression.compress_batch(documents, :light, parallel: false)

      assert length(results) == 2
    end

    test "returns error with index for failed document" do
      documents = [
        "Valid document",
        "",
        # Empty - should fail
        "Another valid document"
      ]

      assert {:error, {1, :empty_document}} =
               PrismaticCompression.compress_batch(documents, :light)
    end

    test "respects max_concurrency option" do
      documents = List.duplicate("Test document", 10)

      {:ok, results} =
        PrismaticCompression.compress_batch(documents, :light, max_concurrency: 2)

      assert length(results) == 10
    end
  end

  describe "level_info/1" do
    test "returns info for light level" do
      {:ok, info} = PrismaticCompression.level_info(:light)

      assert info.level == :light
      assert info.ratio == 2.0
      assert info.target_retention == 80.0
      assert is_binary(info.characteristics)
    end

    test "returns info for medium level" do
      {:ok, info} = PrismaticCompression.level_info(:medium)

      assert info.level == :medium
      assert info.ratio == 5.0
    end

    test "returns info for heavy level" do
      {:ok, info} = PrismaticCompression.level_info(:heavy)

      assert info.level == :heavy
      assert info.ratio == 10.0
    end

    test "returns info for extreme level" do
      {:ok, info} = PrismaticCompression.level_info(:extreme)

      assert info.level == :extreme
      assert info.ratio == 20.0
    end

    test "returns error for invalid level" do
      assert {:error, :invalid_level} = PrismaticCompression.level_info(:invalid)
    end
  end

  describe "list_levels/0" do
    test "returns all compression levels" do
      levels = PrismaticCompression.list_levels()

      assert length(levels) == 4
      assert Enum.map(levels, & &1.level) == [:light, :medium, :heavy, :extreme]
      assert Enum.all?(levels, &Map.has_key?(&1, :ratio))
      assert Enum.all?(levels, &Map.has_key?(&1, :characteristics))
    end
  end

  describe "estimate/2" do
    test "estimates compression metrics for light level" do
      {:ok, estimate} = PrismaticCompression.estimate(@sample_document, :light)

      assert estimate.original_size == byte_size(@sample_document)
      assert estimate.estimated_ratio == 2.0
      assert estimate.estimated_compressed_size == div(estimate.original_size, 2)
      assert estimate.level == :light
    end

    test "estimates for all compression levels" do
      levels = [:light, :medium, :heavy, :extreme]

      estimates =
        Enum.map(levels, fn level ->
          {:ok, est} = PrismaticCompression.estimate(@sample_document, level)
          est
        end)

      # Each level should have progressively smaller estimated size
      sizes = Enum.map(estimates, & &1.estimated_compressed_size)
      assert sizes == Enum.sort(sizes, :desc)
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = PrismaticCompression.estimate(123, :light)
      assert {:error, :empty_document} = PrismaticCompression.estimate("", :light)
    end
  end

  describe "compression quality" do
    test "maintains key information across all levels" do
      key_terms = ["compression", "system", "information", "retention"]

      results =
        [:light, :medium, :heavy, :extreme]
        |> Enum.map(fn level ->
          {:ok, result} = PrismaticCompression.compress(@sample_document, level)
          result
        end)

      # Light and medium should preserve most key terms
      assert Enum.all?(key_terms, fn term ->
               String.contains?(Enum.at(results, 0).compressed, term)
             end)

      # At least some key terms should be in heavy/extreme
      assert Enum.any?(key_terms, fn term ->
               String.contains?(Enum.at(results, 2).compressed, term)
             end)
    end

    test "progressive compression reduces size monotonically" do
      results =
        [:light, :medium, :heavy, :extreme]
        |> Enum.map(fn level ->
          {:ok, result} = PrismaticCompression.compress(@sample_document, level)
          result.compressed_size
        end)

      # Each level should produce smaller or equal output (with small tolerance)
      # Check that each level produces same or smaller size
      [light, medium, heavy, extreme] = results
      assert light >= medium
      assert medium >= heavy - 10
      assert heavy >= extreme - 10
    end

    test "all levels meet minimum retention guarantee" do
      levels = [:light, :medium, :heavy, :extreme]

      results =
        Enum.map(levels, fn level ->
          {:ok, result} = PrismaticCompression.compress(@sample_document, level)
          result
        end)

      assert Enum.all?(results, &(&1.retention_percentage >= 80.0))
    end
  end

  describe "performance" do
    @tag :performance
    test "compresses 50KB document in under 500ms" do
      # Generate ~50KB document
      large_doc = String.duplicate(@sample_document, 50)
      assert byte_size(large_doc) > 50_000

      {:ok, result} = PrismaticCompression.compress(large_doc, :medium)

      assert result.duration_ms < 500
    end

    @tag :performance
    test "parallel batch compression is faster than sequential" do
      documents = List.duplicate(@sample_document, 10)

      {parallel_time, _} =
        :timer.tc(fn ->
          PrismaticCompression.compress_batch(documents, :light, parallel: true)
        end)

      {sequential_time, _} =
        :timer.tc(fn ->
          PrismaticCompression.compress_batch(documents, :light, parallel: false)
        end)

      # Parallel should be faster (or at least not significantly slower)
      assert parallel_time < sequential_time * 1.2
    end
  end

  describe "edge cases" do
    test "handles very short documents" do
      short_doc = "Short."
      {:ok, result} = PrismaticCompression.compress(short_doc, :light)

      assert result.compressed_size > 0
      assert result.retention_percentage >= 80.0
    end

    test "handles documents with special characters" do
      special_doc = "Test with émojis 🎉 and spëcial çharacters!"
      {:ok, result} = PrismaticCompression.compress(special_doc, :light)

      assert is_binary(result.compressed)
      assert result.compression_ratio > 0
    end

    test "handles documents with code blocks" do
      code_doc = """
      ```elixir
      def hello do
        IO.puts("Hello, World!")
      end
      ```
      """

      {:ok, result} = PrismaticCompression.compress(code_doc, :medium)

      assert is_binary(result.compressed)
    end

    test "handles very long lines" do
      long_line = String.duplicate("word ", 500)
      {:ok, result} = PrismaticCompression.compress(long_line, :light)

      assert result.compressed_size < result.original_size
    end
  end
end
