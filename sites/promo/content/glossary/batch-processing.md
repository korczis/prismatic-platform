+++
title = "Batch Processing"
weight = 50
[extra]
description = "The execution of a series of data operations as a single group without interactive intervention, optimizing throughput for large-scale data transformations and ETL pipelines"
category = "architecture"
related_terms = ["aggregation", "cache", "connection-pool", "pipeline", "csv", "configuration"]
tags = ["glossary", "batch-processing", "etl", "pipeline", "data-processing", "throughput", "otp", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "9 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Batch processing enables high-throughput data operations in the DD pipeline and OSINT toolbox by grouping operations for efficient execution with OTP-supervised task management"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["batch processing", "ETL", "bulk operations", "data pipeline", "throughput optimization", "Task.async_stream", "GenStage", "Broadway", "batch insert", "bulk import"]
image = "/images/sections/glossary.png"
image_alt = "Batch Processing - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

Batch processing is the execution of a collection of data operations as a cohesive unit, processed sequentially or in parallel without requiring interactive user intervention during execution. Unlike stream processing (which handles individual events in real-time), batch processing collects data into groups and processes them together, optimizing throughput at the cost of latency. Batch processing is the foundation of ETL (Extract, Transform, Load) pipelines, scheduled data synchronization, and bulk data transformations.

In the Prismatic Platform, batch processing drives the DD pipeline's entity loading, OSINT tool bulk execution, scheduled data synchronization, and quality gate analysis across the 115 umbrella applications.

## Technical Deep Dive

### Batch vs. Stream Processing

| Characteristic | Batch | Stream | Prismatic Usage |
|----------------|-------|--------|-----------------|
| **Latency** | Minutes to hours | Milliseconds to seconds | DD pipeline (batch), LiveView (stream) |
| **Throughput** | Very high | Moderate | Bulk entity loading, scheduled fetches |
| **Complexity** | Lower | Higher | Broadway for hybrid approaches |
| **State** | Stateless per batch | Stateful across events | GenServer-managed batch state |
| **Error Handling** | Retry entire batch or skip items | Per-event error handling | Configurable per pipeline |

### Batch Execution Patterns

| Pattern | Description | OTP Implementation |
|---------|-------------|-------------------|
| **Sequential** | Process items one at a time | `Enum.each/2` |
| **Parallel** | Process items concurrently | `Task.async_stream/3` |
| **Chunked** | Split into fixed-size chunks | `Stream.chunk_every/2` |
| **Supervised** | Fault-tolerant parallel | `Task.Supervisor.async_stream_nolink/3` |

## Architecture and Implementation

```elixir
defmodule PrismaticDd.BatchProcessor do
  @moduledoc """
  Supervised batch processor for the DD pipeline.
  Processes entity records in configurable chunk sizes with
  fault-tolerant parallel execution and progress tracking.
  """

  @default_chunk_size 100
  @max_concurrency System.schedulers_online() * 2

  @type batch_result :: %{
          processed: non_neg_integer(),
          failed: non_neg_integer(),
          duration_ms: non_neg_integer(),
          errors: [map()]
        }

  @spec process_batch([map()], (map() -> {:ok, term()} | {:error, term()}), keyword()) ::
          {:ok, batch_result()}
  def process_batch(records, processor_fn, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, @default_chunk_size)
    concurrency = Keyword.get(opts, :max_concurrency, @max_concurrency)
    start_time = System.monotonic_time(:millisecond)

    results =
      records
      |> Stream.chunk_every(chunk_size)
      |> Task.async_stream(
        fn chunk -> process_chunk(chunk, processor_fn) end,
        max_concurrency: concurrency,
        timeout: :timer.minutes(5),
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{processed: 0, failed: 0, errors: []}, fn
        {:ok, chunk_result}, acc ->
          %{acc |
            processed: acc.processed + chunk_result.processed,
            failed: acc.failed + chunk_result.failed,
            errors: acc.errors ++ chunk_result.errors
          }
        {:exit, reason}, acc ->
          %{acc | failed: acc.failed + chunk_size, errors: [{:chunk_timeout, reason} | acc.errors]}
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :batch, :completed],
      %{processed: results.processed, failed: results.failed, duration_ms: duration},
      %{}
    )

    {:ok, Map.put(results, :duration_ms, duration)}
  end

  @spec process_chunk([map()], (map() -> {:ok, term()} | {:error, term()})) :: map()
  defp process_chunk(chunk, processor_fn) do
    Enum.reduce(chunk, %{processed: 0, failed: 0, errors: []}, fn record, acc ->
      case processor_fn.(record) do
        {:ok, _} -> %{acc | processed: acc.processed + 1}
        {:error, reason} -> %{acc | failed: acc.failed + 1, errors: [{record, reason} | acc.errors]}
      end
    end)
  end
end
```

## Usage in Prismatic Platform

- **DD Pipeline**: `PrismaticDd.Client.fetch_group/1` and `PrismaticDd.Loader.load_group/1` process entities in batches
- **OSINT Bulk Execution**: Running multiple OSINT tools across a target list in batch mode
- **Quality Gates**: `mix quality.gates` analyzes all 115 apps in batch
- **Promo Site Build**: Zola processes 2,381 pages in batch during `zola build`
- **Database Migrations**: Bulk data migrations use batch processing for large tables
- **DD Scheduler**: Periodic batch execution of fetch+load per source group

## Best Practices

1. **Size chunks appropriately**: Too small = overhead per chunk. Too large = memory pressure. Start with 100-500 items.
2. **Use Task.async_stream for parallelism**: OTP's Task module provides supervised parallel execution with configurable concurrency.
3. **Implement progress tracking**: For long batches, emit progress telemetry events at chunk boundaries.
4. **Handle partial failures**: Decide upfront whether to retry failed items, skip them, or fail the entire batch.
5. **Set timeouts per chunk**: Prevent a single slow chunk from blocking the entire batch with `:on_timeout` configuration.

## Related Terms

- [Aggregation](@/glossary/aggregation.md) -- combining batch-processed results
- [Cache](@/glossary/cache.md) -- caching batch results for subsequent access
- **Connection Pool** -- managing database connections during batch operations
- **CSV** -- common batch data format

## See Also

- [DD Pipeline Architecture](@/glossary/pipeline.md) -- batch processing in entity loading
- [Broadway](https://hexdocs.pm/broadway/) -- Elixir concurrent data processing

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
