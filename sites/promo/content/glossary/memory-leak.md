+++
title = "Memory Leak"
weight = 50
[extra]
description = "A memory leak is a condition where a program progressively consumes more memory over time due to retained references to data that is no longer needed, eventually leading to performance degradation, OOM kills, or system crashes"
category = "platform"
related_terms = ["memory", "memory-profiling", "process", "message-queue", "named-table", "profiling"]
tags = ["glossary", "memory-leak", "debugging", "performance", "beam", "garbage-collection", "diagnostics"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 87
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "In BEAM systems, memory leaks typically manifest as growing process mailboxes, unbounded ETS tables, or binary reference retention rather than traditional unreachable-object leaks"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["memory leak", "memory growth", "resource leak", "binary leak", "mailbox overflow", "ETS growth", "OOM", "memory exhaustion"]
image = "/images/sections/glossary.png"
image_alt = "Memory Leak - Prismatic Platform"
word_count = 940
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

A memory leak occurs when a program allocates memory that is never freed, causing the program's memory consumption to grow monotonically over time. In garbage-collected languages like Elixir, memory leaks are not caused by forgetting to call `free()` (as in C/C++) but rather by retaining references to data that is no longer semantically needed -- the garbage collector sees the data as reachable and cannot reclaim it. Over hours or days, this gradual growth exhausts available memory, triggering OOM (Out of Memory) kills, swap thrashing, or cascading failures.

In BEAM systems, the per-process heap model localizes most memory issues to individual processes: a leaking process grows its own heap without affecting others. When the process is killed (by a supervisor, for example), its memory is instantly reclaimed. However, certain BEAM-specific leak patterns -- atom table growth, ETS table accumulation, and shared binary reference retention -- affect system-wide memory and are not contained to any single process.

## Technical Deep Dive

BEAM-specific memory leak patterns differ from traditional runtime leaks. The most common categories are:

**Mailbox accumulation**: A process receives messages faster than it processes them. The mailbox grows without bound, consuming heap memory. This is especially dangerous for GenServers that handle cast operations -- since casts are fire-and-forget, the sender has no backpressure mechanism. Monitoring `:message_queue_len` is the primary detection method.

**Binary reference retention**: A process extracts a small sub-binary from a large binary (e.g., parsing the first 100 bytes of a 10MB HTTP response). The sub-binary holds a reference to the entire original binary, preventing its garbage collection. The fix is `:binary.copy/1` on the sub-binary, which creates an independent copy and releases the large binary reference.

**ETS table growth**: ETS tables are not garbage collected -- entries persist until explicitly deleted. A process that inserts records without a corresponding cleanup mechanism creates unbounded ETS growth. This is especially insidious because ETS memory is shared and not attributable to any specific process in standard monitoring tools.

**Atom table exhaustion**: Atoms are never garbage collected in the BEAM. Converting untrusted user input to atoms via `String.to_atom/1` (instead of `String.to_existing_atom/1`) can exhaust the atom table (default limit: 1,048,576 atoms), crashing the entire VM.

## Usage in Prismatic Platform

The Prismatic Platform's Memory Safety quality domain (0 violations) specifically targets memory leak prevention. The quality gates enforce: no `String.to_atom/1` on untrusted input, no unbounded process state growth, ETS table size monitoring, and binary reference hygiene. The Quality Floor Guardian periodically samples `:erlang.memory/0` and alerts on monotonic growth patterns that indicate leaks.

For long-running GenServers (ToolRegistry, TopicRegistry, SourceRegistry, Quality Floor Guardian itself), the platform mandates bounded state and periodic cleanup. The DD pipeline's Scheduler GenServer uses `Process.send_after/3` for periodic operations rather than storing pending work in state, preventing accumulation. OSINT tool execution processes are short-lived (spawned per execution, terminated on completion), making them inherently leak-resistant.

## Code Examples

```elixir
defmodule PrismaticSafety.MemoryLeakDetector do
  @moduledoc "Detects common memory leak patterns in running BEAM processes."

  @spec detect_mailbox_leaks(pos_integer()) :: list(map())
  def detect_mailbox_leaks(threshold \\ 1000) do
    Process.list()
    |> Enum.map(fn pid ->
      case Process.info(pid, [:message_queue_len, :registered_name, :memory]) do
        nil -> nil
        info -> Map.new(info) |> Map.put(:pid, pid)
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.filter(&(&1.message_queue_len > threshold))
    |> Enum.sort_by(& &1.message_queue_len, :desc)
  end

  @spec detect_ets_growth(atom(), pos_integer()) :: :ok | {:warning, map()}
  def detect_ets_growth(table, max_size) do
    current_size = :ets.info(table, :size)

    if current_size > max_size do
      {:warning, %{
        table: table,
        current_size: current_size,
        max_size: max_size,
        memory_bytes: :ets.info(table, :memory) * :erlang.system_info(:wordsize)
      }}
    else
      :ok
    end
  end

  @doc "Safe binary handling that prevents reference retention leaks."
  @spec safe_binary_extract(binary(), non_neg_integer(), non_neg_integer()) :: binary()
  def safe_binary_extract(large_binary, offset, length) do
    large_binary
    |> binary_part(offset, length)
    |> :binary.copy()
  end
end

# Anti-pattern: atom leak from untrusted input
# BAD: String.to_atom(user_input)  -- can exhaust atom table
# GOOD: String.to_existing_atom(user_input) -- raises if atom doesn't exist
```

## Best Practices

Monitor `:message_queue_len` for all long-running GenServers and alert when it exceeds thresholds. Use `:binary.copy/1` when extracting small portions from large binaries to prevent reference retention. Set ETS table size bounds and implement cleanup policies (TTL expiration, LRU eviction). Never convert untrusted strings to atoms -- use `String.to_existing_atom/1` or maintain a fixed atom mapping. Use `:recon.bin_leak/1` to identify processes holding references to large binaries. Implement periodic memory snapshots and compare trends -- a healthy system's memory oscillates; a leaking system trends upward. Kill and restart long-running processes periodically if leak sources cannot be eliminated immediately.

## Related Terms

- [Memory](@/glossary/memory.md) -- BEAM memory architecture and allocation model
- [Memory Profiling](@/glossary/memory-profiling.md) -- tools for investigating memory usage
- **Process** -- BEAM processes whose heaps can leak
- [Message Queue](@/glossary/message-queue.md) -- mailbox accumulation as a leak vector

## See Also

- [Architecture](/architecture/) -- fault-tolerant architecture preventing leak impact
- [Capabilities](/capabilities/) -- memory safety capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
