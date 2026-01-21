# Prismatic Compression

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Context compression system for Prismatic Platform with 4-level compression and guaranteed ≥80% information retention.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Claude Integration](../prismatic_claude/README.md)** - Session context compression

---

## Features

- **4 Compression Levels**: Light (2:1), Medium (5:1), Heavy (10:1), Extreme (20:1)
- **Information Retention**: Guaranteed ≥80% across all levels
- **Self-Referential**: Can compress its own source code
- **Parallel Processing**: Batch compression with configurable concurrency
- **Performance Optimized**: <500ms for 50KB documents
- **Comprehensive Testing**: 40 tests with 100% API coverage

## Quick Start

```elixir
# Add to your dependencies
defp deps do
  [
    {:prismatic_compression, in_umbrella: true}
  ]
end

# Basic compression
{:ok, result} = PrismaticCompression.compress(document, :medium)
IO.puts("Original: #{result.original_size} bytes")
IO.puts("Compressed: #{result.compressed_size} bytes")
IO.puts("Ratio: #{result.compression_ratio}:1")
IO.puts("Retention: #{result.retention_percentage}%")

# Batch compression
documents = ["doc1", "doc2", "doc3"]
{:ok, results} = PrismaticCompression.compress_batch(documents, :light)

# Self-compression
{:ok, result} = PrismaticCompression.compress_self(:heavy)
```

## Compression Levels

| Level    | Target Ratio | Use Case                           |
|----------|-------------|-------------------------------------|
| `:light`   | 2:1         | Preserve most details, fast         |
| `:medium`  | 5:1         | Balanced compression and retention  |
| `:heavy`   | 10:1        | Aggressive compression, key points  |
| `:extreme` | 20:1        | Maximum compression, essentials only|

## API Reference

### Main Functions

#### `compress/3`

Compresses a document using the specified level.

```elixir
@spec compress(String.t(), compression_level(), keyword()) ::
  {:ok, compression_result()} | {:error, atom()}

# Examples
{:ok, result} = PrismaticCompression.compress(doc, :light)
{:ok, result} = PrismaticCompression.compress(doc, :medium, min_retention: 85.0)
```

#### `compress_batch/3`

Compresses multiple documents in parallel.

```elixir
@spec compress_batch([String.t()], compression_level(), keyword()) ::
  {:ok, [compression_result()]} | {:error, {integer(), atom()}}

# Examples
{:ok, results} = PrismaticCompression.compress_batch(docs, :light)
{:ok, results} = PrismaticCompression.compress_batch(docs, :medium, parallel: false)
```

#### `compress_self/2`

Compresses the module's own source code (dogfooding).

```elixir
@spec compress_self(compression_level(), keyword()) ::
  {:ok, compression_result()} | {:error, atom()}

# Example
{:ok, result} = PrismaticCompression.compress_self(:heavy)
```

#### `level_info/1`

Gets information about a compression level.

```elixir
@spec level_info(compression_level()) :: {:ok, map()} | {:error, :invalid_level}

# Example
{:ok, info} = PrismaticCompression.level_info(:medium)
# => %{level: :medium, ratio: 5.0, target_retention: 80.0, characteristics: "..."}
```

#### `list_levels/0`

Lists all available compression levels.

```elixir
@spec list_levels() :: [map()]

# Example
levels = PrismaticCompression.list_levels()
# => [%{level: :light, ...}, %{level: :medium, ...}, ...]
```

#### `estimate/2`

Estimates compression metrics without performing compression.

```elixir
@spec estimate(String.t(), compression_level()) :: {:ok, map()} | {:error, atom()}

# Example
{:ok, estimate} = PrismaticCompression.estimate(doc, :medium)
# => %{original_size: 1000, estimated_compressed_size: 200, ...}
```

## Compression Result

All compression functions return a result map with the following structure:

```elixir
%{
  original: String.t(),              # Original document
  compressed: String.t(),            # Compressed document
  original_size: integer(),          # Original size in bytes
  compressed_size: integer(),        # Compressed size in bytes
  compression_ratio: float(),        # Actual compression ratio
  retention_percentage: float(),     # Information retention %
  duration_ms: integer(),            # Compression time in ms
  level: atom(),                     # Compression level used
  target_ratio: float(),             # Target compression ratio
  min_retention: float(),            # Minimum retention guaranteed
  metadata: %{
    preserve_structure: boolean(),
    self_referential: boolean(),
    engine_version: String.t(),
    timestamp: String.t()
  }
}
```

## Error Handling

The module returns descriptive error tuples:

```elixir
{:error, :invalid_input}        # Non-string or invalid type
{:error, :empty_document}       # Zero-length document
{:error, :document_too_large}   # >10MB document
{:error, :invalid_level}        # Unknown compression level
{:error, :retention_too_low}    # Failed to meet min_retention
{:error, :compression_failed}   # Engine failure
```

## Options

All compression functions accept optional keyword arguments:

- `:min_retention` - Minimum retention percentage (default: 80.0)
- `:max_duration_ms` - Maximum compression time in ms (default: 500)
- `:preserve_structure` - Preserve document structure (default: true)
- `:metadata` - Additional metadata map to include
- `:parallel` - Enable parallel compression for batch (default: true)
- `:max_concurrency` - Maximum parallel tasks (default: System.schedulers_online())

## Performance

### Benchmarks

- **Small documents** (<1KB): <5ms per document
- **Medium documents** (1-10KB): <50ms per document
- **Large documents** (10-50KB): <500ms per document
- **Batch processing**: ~100 documents/second (parallel)

### Memory Usage

- O(n) where n = document size
- Minimal overhead for compression metadata
- Safe for concurrent processing

## Testing

```bash
# Run all tests
mix test

# Run without performance tests
mix test --exclude performance

# Run with coverage
mix test --cover

# Run demo
mix run demo.exs
```

## Example: Document Compression Pipeline

```elixir
defmodule MyApp.DocumentProcessor do
  alias PrismaticCompression

  def process_documents(documents) do
    # Estimate total compression
    estimates = Enum.map(documents, fn doc ->
      {:ok, est} = PrismaticCompression.estimate(doc, :medium)
      est
    end)

    total_original = Enum.sum(Enum.map(estimates, & &1.original_size))
    total_estimated = Enum.sum(Enum.map(estimates, & &1.estimated_compressed_size))

    IO.puts("Estimated compression: #{total_original} -> #{total_estimated} bytes")

    # Perform actual compression
    {:ok, results} = PrismaticCompression.compress_batch(
      documents,
      :medium,
      max_concurrency: 4
    )

    # Verify retention
    low_retention = Enum.filter(results, & &1.retention_percentage < 85.0)

    if length(low_retention) > 0 do
      IO.warn("#{length(low_retention)} documents had low retention")
    end

    results
  end
end
```

## Architecture

```
PrismaticCompression (API Layer)
  ├── Input Validation
  ├── Level Selection
  └── PrismaticCompression.Engine (Compression Logic)
      ├── Light Compression (2:1)
      ├── Medium Compression (5:1)
      ├── Heavy Compression (10:1)
      └── Extreme Compression (20:1)
```

## Contributing

This module is part of the Prismatic Platform. See the main platform documentation for contribution guidelines.

## AIAD Integration

### Related Agents
- **[compression-specialist](.aiad/agents/)** - Document compression expertise
- **[context-coordinator](.aiad/agents/)** - Session context management

### Related Commands
- **/compress** - Document compression command
- **/session-compress** - Session context compression

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Claude Integration](../prismatic_claude/README.md)** - Session context
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

**Status**: Production Ready ✅
**Version**: 1.0.0
**Last Updated**: 2025-11-19
