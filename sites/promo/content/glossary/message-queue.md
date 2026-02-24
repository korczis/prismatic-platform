+++
title = "Message Queue"
weight = 50
[extra]
description = "A message queue (mailbox) in BEAM systems is a per-process FIFO buffer that receives messages sent by other processes, providing the fundamental communication mechanism for Erlang/Elixir's actor-based concurrency model"
category = "platform"
related_terms = ["process", "memory", "memory-leak", "pubsub", "genserver"]
tags = ["glossary", "message-queue", "mailbox", "beam", "concurrency", "actor-model", "ipc", "process-communication"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 87
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "BEAM process mailboxes are the foundation of Prismatic Platform's concurrent architecture, enabling 530 agents and 127 OSINT tools to communicate without shared state"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["message queue", "mailbox", "process mailbox", "message passing", "actor model", "BEAM concurrency", "asynchronous messaging", "process communication"]
image = "/images/sections/glossary.png"
image_alt = "Message Queue - Prismatic Platform"
word_count = 930
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

In the BEAM virtual machine, every process has a message queue (also called a mailbox) -- a FIFO buffer that stores messages sent to the process by other processes or by the runtime system. Message sending is asynchronous and never fails: `send(pid, message)` always returns immediately, depositing the message in the target process's queue regardless of whether the target is ready to process it. The receiving process uses `receive` blocks (or GenServer callbacks) to selectively pattern-match messages from its queue.

This message-passing architecture is the foundation of BEAM's concurrency model. Processes share no memory -- all communication occurs through explicit message passing. This eliminates race conditions, deadlocks on shared data, and the need for mutexes or locks. The trade-off is that data must be copied between processes (except for large binaries, which are reference-counted on a shared heap), adding overhead proportional to message size.

## Technical Deep Dive

Message queue implementation in the BEAM has evolved significantly. Modern BEAM (OTP 24+) uses a fragmented message queue where incoming messages are first stored in an outer queue accessible by senders, then moved to an inner queue accessible only by the receiving process. This reduces lock contention -- senders never block on each other, and the receiver can process messages from its inner queue without holding the outer queue lock.

Selective receive -- where a process matches only specific message patterns -- has performance implications. When a process executes a `receive` with a pattern that does not match the oldest messages, the runtime must scan through the queue looking for a matching message. For queues with thousands of messages, this scan becomes O(n) per receive. The solution is either process the messages in order (matching all patterns in one receive block) or use reference-based selective receive (matching on a unique reference generated before the expected response).

Backpressure is the critical design consideration. Since message sending never fails or blocks, a fast producer can overwhelm a slow consumer, causing unbounded queue growth that eventually exhausts memory. GenServer's `handle_call` provides natural backpressure (the caller blocks until the server responds), but `handle_cast` and raw `send` do not. Monitoring `:message_queue_len` is essential for detecting overloaded processes.

## Usage in Prismatic Platform

The Prismatic Platform uses message queues extensively through GenServer, PubSub, and direct process communication. The OSINT tool execution pipeline broadcasts results via Phoenix.PubSub, which internally uses process message queues to deliver events to all subscribers. The DD pipeline's PubSub topic `"dd:pipeline"` uses the same mechanism for real-time pipeline event streaming to LiveView dashboards.

Agent coordination across 530 AIAD agents relies on message passing for task delegation, result collection, and status reporting. The SessionLifecycle GenServer coordinates session hooks through call/cast patterns, with circuit breaker protection that prevents cascading failures when hook execution is slow. The platform monitors message queue lengths for all registered GenServers, treating queues above 1000 messages as a warning and above 10000 as critical.

## Code Examples

```elixir
defmodule PrismaticAgents.TaskDispatcher do
  @moduledoc "Dispatches tasks to agent processes with backpressure awareness."

  use GenServer

  @max_queue_length 5000

  @spec dispatch(pid(), term()) :: :ok | {:error, :overloaded}
  def dispatch(agent_pid, task) do
    case Process.info(agent_pid, :message_queue_len) do
      {:message_queue_len, len} when len > @max_queue_length ->
        {:error, :overloaded}

      {:message_queue_len, _len} ->
        GenServer.cast(agent_pid, {:execute, task})
        :ok

      nil ->
        {:error, :process_dead}
    end
  end

  @spec dispatch_with_backpressure(pid(), term(), timeout()) :: {:ok, term()} | {:error, term()}
  def dispatch_with_backpressure(agent_pid, task, timeout \\ 30_000) do
    try do
      GenServer.call(agent_pid, {:execute, task}, timeout)
    catch
      :exit, {:timeout, _} -> {:error, :timeout}
      :exit, {:noproc, _} -> {:error, :process_dead}
    end
  end

  @impl GenServer
  def handle_cast({:execute, task}, state) do
    result = execute_task(task)
    broadcast_result(task, result)
    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:execute, task}, _from, state) do
    result = execute_task(task)
    {:reply, {:ok, result}, state}
  end

  defp execute_task(task), do: %{status: :completed, task: task}
  defp broadcast_result(task, result) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "agents:results", {task, result})
  end
end
```

## Best Practices

Use `GenServer.call/3` instead of `cast/2` when backpressure is needed -- calls naturally throttle the sender. Monitor `:message_queue_len` for all long-running processes and alert before queues reach dangerous sizes. Design receive patterns to match messages in arrival order when possible to avoid O(n) selective receive scans. Use reference-based matching (`make_ref()`) for request-response patterns to skip irrelevant messages efficiently. Implement load shedding (dropping messages) for processes that cannot keep up rather than allowing unbounded growth. Set GenServer `:hibernate` for processes with long idle periods to compact their mailbox and heap.

## Related Terms

- **Process** -- BEAM processes that own message queues
- [Memory](@/glossary/memory.md) -- heap memory consumed by message queue contents
- [Memory Leak](@/glossary/memory-leak.md) -- unbounded queue growth as a leak vector

## See Also

- [Architecture](/architecture/) -- actor-based concurrency architecture
- [Capabilities](/capabilities/) -- distributed communication capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
