+++
title = "ETL"
weight = 38
[extra]
category = "architecture"
description = "Extract-Transform-Load pattern for moving data between systems with transformation"
related_terms = ["data-pipeline", "stream-processing", "broadway", "ecto", "postgresql", "genstage", "backpressure", "adapter-pattern"]
+++

## Definition

ETL (Extract-Transform-Load) is a data integration pattern that moves data from source systems to destination systems through three distinct phases: extraction reads raw data from heterogeneous sources (APIs, databases, files, streams), transformation cleanses, normalizes, enriches, and restructures the data into a target schema, and loading writes the transformed data into a destination system (data warehouse, search index, graph database). ETL pipelines are the backbone of data warehousing, business intelligence, and any system that must integrate data from multiple sources into a unified analytical or operational store.

The ETL pattern has evolved significantly since its origins in mainframe batch processing. Classical ETL operates in overnight batch windows, processing accumulated data in bulk. Modern ETL encompasses streaming ETL (continuous micro-batch processing), ELT (load raw data first, transform in place using the destination's compute), and hybrid approaches that combine batch and streaming for different data freshness requirements. The choice between ETL and ELT often depends on where compute is cheapest and most capable: ETL is preferred when transformation logic is complex and benefits from application-level processing (as in Elixir's pattern matching and functional pipelines), while ELT is preferred when the destination system has powerful transformation capabilities (as in modern data warehouses with SQL-based transformation).

For intelligence platforms like Prismatic, ETL is not merely a data engineering concern but a core capability. The quality and completeness of intelligence assessments depends directly on the fidelity of the extraction (capturing all relevant data from OSINT sources), the correctness of transformation (normalizing heterogeneous data formats into unified representations), and the reliability of loading (ensuring no data loss or duplication in the destination stores). Errors at any stage propagate downstream, potentially leading to incorrect security ratings, missed vulnerabilities, or flawed compliance assessments.

## ETL vs ELT

The distinction between ETL and ELT reflects different architectural philosophies about where transformation should occur.

| Dimension | ETL | ELT |
|-----------|-----|-----|
| **Transform location** | Application layer (before load) | Destination system (after load) |
| **Data in destination** | Clean, structured, ready to query | Raw initially, transformed via SQL/scripts |
| **Compute model** | Application processes (BEAM, JVM) | Destination engine (PostgreSQL, BigQuery) |
| **Schema evolution** | Requires pipeline changes | Re-transform from raw data |
| **Latency** | Higher (transform before load) | Lower initial load, deferred transform |
| **Data lineage** | Clear (each stage documented) | Complex (multiple transformation layers) |
| **Storage cost** | Lower (only transformed data stored) | Higher (raw + transformed data stored) |
| **Best for** | Complex transformations, enrichment, NLP | SQL-expressible transforms, data lakes |

The Prismatic Platform primarily uses ETL because OSINT data transformation involves complex operations that benefit from Elixir's pattern matching, protocol dispatch, and concurrent processing: entity resolution across multiple data sources, natural language processing of vulnerability descriptions, confidence scoring based on source reliability, and provenance tracking that requires application-level metadata attachment.

## The Three Phases

### Phase 1: Extraction

Extraction reads data from source systems, handling protocol differences, authentication, rate limiting, pagination, and error recovery.

```elixir
defmodule PrismaticOsint.Extractors.Shodan do
  @behaviour PrismaticOsint.Extractor

  @impl true
  def extract(query, opts \\ []) do
    with {:ok, client} <- build_client(opts),
         {:ok, results} <- paginated_search(client, query),
         :ok <- validate_response_schema(results) do
      {:ok, %ExtractionResult{
        source: :shodan,
        records: results,
        extracted_at: DateTime.utc_now(),
        query: query,
        page_count: length(results)
      }}
    end
  end

  defp paginated_search(client, query) do
    Stream.unfold(1, fn
      nil -> nil
      page ->
        case Shodan.Client.search(client, query, page: page) do
          {:ok, %{matches: matches, total: total}} when page * 100 < total ->
            {matches, page + 1}
          {:ok, %{matches: matches}} ->
            {matches, nil}
          {:error, _} = error ->
            throw(error)
        end
    end)
    |> Enum.to_list()
    |> List.flatten()
    |> then(&{:ok, &1})
  end
end
```

