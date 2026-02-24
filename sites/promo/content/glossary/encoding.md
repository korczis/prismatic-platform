+++
title = "Encoding"
weight = 50

[extra]
description = "Transformation of data from one representation to another for storage, transmission, or processing, including character encoding (UTF-8), serialization (JSON, ETF), and security encoding (Base64, URL encoding)."
category = "data"
related_terms = ["etl", "data-pipeline", "http", "api", "json", "erlang", "binary"]
tags = ["glossary", "encoding", "utf-8", "json", "serialization", "binary", "base64"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "The Prismatic Platform leverages Erlang Term Format for internal encoding, JSON for API serialization, and UTF-8 for all text processing, with encoding validation at every system boundary."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Encoding", "UTF-8", "JSON", "serialization", "Base64", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Encoding - Prismatic Platform"
word_count = 830
see_also = ["technologies", "architecture", "capabilities"]
+++

## Definition

Encoding is the process of transforming data from one representation to another, typically for storage, transmission, or processing. Encoding encompasses character encoding (mapping characters to byte sequences, e.g., UTF-8), data serialization (converting structured data to byte streams, e.g., JSON, Protocol Buffers, Erlang Term Format), content encoding (compression and transfer encoding, e.g., gzip, Base64), and security encoding (output encoding to prevent injection attacks, e.g., HTML entity encoding, URL encoding).

Correct encoding handling is critical for data integrity, security, and interoperability. Encoding mismatches are a common source of data corruption, display errors, and security vulnerabilities.

## Technical Deep Dive

| Encoding Type | Format | Use Case | Prismatic Usage |
|--------------|--------|----------|-----------------|
| **Character** | UTF-8 | Text storage and display | All string data |
| **Serialization** | JSON | API responses, config | REST API, OpenApiSpex |
| **Serialization** | ETF (Erlang Term Format) | Internal message passing | Inter-node communication |
| **Binary** | Base64 | Binary data in text contexts | File attachments, tokens |
| **URL** | Percent encoding | HTTP query parameters | API query strings |
| **HTML** | Entity encoding | XSS prevention | LiveView template output |
| **Compression** | gzip/brotli | Transfer encoding | HTTP response compression |

## Usage in Prismatic Platform

```elixir
defmodule Prismatic.Encoding do
  @moduledoc """
  Encoding utilities for the Prismatic Platform, handling
  serialization, character encoding validation, and secure
  output encoding across API and web boundaries.
  """

  @type encoding_format :: :json | :etf | :base64 | :url | :html

  @spec encode(term(), encoding_format()) :: {:ok, binary()} | {:error, term()}
  def encode(data, :json) do
    case Jason.encode(data) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode, reason}}
    end
  end

  def encode(data, :etf) do
    {:ok, :erlang.term_to_binary(data)}
  end

  def encode(data, :base64) when is_binary(data) do
    {:ok, Base.encode64(data)}
  end

  def encode(data, :url) when is_binary(data) do
    {:ok, URI.encode(data)}
  end

  @spec decode(binary(), encoding_format()) :: {:ok, term()} | {:error, term()}
  def decode(data, :json) do
    case Jason.decode(data) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, reason} -> {:error, {:json_decode, reason}}
    end
  end

  def decode(data, :etf) when is_binary(data) do
    try do
      {:ok, :erlang.binary_to_term(data, [:safe])}
    rescue
      ArgumentError -> {:error, :invalid_etf}
    end
  end

  def decode(data, :base64) when is_binary(data) do
    case Base.decode64(data) do
      {:ok, decoded} -> {:ok, decoded}
      :error -> {:error, :invalid_base64}
    end
  end

  @spec validate_utf8(binary()) :: :ok | {:error, :invalid_utf8}
  def validate_utf8(data) when is_binary(data) do
    if String.valid?(data), do: :ok, else: {:error, :invalid_utf8}
  end

  @spec safe_html_encode(String.t()) :: String.t()
  def safe_html_encode(input) do
    input
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end
end
```

## Best Practices

1. **Always use `:safe` flag when decoding ETF** -- `:erlang.binary_to_term/2` with `:safe` prevents atom table exhaustion attacks from untrusted input.
2. **Validate UTF-8 at system boundaries** -- check encoding validity when receiving data from external sources.
3. **Use Jason for JSON encoding** -- Jason provides the fastest JSON encoding/decoding in the Elixir ecosystem.
4. **Encode output appropriately for context** -- HTML encoding for web output, URL encoding for query parameters, Base64 for binary in text.
5. **Prefer ETF over JSON for internal communication** -- Erlang Term Format is faster and preserves Elixir types that JSON cannot represent (atoms, tuples, PIDs).

## Related Terms

- **HTTP** -- Protocol requiring proper content and transfer encoding
- [Data Pipeline](@/glossary/data-pipeline.md) -- Processing pipelines with encoding transformations
- **Injection** -- Vulnerability prevented by proper output encoding
- [ETL](@/glossary/etl.md) -- Extract-Transform-Load with encoding conversion

## See Also

- [Technologies](@/technologies/_index.md) -- Serialization technologies
- [Architecture](@/architecture/_index.md) -- Platform encoding architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
