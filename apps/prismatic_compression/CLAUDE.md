# CLAUDE.md - Prismatic Compression

## Overview

`prismatic_compression` provides data compression and decompression utilities supporting multiple algorithms for efficient data storage and transfer.

## Purpose

- **Multi-Algorithm Support** - gzip, zstd, lz4, snappy
- **Streaming Compression** - Handle large data efficiently
- **Automatic Selection** - Choose optimal algorithm
- **Transparent Integration** - Easy to use with storage adapters

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticCompression` | Main API |
| `PrismaticCompression.Gzip` | Gzip implementation |
| `PrismaticCompression.Zstd` | Zstandard implementation |
| `PrismaticCompression.Lz4` | LZ4 implementation |

## Usage

```elixir
# Compress data
{:ok, compressed} = PrismaticCompression.compress(data, :zstd)

# Decompress data
{:ok, original} = PrismaticCompression.decompress(compressed, :zstd)

# Auto-detect compression
{:ok, original} = PrismaticCompression.decompress(data)

# Stream compression
File.stream!("large_file.txt")
|> PrismaticCompression.compress_stream(:gzip)
|> Stream.into(File.stream!("large_file.txt.gz"))
|> Stream.run()
```

## Supported Algorithms

| Algorithm | Ratio | Speed | Use Case |
|-----------|-------|-------|----------|
| gzip | High | Medium | General purpose |
| zstd | High | Fast | Best balance |
| lz4 | Low | Very Fast | Real-time |
| snappy | Low | Very Fast | Network transfer |

## Dependencies

- `prismatic_core` - Core utilities
- `zstd` - Zstandard bindings
- `lz4` - LZ4 bindings

## Testing

```bash
cd apps/prismatic_compression
mix test
```

## Configuration

```elixir
config :prismatic_compression,
  default_algorithm: :zstd,
  compression_level: 3
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
