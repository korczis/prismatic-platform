+++
title = "Diagnostics"
weight = 50

[extra]
description = "Tools and techniques for examining the internal state of running BEAM systems, including process inspection, memory profiling, message queue analysis, and distributed tracing."
category = "platform"
related_terms = ["observer", "telemetry", "distributed-tracing", "health-check", "gc", "heap", "ets-memory"]
tags = ["glossary", "diagnostics", "observer", "telemetry", "debugging", "beam", "profiling"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "advanced"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "BEAM diagnostics provide unparalleled runtime introspection through :observer, :dbg, :sys.get_state, and :erlang.process_info, enabling live debugging of production systems without restarts or redeployments."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Diagnostics", "BEAM", "observer", "profiling", "debugging", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Diagnostics - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

Diagnostics in the BEAM ecosystem refers to the comprehensive set of tools and techniques for examining the internal state of running Erlang/Elixir systems. Unlike most runtime environments where production debugging requires log analysis or external APM tools, the BEAM provides built-in introspection capabilities that allow developers to inspect process states, trace function calls, analyze memory usage, and profile execution paths on live production systems without restarts or performance degradation. This diagnostic capability is a fundamental design principle of the BEAM, reflecting its telecom heritage where systems must be debuggable while running.

## Technical Deep Dive

| Diagnostic Tool | Purpose | Impact on Production | Granularity |
|----------------|---------|---------------------|-------------|
| **:observer** | Visual process/memory explorer | Low | System-wide |
| **:dbg** | Function call tracing | Low-Medium | Per-function |
| **:sys.get_state/1** | GenServer state inspection | Negligible | Per-process |
| **:erlang.process_info/2** | Process metadata | Negligible | Per-process |
| **:recon** | Production-safe diagnostics | Low | System-wide |
| **:fprof** | CPU profiling | High | Per-function |
| **:eprof** | Time profiling | Medium | Per-function |
| **Telemetry** | Custom event metrics | Negligible | Per-event |

## Usage in Prismatic Platform

```elixir
defmodule Prismatic.Diagnostics do
  @moduledoc """
  Production-safe diagnostic utilities for the Prismatic Platform.
  Provides process inspection, memory analysis, and performance
  profiling without impacting system availability.
  """

  @type process_report :: %{
    pid: pid(),
    module: module(),
    memory: non_neg_integer(),
    message_queue_len: non_neg_integer(),
    reductions: non_neg_integer(),
    status: atom()
  }

  @spec top_processes(pos_integer(), :memory | :message_queue_len | :reductions) :: list(process_report())
  def top_processes(count \\ 10, sort_by \\ :memory) do
    Process.list()
    |> Enum.map(&process_report/1)
    |> Enum.sort_by(&Map.get(&1, sort_by), :desc)
    |> Enum.take(count)
  end

  @spec inspect_genserver(GenServer.server()) :: {:ok, map()} | {:error, term()}
  def inspect_genserver(server) do
    try do
      state = :sys.get_state(server)
      info = Process.info(GenServer.whereis(server), [
        :memory, :message_queue_len, :reductions, :current_function
      ])

      {:ok, %{state: state, process_info: Map.new(info)}}
    catch
      :exit, reason -> {:error, reason}
    end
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
        type: info[:type],
        owner: info[:owner]
      }
    end)
    |> Enum.sort_by(& &1.memory_bytes, :desc)
  end

  defp process_report(pid) do
    info = Process.info(pid, [
      :registered_name, :memory, :message_queue_len,
      :reductions, :status, :dictionary
    ]) || []

    module = case Keyword.get(info, :dictionary, []) do
      dict when is_list(dict) ->
        Keyword.get(dict, :"$initial_call", :unknown)
      _ -> :unknown
    end

    %{
      pid: pid,
      module: module,
      memory: Keyword.get(info, :memory, 0),
      message_queue_len: Keyword.get(info, :message_queue_len, 0),
      reductions: Keyword.get(info, :reductions, 0),
      status: Keyword.get(info, :status, :unknown)
    }
  end
end
```

## Best Practices

1. **Use :recon in production, :observer in development** -- :recon is designed for production safety with bounded resource usage.
2. **Never use :fprof in production** -- full CPU profiling has significant overhead; use :eprof or sampling-based profiling instead.
3. **Set trace limits** -- always use `:dbg` with match specifications and rate limits to prevent trace message floods.
4. **Monitor message queue lengths** -- growing queues indicate processes falling behind, the most common cause of BEAM performance issues.
5. **Instrument with Telemetry** -- custom metrics provide ongoing visibility without the overhead of ad-hoc diagnostic sessions.
6. **Connect to remote nodes safely** -- use `--remsh` for remote shell connections with proper cookie authentication.

## Related Terms

- **GC** -- Garbage collection diagnostics for memory management analysis
- **Heap** -- Per-process memory allocation inspected through diagnostics
- **ETS Memory** -- In-memory table diagnostics and memory tracking
- **Health Check** -- Automated diagnostic verification for deployed systems
- [Distributed Tracing](@/glossary/distributed-tracing.md) -- Cross-node diagnostic correlation

## See Also

- [Technologies](@/technologies/_index.md) -- BEAM diagnostic tooling
- [Architecture](@/architecture/_index.md) -- Platform observability architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
