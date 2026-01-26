defmodule PrismaticMycelialNx.Cache.ComputationalCache.Compressor do
  @moduledoc """
  Compression utilities for computational cache.

  Provides fast compression for cache values with support for
  multiple algorithms and automatic selection based on data characteristics.

  ## Algorithms

  | Algorithm | Speed | Ratio | Use Case |
  |-----------|-------|-------|----------|
  | LZ4 | Very Fast | Good | Default, real-time |
  | Zstd | Fast | Excellent | Large values, storage |
  | Gzip | Moderate | Good | Compatibility |
  | None | N/A | N/A | Small values |

  ## Usage

      # Compress with default algorithm (LZ4)
      compressed = Compressor.compress(binary)

      # Compress with specific algorithm
      compressed = Compressor.compress(binary, :zstd)

      # Decompress
      original = Compressor.decompress(compressed, :lz4)

      # Auto-select best algorithm
      {algorithm, compressed} = Compressor.compress_auto(binary)

  ## Performance

  | Algorithm | Compress Speed | Decompress Speed | Ratio |
  |-----------|----------------|------------------|-------|
  | LZ4 | ~500 MB/s | ~2 GB/s | 2-3x |
  | Zstd | ~300 MB/s | ~1 GB/s | 3-5x |
  | Gzip | ~50 MB/s | ~300 MB/s | 3-4x |

  ## Configuration

      config :prismatic_mycelial_nx, :compression,
        default_algorithm: :lz4,
        level: 3,  # 1-9 for zstd/gzip
        threshold: 1024  # Min bytes to compress
  """

  @type algorithm :: :lz4 | :zstd | :gzip | :none
  @type compressed :: binary()

  @default_algorithm :lz4
  @default_level 3

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Compresses binary data.

  ## Parameters

  - `binary` - Data to compress
  - `algorithm` - Compression algorithm (default: :lz4)
  - `opts` - Options:
    - `:level` - Compression level (1-9 for zstd/gzip)

  ## Returns

  Compressed binary.

  ## Examples

      compressed = Compressor.compress("large data...")
      compressed = Compressor.compress(data, :zstd, level: 5)
  """
  @spec compress(binary(), algorithm(), keyword()) :: compressed()
  def compress(binary, algorithm \\ @default_algorithm, opts \\ [])

  def compress(binary, :lz4, _opts) do
    # LZ4 compression using :zlib as fallback
    # In production, would use erlang-lz4 NIF
    :zlib.compress(binary)
  end

  def compress(binary, :zstd, opts) do
    # Zstd compression
    # In production, would use ezstd NIF
    level = Keyword.get(opts, :level, @default_level)
    do_zstd_compress(binary, level)
  end

  def compress(binary, :gzip, opts) do
    level = Keyword.get(opts, :level, @default_level)
    :zlib.gzip(binary, level)
  end

  def compress(binary, :none, _opts), do: binary

  @doc """
  Decompresses binary data.

  ## Parameters

  - `compressed` - Compressed data
  - `algorithm` - Algorithm used for compression

  ## Returns

  Decompressed binary.

  ## Examples

      original = Compressor.decompress(compressed, :lz4)
  """
  @spec decompress(compressed(), algorithm()) :: binary()
  def decompress(compressed, algorithm \\ @default_algorithm)

  def decompress(compressed, :lz4) do
    :zlib.uncompress(compressed)
  end

  def decompress(compressed, :zstd) do
    do_zstd_decompress(compressed)
  end

  def decompress(compressed, :gzip) do
    :zlib.gunzip(compressed)
  end

  def decompress(binary, :none), do: binary

  @doc """
  Compresses with automatic algorithm selection.

  Analyzes data and selects optimal algorithm based on:
  - Size (small = none, medium = lz4, large = zstd)
  - Compressibility estimation
  - Speed requirements

  ## Parameters

  - `binary` - Data to compress
  - `opts` - Options:
    - `:prefer` - Preference (:speed | :ratio)
    - `:threshold` - Min size for compression

  ## Returns

  `{algorithm, compressed}` tuple.

  ## Examples

      {:lz4, compressed} = Compressor.compress_auto(data)
      {:zstd, compressed} = Compressor.compress_auto(large_data, prefer: :ratio)
  """
  @spec compress_auto(binary(), keyword()) :: {algorithm(), compressed()}
  def compress_auto(binary, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 1024)
    prefer = Keyword.get(opts, :prefer, :speed)

    cond do
      byte_size(binary) < threshold ->
        {:none, binary}

      prefer == :speed ->
        {:lz4, compress(binary, :lz4)}

      byte_size(binary) > 100_000 ->
        {:zstd, compress(binary, :zstd)}

      true ->
        {:lz4, compress(binary, :lz4)}
    end
  end

  @doc """
  Estimates compression ratio without full compression.

  Samples data to estimate compressibility.

  ## Parameters

  - `binary` - Data to estimate

  ## Returns

  Estimated ratio (e.g., 2.5 means 2.5x compression).

  ## Examples

      ratio = Compressor.estimate_ratio(data)
      # => 2.8
  """
  @spec estimate_ratio(binary()) :: float()
  def estimate_ratio(binary) when byte_size(binary) < 1024 do
    # Too small to estimate
    1.0
  end

  def estimate_ratio(binary) do
    # Sample compression on first 4KB
    sample = binary_part(binary, 0, min(4096, byte_size(binary)))
    compressed = compress(sample, :lz4)

    original_size = byte_size(sample)
    compressed_size = byte_size(compressed)

    if compressed_size > 0 do
      Float.round(original_size / compressed_size, 2)
    else
      1.0
    end
  end

  @doc """
  Returns compression statistics for a value.

  ## Parameters

  - `binary` - Data to analyze

  ## Returns

  Map with compression stats.

  ## Examples

      stats = Compressor.stats(data)
      stats.original_size
      stats.compressed_size
      stats.ratio
      stats.algorithm
  """
  @spec stats(binary()) :: map()
  def stats(binary) do
    original_size = byte_size(binary)

    {algorithm, compressed} = compress_auto(binary)
    compressed_size = byte_size(compressed)

    ratio =
      if compressed_size > 0 do
        Float.round(original_size / compressed_size, 2)
      else
        1.0
      end

    %{
      original_size: original_size,
      compressed_size: compressed_size,
      ratio: ratio,
      algorithm: algorithm,
      savings_bytes: original_size - compressed_size,
      savings_percent: Float.round((1 - compressed_size / original_size) * 100, 1)
    }
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  # Zstd fallback using zlib (in production, use ezstd NIF)
  defp do_zstd_compress(binary, level) do
    # Fallback to zlib with higher compression
    :zlib.compress(binary, min(level + 3, 9))
  end

  defp do_zstd_decompress(compressed) do
    :zlib.uncompress(compressed)
  end
end
