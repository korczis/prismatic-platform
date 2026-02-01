+++
title = "Prismatic Compression"
weight = 63
[extra]
icon = "archive-box-arrow-down"
color = "zinc"
description = "Data compression and archival for efficient storage and network transfer"
category = "Infrastructure"
files = "65"
status = "Production"
+++

## Overview

Prismatic Compression provides data compression and archival services for the platform. It handles efficient storage of historical OSINT data, network transfer optimization, and long-term data archival with configurable compression algorithms and retention policies.

## Key Features

### Compression Algorithms
- Zstandard (zstd) for general-purpose compression
- LZ4 for high-speed, moderate compression
- Gzip for compatibility with external systems
- Adaptive algorithm selection based on data type

### Archival
- Time-based data archival with compression
- Cold storage tier management
- Retrieval with transparent decompression
- Retention policy enforcement

### Transfer Optimization
- HTTP response compression
- WebSocket frame compression
- Inter-node data transfer compression
- Streaming compression for large datasets

## Usage

```elixir
# Compress data
{:ok, compressed} = PrismaticCompression.compress(data, algorithm: :zstd, level: 3)

# Archive old data
{:ok, archived} = PrismaticCompression.archive(:signals, older_than: ~D[2025-01-01])

# Transparent decompression on read
{:ok, data} = PrismaticCompression.read_archived(archive_id)
```
