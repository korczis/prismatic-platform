+++
title = "JSON"
weight = 50
[extra]
description = "JavaScript Object Notation (JSON) is a lightweight, text-based data interchange format derived from JavaScript object literal syntax that has become the universal standard for structured data exchange across web APIs, configuration files, and distributed systems"
category = "data"
related_terms = ["json-schema", "api", "endpoint", "pipeline", "serialization"]
tags = ["glossary", "json", "data-format", "serialization", "api", "interchange", "configuration", "web-standards"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "12 min"
difficulty = "beginner"
quality_score = 88
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "JSON is the universal data interchange format used throughout Prismatic Platform for API responses, tool configurations, OSINT results, and inter-service communication"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["JSON", "JavaScript Object Notation", "data interchange", "serialization", "API format", "structured data", "JSON encoding", "JSON decoding"]
image = "/images/sections/glossary.png"
image_alt = "JSON - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture", "api"]
+++

## Definition

JavaScript Object Notation (JSON) is a lightweight, text-based data interchange format that uses human-readable text to represent structured data as key-value pairs and ordered lists. Originally derived from JavaScript object literal syntax (ECMA-262, 3rd Edition, 1999), JSON has become language-independent and is now formalized in RFC 8259 and ECMA-404. Its simplicity, ubiquity, and native support in virtually every programming language make it the dominant format for web APIs, configuration files, and data exchange between distributed services.

JSON supports six data types: strings, numbers, booleans, null, objects (unordered key-value maps), and arrays (ordered sequences). This minimal type system covers the vast majority of real-world data exchange needs while remaining trivially parseable by machines and readable by humans.

## Technical Deep Dive

JSON parsing in the BEAM ecosystem relies on libraries like Jason (pure Elixir, fast) and Poison (legacy). Jason uses binary pattern matching and IO lists for exceptional encoding performance -- typically 2-5x faster than equivalent libraries in other runtimes. The BEAM's immutable binary handling means JSON strings are never copied unnecessarily during parsing, and large JSON documents can be streamed through processes without memory pressure.

Key considerations in production JSON handling include: schema validation (ensuring documents conform to expected structure), encoding of special types (dates, decimals, atoms), handling of large documents (streaming vs. full-load), and security (preventing atom exhaustion from untrusted input). In Elixir, `Jason.decode/2` with the `keys: :atoms!` option safely converts keys to existing atoms only, preventing atom table exhaustion attacks from untrusted JSON input.

JSON also has well-known limitations: no native date/time type, no distinction between integers and floats, no comments, and no support for binary data without Base64 encoding. For these cases, alternatives like MessagePack, Protocol Buffers, or CBOR may be appropriate, but JSON remains the default choice for human-facing APIs and configuration.

## Usage in Prismatic Platform

JSON pervades every layer of the Prismatic Platform. The OpenApiSpex-based REST API (`prismatic_api`, port 4004) uses JSON exclusively for request and response bodies. All 127 OSINT tools return structured JSON results, stored as JSONB columns in PostgreSQL for efficient querying and indexing. The DD pipeline stores entity attributes as JSONB, enabling flexible schema evolution without migrations. Quality DNA state files (`.claude/quality-dna/current-state.json`) persist quality metrics across sessions. Agent registry data and command registry data for the promo site are exported as JavaScript files containing JSON structures.

The platform's JSONB usage in PostgreSQL deserves special note: GIN indexes on JSONB columns enable sub-millisecond queries across heterogeneous entity attributes, and PostgreSQL's JSONB operators (`@>`, `?`, `#>>`) provide SQL-level querying of JSON structures without application-level deserialization.

## Code Examples

```elixir
# Encoding Elixir maps to JSON with Jason
defmodule PrismaticApi.ResponseEncoder do
  @moduledoc "Encodes API responses to JSON with consistent formatting."

  @spec encode_response(map(), keyword()) :: {:ok, String.t()} | {:error, Jason.EncodeError.t()}
  def encode_response(data, opts \\ []) do
    data
    |> Map.put(:timestamp, DateTime.utc_now())
    |> Map.put(:platform, "prismatic")
    |> Jason.encode(opts)
  end
end

# Decoding untrusted JSON safely (preventing atom exhaustion)
defmodule PrismaticOsintCore.ResultParser do
  @moduledoc "Safely parses JSON results from external OSINT APIs."

  @spec parse_result(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_result(json_string) when is_binary(json_string) do
    case Jason.decode(json_string, keys: :atoms!) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, %Jason.DecodeError{} = error} -> {:error, {:json_decode, error}}
      {:error, _} = error -> error
    end
  end
end

# JSONB queries in Ecto for DD entity attributes
defmodule PrismaticDd.Repo.Queries do
  import Ecto.Query

  def entities_with_attribute(key, value) do
    from(e in PrismaticDd.Schemas.EntityRecord,
      where: fragment("attributes @> ?::jsonb", ^Jason.encode!(%{key => value}))
    )
  end
end
```

## Best Practices

Use Jason (not Poison) for all new Elixir JSON encoding and decoding -- Jason is faster, actively maintained, and implements the Jason.Encoder protocol for custom type encoding. Always use `keys: :atoms!` (not `keys: :atoms`) when decoding untrusted input to prevent atom table exhaustion. Store flexible, schema-less data as PostgreSQL JSONB rather than serialized JSON text columns to enable GIN indexing and SQL-level queries. Define `Jason.Encoder` implementations for all custom structs that appear in API responses. When encoding large datasets, use `Jason.encode_to_iodata/1` to avoid unnecessary binary concatenation. Validate JSON structure with JSON Schema before processing untrusted documents from external OSINT sources.

## Related Terms

- [JSON Schema](@/glossary/json-schema.md) -- vocabulary for annotating and validating JSON documents
- [API](@/glossary/api.md) -- application programming interfaces that use JSON as their primary format
- [Pipeline](@/glossary/pipeline.md) -- data processing pipelines that transform JSON between stages
- [Endpoint](@/glossary/endpoint.md) -- specific API URLs that accept and return JSON
- **Precision** -- numeric precision considerations in JSON number handling

## See Also

- [Architecture](/architecture/) -- platform architecture using JSON throughout
- [Capabilities](/capabilities/) -- platform capabilities built on JSON interchange
- [API Documentation](/api/) -- REST API specification using JSON

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
