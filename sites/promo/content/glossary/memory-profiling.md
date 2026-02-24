+++
title = "Memory Profiling"
weight = 50
[extra]
description = "Memory profiling is the systematic analysis of a program's memory allocation, retention, and deallocation patterns to identify inefficiencies, leaks, and optimization opportunities using specialized tools and runtime instrumentation"
category = "platform"
related_terms = ["memory", "memory-leak", "profiling", "process", "named-table"]
tags = ["glossary", "memory-profiling", "debugging", "performance", "analysis", "beam", "optimization"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "advanced"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "BEAM memory profiling uses :recon, :observer, and process-level introspection to attribute memory consumption to specific processes, ETS tables, and binary references"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["memory profiling", "heap analysis", "memory investigation", "recon", "observer", "allocation tracking", "memory attribution", "performance analysis"]
image = "/images/sections/glossary.png"
image_alt = "Memory Profiling - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

Memory profiling is the practice of measuring and analyzing how a program uses memory at runtime: which data structures consume the most space, where allocations occur, how long objects survive, and whether memory consumption trends upward over time. Unlike CPU profiling (which measures time spent), memory profiling measures space consumed, providing the data needed to diagnose memory leaks, reduce footprint, and optimize garbage collection behavior.

Memory profiling operates at multiple granularities: system-level profiling measures total memory consumption by category (heap, stack, code, data); process-level profiling attributes memory to individual BEAM processes; and allocation-level profiling traces individual allocation events to their call sites. Each level answers different questions, and effective memory investigation typically proceeds from coarse to fine granularity.

## Technical Deep Dive

The BEAM provides several built-in tools for memory profiling. `:erlang.memory/0` returns system-wide memory breakdown by type (total, processes, ets, atom, binary, code, system). `:erlang.process_info(pid, :memory)` returns the total memory of a specific process including its heap, stack, and message queue. `:ets.info(table, :memory)` returns the memory consumed by an ETS table in words.

The `:recon` library (Erlang/Elixir) provides production-safe memory profiling tools: `recon:proc_count(:memory, N)` lists the N processes consuming the most memory; `recon:bin_leak(N)` forces binary garbage collection on all processes and identifies those holding the most binary references; `recon_alloc:memory(:allocated)` reports allocator-level memory statistics including fragmentation.

Erlang's `:instrument` module (when the VM is started with `+Mim true`) tracks individual allocations to their origin, producing allocation maps that show exactly which module and function allocated each memory region. This is the most detailed profiling level but carries significant overhead (2-5x slowdown) and is used only for targeted investigation, never in production.

For Elixir-specific tools, `:observer.start()` provides a GUI showing process memory, ETS tables, and system information. In production (where GUI is unavailable), `:recon_trace` and `:sys.get_state/1` provide remote introspection capabilities.

## Usage in Prismatic Platform

The Prismatic Platform's Memory Safety quality domain uses automated memory profiling during quality gate execution. The pre-commit pipeline includes a memory usage check that snapshots process and ETS memory before and after test execution, flagging unexpected growth. The Quality Floor Guardian performs periodic memory profiling snapshots, building a time-series baseline that enables anomaly detection.

For the OSINT toolbox, memory profiling revealed that certain tools (particularly those processing large HTML responses) held binary references to full response bodies. The fix -- applying `:binary.copy/1` to extracted data and releasing the original response -- reduced memory consumption by 40% during batch OSINT executions. This investigation flow (observe growth via system-level profiling, attribute to processes, identify specific binaries via `:recon.bin_leak/1`) is the standard memory investigation playbook.

## Code Examples

```elixir
defmodule PrismaticSafety.MemoryProfiler do
  @moduledoc "Production-safe memory profiling for the Prismatic Platform."

  @spec system_snapshot() :: map()
  def system_snapshot do
    memory = :erlang.memory()

    %{
      total_mb: div(memory[:total], 1_048_576),
      processes_mb: div(memory[:processes], 1_048_576),
      ets_mb: div(memory[:ets], 1_048_576),
      binary_mb: div(memory[:binary], 1_048_576),
      atom_mb: div(memory[:atom], 1_048_576),
      code_mb: div(memory[:code], 1_048_576),
      timestamp: DateTime.utc_now()
    }
  end

  @spec top_memory_processes(pos_integer()) :: list(map())
  def top_memory_processes(n \\ 20) do
    Process.list()
    |> Enum.map(fn pid ->
      info = Process.info(pid, [:memory, :registered_name, :current_function,
                                 :heap_size, :message_queue_len])
      if info, do: Map.new(info) |> Map.put(:pid, pid), else: nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1[:memory], :desc)
    |> Enum.take(n)
  end

  @spec ets_memory_breakdown() :: list(map())
  def ets_memory_breakdown do
    word_size = :erlang.system_info(:wordsize)

    :ets.all()
    |> Enum.map(fn table ->
      info = :ets.info(table)
      %{
        name: info[:name],
        type: info[:type],
        size: info[:size],
        memory_mb: Float.round(info[:memory] * word_size / 1_048_576, 2),
        owner: info[:owner]
      }
    end)
    |> Enum.sort_by(& &1.memory_mb, :desc)
  end

  @spec detect_growth(map(), map()) :: list(map())
  def detect_growth(before, after_snapshot) do
    Enum.filter([:processes_mb, :ets_mb, :binary_mb], fn key ->
      Map.get(after_snapshot, key, 0) > Map.get(before, key, 0) * 1.1
    end)
    |> Enum.map(fn key ->
      %{category: key,
        before: Map.get(before, key),
        after: Map.get(after_snapshot, key),
        growth_pct: Float.round((Map.get(after_snapshot, key) - Map.get(before, key)) / max(Map.get(before, key), 1) * 100, 1)}
    end)
  end
end
```

## Best Practices

Start with system-level profiling (`:erlang.memory/0`) to identify which memory category is growing, then drill down to process-level or ETS-level attribution. Use `:recon.bin_leak/1` periodically in production to detect binary reference retention before it causes OOM. Automate memory snapshots at regular intervals and build trend baselines -- single snapshots are meaningless without context. Never use `:instrument` in production due to its overhead. Profile after realistic load, not during idle periods, to capture load-dependent allocation patterns. Document expected memory ranges per process type and alert on deviations from baselines.

## Related Terms

- [Memory](@/glossary/memory.md) -- BEAM memory architecture being profiled
- [Memory Leak](@/glossary/memory-leak.md) -- the primary target of memory profiling
- **Profiling** -- general profiling including CPU and memory
- **Process** -- individual processes whose memory is profiled

## See Also

- [Architecture](/architecture/) -- observability and profiling architecture
- [Capabilities](/capabilities/) -- performance analysis capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