Key extraction challenges in the OSINT domain include:

| Challenge | Description | Prismatic Solution |
|-----------|-------------|-------------------|
| **Rate limiting** | API providers impose request quotas | Token bucket rate limiter per provider |
| **Pagination** | Large result sets split across pages | Stream-based lazy pagination |
| **Authentication** | Diverse auth mechanisms (API key, OAuth, cert) | Per-provider auth adapter |
| **Schema variance** | Each provider returns different formats | Provider-specific extraction modules |
| **Partial failure** | Some pages succeed, others fail | Retry with exponential backoff, partial results |
| **Data freshness** | Stale data from slow providers | Timestamp tracking, freshness metadata |

### Phase 2: Transformation

Transformation converts extracted data into the platform's canonical representation, applying cleaning, normalization, enrichment, and validation.

```elixir
defmodule PrismaticOsint.Transformers.SecurityAsset do
  @behaviour PrismaticOsint.Transformer

  @impl true
  def transform(%ExtractionResult{source: source, records: records}) do
    records
    |> Stream.map(&normalize_schema(source, &1))
    |> Stream.map(&clean_and_validate/1)
    |> Stream.map(&enrich_with_geolocation/1)
    |> Stream.map(&compute_confidence_score/1)
    |> Stream.map(&attach_provenance(source, &1))
    |> Stream.reject(&invalid?/1)
    |> Enum.to_list()
    |> deduplicate_by_identity()
  end

  defp normalize_schema(:shodan, raw) do
    %SecurityAsset{
      ip: raw["ip_str"],
      ports: raw["ports"] || [],
      hostnames: raw["hostnames"] || [],
      os: raw["os"],
      vulns: Map.get(raw, "vulns", %{}) |> Map.keys(),
      last_seen: parse_timestamp(raw["timestamp"]),
      raw_data: raw
    }
  end

  defp normalize_schema(:censys, raw) do
    %SecurityAsset{
      ip: get_in(raw, ["ip"]),
      ports: extract_ports(raw["services"]),
      hostnames: get_in(raw, ["dns", "names"]) || [],
      os: get_in(raw, ["operating_system", "product"]),
      vulns: extract_cves(raw["services"]),
      last_seen: parse_timestamp(raw["last_updated_at"]),
      raw_data: raw
    }
  end

  defp compute_confidence_score(asset) do
    score =
      [
        if(asset.ip, do: 0.3, else: 0.0),
        if(length(asset.hostnames) > 0, do: 0.2, else: 0.0),
        if(asset.last_seen && fresh?(asset.last_seen), do: 0.3, else: 0.1),
        if(length(asset.vulns) > 0, do: 0.2, else: 0.1)
      ]
      |> Enum.sum()

    %{asset | confidence: score}
  end
end
```

Transformation operations in the Prismatic Platform include:

| Operation | Description | Example |
|-----------|-------------|---------|
| **Schema normalization** | Map provider-specific fields to canonical schema | Shodan `ip_str` to `ip` |
| **Data cleaning** | Remove invalid, incomplete, or malformed records | Drop records with no IP and no hostname |
| **Deduplication** | Identify and merge duplicate entities | Same IP from Shodan and Censys |
| **Enrichment** | Add derived data from additional sources | Geolocation from IP, ASN lookup |
| **Confidence scoring** | Compute reliability score based on source and data quality | Multi-factor score 0.0-1.0 |
| **Provenance attachment** | Record data origin, transformation steps, timestamps | Source, extraction time, transform chain |
| **Entity resolution** | Link related entities across sources | IP, domain, certificate to same organization |

