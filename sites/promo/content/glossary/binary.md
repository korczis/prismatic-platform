+++
title = "Binary"
weight = 50
[extra]
description = "In Elixir/BEAM, a contiguous sequence of bytes used for efficient string representation, file I/O, network data, and protocol encoding -- the fundamental data type for raw byte manipulation"
category = "architecture"
related_terms = ["compile-time", "artifact", "aes", "csv", "cache"]
tags = ["glossary", "binary", "elixir", "beam", "bytes", "string", "io", "encoding", "protocol", "otp"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Binaries are the BEAM's fundamental byte sequence type, powering efficient string handling, network I/O, and cryptographic operations throughout the Prismatic Platform"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["binary", "Elixir binary", "BEAM binary", "byte sequence", "bitstring", "binary pattern matching", "iodata", "binary heap", "reference-counted binary"]
image = "/images/sections/glossary.png"
image_alt = "Binary - Prismatic Platform"
word_count = 880
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

In Elixir and the BEAM virtual machine, a binary is a contiguous sequence of bytes represented as a first-class data type. Binaries serve as the foundation for strings (Elixir strings are UTF-8 encoded binaries), file I/O operations, network protocol data, cryptographic operations, and any scenario requiring raw byte manipulation. The BEAM provides two storage strategies for binaries: heap binaries (up to 64 bytes, stored directly in process heap) and reference-counted binaries (larger than 64 bytes, stored in a shared binary heap with reference counting for efficient sharing between processes).

In the Prismatic Platform, binaries are used extensively for HTTP response handling in OSINT adapters, AES encryption operations, CSV parsing, and Phoenix channel data transmission.

## Technical Deep Dive

### Binary Types in BEAM

| Type | Size | Storage | GC Behavior |
|------|------|---------|-------------|
| **Heap binary** | <= 64 bytes | Process heap | Normal process GC |
| **Refc binary** | > 64 bytes | Shared binary heap | Reference-counted |
| **Sub-binary** | Any | Points to existing binary | Shares parent reference |
| **Match context** | N/A | Optimized for pattern matching | Temporary |

### Binary Pattern Matching

```elixir
# Fixed-size fields
<<header::binary-size(4), payload::binary>> = data

# Integer extraction
<<version::8, length::16, body::binary>> = packet

# UTF-8 string matching
<<first::utf8, rest::binary>> = "hello"
# first = 104 (codepoint for 'h')

# Bitstring (sub-byte) matching
<<flag::1, value::7>> = <<0b10000001>>
# flag = 1, value = 1
```

## Architecture and Implementation

```elixir
defmodule PrismaticOsintCore.BinaryParser do
  @moduledoc """
  Efficient binary parsing for OSINT adapter response processing.
  Uses binary pattern matching for zero-copy extraction of
  structured data from raw HTTP response bodies.
  """

  @type parse_result :: {:ok, map()} | {:error, :invalid_format}

  @spec parse_response(binary(), atom()) :: parse_result()
  def parse_response(body, :json) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, _} -> {:error, :invalid_format}
    end
  end

  def parse_response(body, :csv) when is_binary(body) do
    rows =
      body
      |> String.split("\n", trim: true)
      |> Enum.map(&String.split(&1, ","))

    case rows do
      [headers | data] -> {:ok, %{headers: headers, rows: data}}
      _ -> {:error, :invalid_format}
    end
  end

  @spec extract_field(binary(), non_neg_integer(), non_neg_integer()) ::
          {:ok, binary()} | {:error, :out_of_bounds}
  def extract_field(data, offset, length) when byte_size(data) >= offset + length do
    <<_skip::binary-size(offset), field::binary-size(length), _rest::binary>> = data
    {:ok, field}
  end

  def extract_field(_data, _offset, _length), do: {:error, :out_of_bounds}
end
```

## Usage in Prismatic Platform

- **OSINT Adapters**: HTTP response bodies processed as binaries with pattern matching
- **AES Encryption**: Ciphertext, IVs, and authentication tags as binary values
- **CSV Processing**: Raw CSV data parsed from binary streams
- **Phoenix Channels**: WebSocket message payloads as binaries
- **ETS Storage**: Binary keys and values in ETS tables for efficient storage
- **File I/O**: BEAM file operations use binaries for zero-copy reads

## Code Examples

### Efficient Binary Construction with IO Lists

```elixir
defmodule PrismaticAPI.ResponseBuilder do
  @moduledoc """
  Builds API responses using IO lists for efficient binary concatenation.
  IO lists avoid copying, unlike binary concatenation with <>.
  """

  @spec build_json_response(map()) :: iodata()
  def build_json_response(data) do
    encoded = Jason.encode_to_iodata!(data)
    ["{\"version\":\"v1\",\"data\":", encoded, "}"]
  end
end
```

## Best Practices

1. **Use pattern matching, not byte-at-a-time access**: Binary pattern matching is compiled to efficient native code. Avoid `binary_part/3` when patterns suffice.
2. **Prefer IO lists over binary concatenation**: Building responses with IO lists (`[a, b, c]`) avoids copying that `a <> b <> c` requires.
3. **Watch for binary memory leaks**: Sub-binaries hold references to parent binaries. A small sub-binary can keep a large parent alive.
4. **Use `:binary.copy/1` to break references**: When storing small extracts from large binaries long-term, copy them to release the parent.
5. **Profile binary memory usage**: Use `:erlang.system_info(:binary_memory)` to monitor shared binary heap usage.

## Related Terms

- **Compile-time** -- binary literal compilation
- [AES](@/glossary/aes.md) -- cryptographic operations on binaries
- **CSV** -- text data format parsed from binaries
- [Artifact](@/glossary/artifact.md) -- compiled binary artifacts

## See Also

- [Elixir Binary Documentation](https://hexdocs.pm/elixir/binaries-strings-and-charlists.html) -- official guide
- [BEAM Binary Internals](https://www.erlang.org/doc/efficiency_guide/binaryhandling.html) -- efficiency guide

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
