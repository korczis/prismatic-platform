+++
title = "Task Module"
weight = 39
[extra]
category = "technology"
description = "Elixir abstraction for spawning and awaiting asynchronous computations"
related_terms = ["genserver", "otp", "supervision-tree", "process-isolation", "beam", "supervisor"]
+++

## Definition

The Task module in Elixir provides a convenient abstraction for executing code asynchronously within supervised or unsupervised processes. Tasks are short-lived processes designed for one-off computations that return a result, using `Task.async/1` and `Task.await/1` for parallel work with timeouts. `Task.Supervisor` integrates tasks into OTP supervision trees, enabling fault-tolerant parallel computation with automatic cleanup on failure. Unlike GenServer, Tasks are not meant for long-running stateful processes.

## Context in Prismatic

The Prismatic Platform uses Task modules extensively across its 89 umbrella applications for parallelizing independent operations. EASM asset discovery in Prismatic Perimeter spawns supervised tasks for concurrent DNS lookups and certificate queries. The quality gates system runs multiple static analysis checks as parallel tasks with configurable timeouts. Agent coordination in prismatic_agents uses Task.Supervisor to fan out work across the 434 runtime agents while maintaining supervision guarantees.

## Key Characteristics

- **Async/Await Pattern**: `Task.async` and `Task.await` provide structured concurrency with timeout protection
- **Supervised Execution**: `Task.Supervisor` ensures crashed tasks are cleaned up without orphaned processes
- **Parallel Map**: `Task.async_stream` enables bounded parallel processing of collections with backpressure
- **Linked or Unlinked**: Tasks can be linked to callers for crash propagation or run independently under supervisors

## Related Terms

- [GenServer](@/glossary/genserver.md) - Long-running stateful process alternative to short-lived tasks
- [OTP](@/glossary/otp.md) - Framework providing Task and supervision infrastructure
- [Supervision Tree](@/glossary/supervision-tree.md) - Process hierarchy managing task lifecycles
- [Process Isolation](@/glossary/process-isolation.md) - BEAM isolation model underlying task safety
- [Supervisor](@/glossary/supervisor.md) - Parent process managing task process lifecycles

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