### Phase 3: Loading

Loading writes transformed data to destination systems, handling idempotency, conflict resolution, and multi-destination fanout.

```elixir
defmodule PrismaticOsint.Loaders.MultiBackend do
  @behaviour PrismaticOsint.Loader

  @impl true
  def load(assets, opts \\ []) do
    tasks = [
      Task.async(fn -> load_to_postgresql(assets) end),
      Task.async(fn -> load_to_meilisearch(assets) end),
      Task.async(fn -> load_to_kuzudb(assets) end)
    ]

    results = Task.await_many(tasks, :timer.seconds(30))

    case Enum.all?(results, &match?({:ok, _}, &1)) do
      true -> {:ok, summarize_loads(results)}
      false -> {:error, collect_failures(results)}
    end
  end

  defp load_to_postgresql(assets) do
    assets
    |> Enum.chunk_every(500)
    |> Enum.reduce({:ok, 0}, fn batch, {:ok, count} ->
      case PrismaticStorage.Ecto.bulk_upsert(batch, conflict_target: :identity_hash) do
        {:ok, inserted} -> {:ok, count + inserted}
        error -> error
      end
    end)
  end
end
```

## Broadway-Based ETL Pipeline

The Prismatic Platform implements its primary ETL pipelines using [Broadway](@/glossary/broadway.md), which provides concurrent processing, automatic batching, and [backpressure](@/glossary/backpressure.md) management.

```elixir
defmodule PrismaticOsint.EtlPipeline do
  use Broadway

  def start_link(opts) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {PrismaticOsint.OsintProducer, provider: opts[:provider]},
        concurrency: 2
      ],
      processors: [
        extractor: [concurrency: 4, max_demand: 5],
        transformer: [concurrency: 8, max_demand: 10]
      ],
      batchers: [
        postgresql: [concurrency: 2, batch_size: 100, batch_timeout: 5_000],
        meilisearch: [concurrency: 1, batch_size: 50, batch_timeout: 10_000],
        kuzudb: [concurrency: 1, batch_size: 25, batch_timeout: 10_000]
      ]
    )
  end

  @impl true
  def handle_message(:extractor, message, _context) do
    case extract(message.data) do
      {:ok, raw} -> Message.update_data(message, fn _ -> raw end)
      {:error, reason} -> Message.failed(message, reason)
    end
  end

  @impl true
  def handle_message(:transformer, message, _context) do
    transformed = transform(message.data)
    message
    |> Message.update_data(fn _ -> transformed end)
    |> Message.put_batcher(select_destination(transformed))
  end

  @impl true
  def handle_batch(:postgresql, messages, _info, _context) do
    records = Enum.map(messages, & &1.data)
    PrismaticStorage.Ecto.bulk_upsert(records)
    messages
  end
end
```

This architecture achieves concurrent extraction, parallel transformation, and batched multi-destination loading with automatic backpressure propagation from destination to source.

## Error Handling in ETL Pipelines

ETL pipelines must handle errors at every stage without losing data or corrupting destination state.

| Error Type | Stage | Handling Strategy |
|-----------|-------|-------------------|
| **Source unavailable** | Extract | Retry with backoff, circuit breaker after N failures |
| **Rate limit exceeded** | Extract | Back off, respect Retry-After header |
| **Invalid data format** | Transform | Log, route to dead-letter queue, continue pipeline |
| **Schema violation** | Transform | Reject record, emit validation error metric |
| **Destination unavailable** | Load | Retry with backoff, buffer in memory (bounded) |
| **Duplicate key conflict** | Load | Upsert with conflict resolution (update or skip) |
| **Partial batch failure** | Load | Retry failed records individually, ack successful |
| **Pipeline crash** | Any | OTP supervisor restarts, resume from last checkpoint |

