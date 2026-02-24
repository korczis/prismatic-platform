+++
title = "Reductions"
weight = 50

[extra]
description = "The BEAM virtual machine's unit of work measurement for process scheduling, where each process receives a reduction budget before being preempted, ensuring fair CPU distribution."
category = "platform"
related_terms = ["scheduler", "run-queue", "runtime", "beam", "process-isolation", "throughput"]
tags = ["reductions", "beam", "scheduler", "preemption", "otp", "erlang", "elixir", "concurrency"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "advanced"
quality_score = 87
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Reductions are the BEAM's fundamental scheduling unit -- each process gets ~4000 reductions before preemption, enabling soft real-time guarantees across millions of concurrent processes."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Reductions", "BEAM", "scheduler", "preemption", "process", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Reductions - Prismatic Platform"
word_count = 920
see_also = ["architecture", "capabilities"]
+++

## Definition

**Reductions** are the BEAM virtual machine's abstract unit of computational work. Every BEAM process is allocated a reduction budget (approximately 4,000 reductions by default) before the scheduler preempts it and moves to the next runnable process. A reduction roughly corresponds to a function call, but the exact mapping varies by operation -- some BIFs (built-in functions) consume multiple reductions, while simple arithmetic uses one.

This reduction-based preemptive scheduling is what gives Erlang and Elixir their soft real-time characteristics. Unlike cooperative scheduling (where processes must voluntarily yield), BEAM processes are forcibly context-switched after exhausting their reduction budget. This prevents any single process from monopolizing CPU time, regardless of what it is doing -- even infinite loops are safely preempted.

## Technical Deep Dive

The BEAM maintains a run queue per scheduler thread (typically one per CPU core). When a process exhausts its reduction budget, it is placed at the back of its run queue and the next process begins executing. The context switch is extremely cheap (measured in nanoseconds) because BEAM processes are lightweight userspace constructs with their own stack and heap -- there is no kernel-level context switch involved.

Reduction costs are assigned to operations by the BEAM runtime. A simple function call costs 1 reduction. A `receive` that finds a matching message costs reductions proportional to the number of messages scanned. BIFs like `binary_to_term/1` or `lists:sort/1` consume reductions proportional to the size of their input, preventing large operations from blocking the scheduler.

NIFs (Native Implemented Functions) present a special challenge because they execute outside the BEAM's reduction accounting. A long-running NIF can block a scheduler thread, breaking real-time guarantees. The solution is either dirty schedulers (dedicated threads for long NIF operations) or yielding NIFs that manually return control to the scheduler at regular intervals.

The `Process.info(pid, :reductions)` call returns the total number of reductions a process has executed since it started, providing a CPU-time proxy useful for profiling.

## Usage in Prismatic Platform

Reduction monitoring is used in Prismatic Platform's performance analysis. The Quality Floor Guardian tracks reduction counts for critical GenServers (ToolRegistry, TopicRegistry, SourceRegistry) to detect computational regressions. A sudden increase in reductions per operation indicates an algorithm change or data growth that needs attention.

The platform avoids long-running synchronous operations in GenServers precisely because of reduction semantics -- a GenServer call that consumes millions of reductions would create tail latency for all other callers waiting in the GenServer's mailbox. Instead, expensive operations are delegated to Task processes supervised by TaskSupervisor.

## Code Examples

```elixir
defmodule PrismaticMonitor.ReductionTracker do
  @moduledoc """
  Tracks BEAM reduction counts for performance monitoring.
  Detects computational regressions in critical GenServers.
  """

  @spec measure((() -> term())) :: {term(), non_neg_integer()}
  def measure(fun) when is_function(fun, 0) do
    {:reductions, before} = Process.info(self(), :reductions)
    result = fun.()
    {:reductions, after_count} = Process.info(self(), :reductions)
    {result, after_count - before}
  end

  @spec process_reductions(pid()) :: {:ok, non_neg_integer()} | {:error, :not_alive}
  def process_reductions(pid) do
    case Process.info(pid, :reductions) do
      {:reductions, count} -> {:ok, count}
      nil -> {:error, :not_alive}
    end
  end

  @spec scheduler_utilization(pos_integer()) :: list({pos_integer(), float()})
  def scheduler_utilization(sample_ms \\ 1000) do
    :scheduler.sample()
    Process.sleep(sample_ms)
    :scheduler.utilization(:scheduler.sample())
    |> Enum.map(fn {:normal, id, percent, _} -> {id, percent} end)
  end

  @spec detect_regression(non_neg_integer(), non_neg_integer(), float()) :: :ok | {:regression, float()}
  def detect_regression(current, baseline, threshold \\ 1.5) do
    ratio = current / max(baseline, 1)
    if ratio > threshold, do: {:regression, ratio}, else: :ok
  end
end
```

## Best Practices

1. **Profile with reductions, not wall-clock time** -- reductions measure actual CPU work independent of system load and scheduling delays.
2. **Avoid long-running NIF calls** -- use dirty schedulers or yielding NIFs to prevent scheduler blocking.
3. **Delegate expensive work to Task processes** -- keep GenServer reduction counts low to maintain responsive mailbox processing.
4. **Monitor reduction growth** -- track reductions per operation over time to catch algorithmic regressions early.
5. **Set reduction budgets for batch operations** -- process large datasets in chunks, yielding between chunks with `Process.sleep(0)` to allow fair scheduling.

## Related Terms

- **Scheduler** -- the BEAM component that uses reductions for preemptive scheduling
- **Run Queue** -- the queue of processes waiting for scheduler time
- **Runtime** -- the execution environment where reductions are counted
- **Shared State** -- what BEAM's process model avoids through isolation

## See Also

- [BEAM Architecture](/architecture/) -- how reductions fit into the virtual machine design
- [Performance Monitoring](/capabilities/) -- reduction-based performance tracking

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
