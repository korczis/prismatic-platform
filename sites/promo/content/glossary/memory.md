+++
title = "Memory"
weight = 50
[extra]
description = "Memory in BEAM systems refers to the per-process heap allocation model where each Erlang/Elixir process maintains its own private heap with independent garbage collection, enabling predictable latency and fault isolation impossible in shared-heap runtimes"
category = "platform"
related_terms = ["memory-leak", "memory-profiling", "process", "message-queue", "named-table", "lru"]
tags = ["glossary", "memory", "beam", "heap", "garbage-collection", "per-process", "allocation", "performance"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "12 min"
difficulty = "intermediate"
quality_score = 88
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "The BEAM's per-process heap model gives Prismatic Platform predictable sub-millisecond GC pauses across 530 agents and 127 OSINT tools, unlike shared-heap runtimes where any process can trigger system-wide GC stops"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["memory", "BEAM memory", "per-process heap", "garbage collection", "memory management", "heap allocation", "ETS memory", "binary memory"]
image = "/images/sections/glossary.png"
image_alt = "Memory - Prismatic Platform"
word_count = 960
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

In the BEAM virtual machine (the runtime for Erlang and Elixir), memory management follows a per-process heap model: each lightweight process maintains its own private heap that is allocated, grown, and garbage collected independently of all other processes. When a process sends a message, the data is copied from the sender's heap to the receiver's heap (with exceptions for large binaries, which are reference-counted on a shared binary heap). When a process terminates, its entire heap is freed instantly -- no GC cycle required.

This architecture has profound implications. Garbage collection pauses affect only the single process being collected, not the entire system. A process handling a complex OSINT query might pause for 100 microseconds during GC while all other processes continue executing uninterrupted. This is fundamentally different from shared-heap runtimes (JVM, V8) where GC pauses can halt all application threads simultaneously.

## Technical Deep Dive

BEAM memory is organized into several regions: process heaps (private, per-process), ETS tables (shared, reference-counted), atom table (global, append-only, never garbage collected), binary heap (shared, reference-counted for binaries >64 bytes), and code server (loaded BEAM files). Each region has distinct allocation patterns and failure modes.

Process heaps use generational garbage collection with two generations (young and old). New allocations go to the young heap. Objects surviving one GC cycle promote to the old heap. The young heap is collected frequently (after a configurable number of reductions), and the old heap is collected rarely (fullsweep). The `fullsweep_after` option controls how many minor GC cycles occur before a full sweep. For processes that handle large messages but store little state, increasing `fullsweep_after` reduces GC frequency at the cost of higher peak memory.

Large binaries (>64 bytes) bypass per-process heaps and are stored in a shared binary heap with reference counting. This avoids copying large payloads between processes -- only a reference (ProcBin) is copied. However, if a process holds a reference to a sub-binary of a much larger binary, the entire large binary stays alive. This "binary leak" pattern is a common source of unexpected memory growth.

## Usage in Prismatic Platform

The Prismatic Platform's 530 agents, 127 OSINT tools, and multiple GenServer registries run as concurrent BEAM processes, each with independent memory management. The Quality Floor Guardian monitors system-wide memory consumption via `:erlang.memory/0`, tracking total, process, ETS, atom, and binary allocations as KPIs. Memory Safety is one of the 13 quality domains, maintained at 0 violations.

ETS tables in the platform (ToolRegistry, TopicRegistry, SourceRegistry, agent pools) consume shared memory outside the per-process heap model. The platform tracks ETS memory per table and alerts when individual tables grow beyond expected bounds. The LRU cache implementations bound memory by evicting entries when size limits are reached.

## Code Examples

```elixir
defmodule PrismaticSafety.MemoryMonitor do
  @moduledoc "Monitors BEAM memory allocation across all memory types."

  use GenServer

  @memory_types [:total, :processes, :ets, :atom, :binary, :code, :system]

  @spec current_usage() :: map()
  def current_usage do
    :erlang.memory()
    |> Keyword.take(@memory_types)
    |> Map.new(fn {type, bytes} -> {type, bytes} end)
  end

  @spec process_memory(pid()) :: map()
  def process_memory(pid) do
    case Process.info(pid, [:memory, :heap_size, :stack_size, :message_queue_len]) do
      nil -> %{status: :dead}
      info -> Map.new(info)
    end
  end

  @spec top_processes(pos_integer()) :: list(map())
  def top_processes(n \\ 10) do
    Process.list()
    |> Enum.map(fn pid ->
      case Process.info(pid, [:memory, :registered_name, :current_function]) do
        nil -> nil
        info -> Map.new(info) |> Map.put(:pid, pid)
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1[:memory], :desc)
    |> Enum.take(n)
  end

  @spec ets_memory_report() :: list(map())
  def ets_memory_report do
    :ets.all()
    |> Enum.map(fn table ->
      info = :ets.info(table)
      %{
        name: info[:name],
        size: info[:size],
        memory_bytes: info[:memory] * :erlang.system_info(:wordsize),
        type: info[:type]
      }
    end)
    |> Enum.sort_by(& &1.memory_bytes, :desc)
  end
end
```

## Best Practices

Monitor per-process memory for long-running GenServers using `:erlang.process_info(pid, :memory)` and alert on unexpected growth. Configure `fullsweep_after` for processes that handle large temporary data but maintain small state. Avoid holding references to sub-binaries of large binaries -- copy the needed portion with `:binary.copy/1` to allow the large binary to be freed. Use `:recon_alloc` for detailed allocator statistics when investigating memory fragmentation. Track ETS table sizes as KPIs and set bounds. Never store unbounded data in process state without size limits. Use `:erlang.memory/0` as the authoritative source for system memory accounting.

## Related Terms

- [Memory Leak](@/glossary/memory-leak.md) -- gradual memory growth from retained references
- [Memory Profiling](@/glossary/memory-profiling.md) -- techniques for analyzing memory usage
- **Process** -- BEAM lightweight processes with per-process heaps
- **Named Table** -- ETS tables consuming shared memory
- [Message Queue](@/glossary/message-queue.md) -- process mailboxes consuming heap memory

## See Also

- [Architecture](/architecture/) -- BEAM runtime architecture
- [Capabilities](/capabilities/) -- memory management capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