Broadway's built-in acknowledgment mechanism ensures that messages are only acknowledged after successful processing. If a message fails at any stage, it is not acknowledged, and the source (depending on the producer) can re-deliver it.

## OSINT ETL Architecture

The Prismatic Platform's OSINT ETL architecture processes intelligence from multiple external providers through standardized pipelines.

```
                    ┌─────────────┐
                    │   Shodan    │
                    │  API (REST) │
                    └──────┬──────┘
                           │
┌─────────────┐    ┌───────▼───────┐    ┌──────────────┐    ┌─────────────┐
│   Censys    │───►│  Extraction   │───►│Transformation│───►│   Loading    │
│  API (REST) │    │  (per-source) │    │ (normalize,  │    │ (PostgreSQL, │
└─────────────┘    │               │    │  enrich,     │    │  Meilisearch,│
                   │  Rate limit   │    │  score,      │    │  KuzuDB)     │
┌─────────────┐    │  Pagination   │    │  deduplicate)│    │  Upsert      │
│  GreyNoise  │───►│  Auth         │    │              │    │  Batched     │
│  API (REST) │    └───────────────┘    └──────────────┘    └─────────────┘
└─────────────┘
                   Broadway Pipeline with Backpressure
```

| Provider | Data Type | Volume | Extraction Method | Update Frequency |
|----------|-----------|--------|-------------------|-----------------|
| [Shodan](@/glossary/shodan.md) | Host intelligence | ~10K records/query | Paginated REST API | On-demand + scheduled |
| [Censys](@/glossary/censys.md) | Internet-wide scan data | ~50K records/query | Paginated REST API | Weekly full, daily delta |
| [GreyNoise](@/glossary/greynoise.md) | Internet noise/scanner data | ~5K records/query | REST API | Real-time + daily |
| Certificate Transparency | TLS certificates | ~100K/day | Log streaming | Continuous |
| Passive DNS | DNS resolution history | ~50K/day | Bulk file + API | Daily |

## Pipeline Monitoring

ETL pipeline health requires monitoring at each stage to detect degradation before it impacts downstream consumers.

| Metric | Stage | Alert Threshold |
|--------|-------|-----------------|
| Records extracted per minute | Extract | < 50% of expected rate |
| Extraction error rate | Extract | > 5% of attempts |
| Transform rejection rate | Transform | > 10% of records |
| Enrichment latency | Transform | > 2 seconds per record |
| Load batch duration | Load | > 30 seconds per batch |
| Destination queue depth | Load | > 1000 pending records |
| End-to-end latency | Pipeline | > 5 minutes (extract to queryable) |
| Dead letter queue size | All | > 100 records |

## Related Terms

- [Data Pipeline](@/glossary/data-pipeline.md) - General pipeline pattern encompassing ETL workflows
- [Stream Processing](@/glossary/stream-processing.md) - Real-time alternative to batch ETL
- [Broadway](@/glossary/broadway.md) - Concurrent pipeline library implementing streaming ETL
- [GenStage](@/glossary/genstage.md) - Demand-driven data exchange underlying Broadway
- [Backpressure](@/glossary/backpressure.md) - Flow control preventing ETL pipeline overload
- [PostgreSQL](@/glossary/postgresql.md) - Primary relational destination for ETL-loaded data
- [Ecto](@/glossary/ecto.md) - Database wrapper used for ETL loading operations
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction enabling multi-destination loading
- [Shodan](@/glossary/shodan.md) - OSINT extraction source for host intelligence
- [Censys](@/glossary/censys.md) - OSINT extraction source for internet-wide scan data
- [GreyNoise](@/glossary/greynoise.md) - OSINT extraction source for internet noise data

## See Also

- [Architecture](@/architecture/_index.md) - Data integration architecture and pipeline topology
- [Technologies](@/technologies/_index.md) - ETL implementation stack and library ecosystem
- [Apps](@/apps/_index.md) - Applications implementing ETL pipelines for OSINT and security data

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)