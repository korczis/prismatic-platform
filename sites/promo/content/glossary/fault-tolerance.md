+++
title = "Fault Tolerance"
weight = 15
[extra]
category = "architecture"
description = "System ability to continue operating correctly despite component failures"
related_terms = ["let-it-crash", "supervisor", "circuit-breaker", "otp", "self-healing", "process-isolation", "beam", "backpressure", "chaos-engineering", "observability", "distributed-system"]
+++

## Definition

Fault tolerance is a system design property ensuring continued correct operation even when individual components fail. Rather than attempting to prevent all failures -- an approach that produces brittle, over-engineered systems -- fault-tolerant systems accept that failures are inevitable and design for rapid detection, isolation, and recovery. The goal is not a system that never fails, but a system that fails gracefully: degrading non-critical functionality while maintaining core operations, recovering automatically from transient failures, and escalating persistent failures to human operators with full diagnostic context.

This philosophy is deeply embedded in the Erlang/OTP ecosystem and, by extension, in the [BEAM](@/glossary/beam.md) virtual machine that powers Elixir. Joe Armstrong, Erlang's creator, designed the language specifically for telecommunications systems that required 99.9999999% uptime (nine nines, or approximately 31 milliseconds of downtime per year). The fault tolerance techniques that emerged from this requirement -- process isolation, supervision trees, and the let-it-crash philosophy -- remain the most battle-tested approach to building resilient distributed systems.

The Prismatic Platform inherits these guarantees from the BEAM VM and extends them through application-level systems: the SEADF [self-healing](@/glossary/self-healing.md) framework, the Quality Floor Guardian, and the [circuit breaker](@/glossary/circuit-breaker.md) patterns that protect external dependency boundaries. The result is a platform that can sustain individual process crashes, external service outages, and even partial infrastructure failures while maintaining its core intelligence-gathering and analysis operations.

## The Erlang/OTP Approach

Erlang's approach to fault tolerance is philosophically distinct from the dominant paradigm in software engineering. Most languages and frameworks treat errors as problems to be prevented through defensive programming -- null checks, exception handling, input validation, and defensive copies. Erlang treats errors as facts of life to be managed through structural isolation and automated recovery.

The difference is analogous to two approaches to building earthquake-resistant structures. The defensive approach tries to build a structure so rigid that it cannot be damaged -- but when a sufficiently strong earthquake arrives, the rigid structure shatters catastrophically. The OTP approach builds a structure that flexes: individual components may fail, but the overall structure absorbs the shock and replaces damaged components automatically.

Three principles underpin Erlang's approach:

1. **Processes are cheap and isolated**: Creating a process costs approximately 2-3 microseconds and 2KB of memory. Processes share no memory. A crash in one process cannot corrupt another process's state.

2. **Supervisors replace failed processes**: When a process crashes, its [supervisor](@/glossary/supervisor.md) detects the failure (via linked exit signals) and starts a replacement process with clean initial state. This happens automatically, without application code intervention.

3. **Failure is information**: A crashed process generates diagnostic data (the crash reason, the state at crash time, the stack trace) that supervisors and logging systems capture. Failure is not hidden or suppressed -- it is surfaced, recorded, and used to improve the system.

## Process Isolation

[Process isolation](@/glossary/process-isolation.md) is the foundation upon which all other fault tolerance mechanisms are built. In the BEAM VM, every process has its own heap, its own stack, and its own garbage collector. There is no shared mutable state between processes. Communication occurs exclusively through [message passing](@/glossary/message-passing.md), which copies data between process heaps.

This isolation provides several guarantees critical to fault tolerance:

| Guarantee | Mechanism | Fault Tolerance Impact |
|-----------|-----------|----------------------|
| **Memory safety** | Per-process heaps, no shared pointers | A buffer overflow in one process cannot corrupt another |
| **Crash containment** | Isolated execution contexts | A crash terminates only the affected process |
| **Independent GC** | Per-process garbage collection | GC pauses affect only the pausing process, not the system |
| **Fair scheduling** | Preemptive scheduling with reduction counting | A busy or stuck process cannot starve others |

The practical consequence is that a Prismatic Platform agent that encounters corrupted data, an unexpected input format, or a programming error will crash in isolation. The agent's supervisor detects the crash, logs the diagnostic information, and starts a fresh agent process -- all within milliseconds. Other agents, the web interface, the API layer, and the storage system continue operating without interruption.

## Supervision Trees

[Supervisor](@/glossary/supervisor.md) trees are the organizational structure that makes process isolation useful for fault tolerance. Without supervisors, a crashed process would simply disappear, leaving a gap in the system. Supervisors ensure that crashed processes are replaced, that dependent processes are restarted in the correct order, and that persistent failures are escalated.

The supervision tree in the Prismatic Platform mirrors the platform's domain structure:

```
PrismaticSupervisor (one_for_one)
|
+-- StorageDomainSupervisor (rest_for_one)
|   +-- PrismaticStorageCore
|   +-- PrismaticStorageETS
|   +-- PrismaticStorageEcto
|   +-- PrismaticStorageMeilisearch
|
+-- WebDomainSupervisor (one_for_one)
|   +-- PrismaticWeb.Endpoint
|   +-- PrismaticApi.Endpoint
|
+-- AgentDomainSupervisor (one_for_one)
|   +-- AgentRegistry
|   +-- AgentPoolSupervisor (one_for_one)
|       +-- Agent_1 ... Agent_N
|
+-- IntelligenceDomainSupervisor (rest_for_one)
    +-- PipelineRegistry
    +-- PipelineWorkerPool
    +-- ResultAggregator
```

Each domain supervisor isolates its domain's failures. A crash in the storage layer does not restart web processes. A crash in the agent pool does not affect the intelligence pipeline. Within each domain, the chosen strategy reflects the dependency relationships between components.

## Circuit Breakers

[Circuit breakers](@/glossary/circuit-breaker.md) complement supervision trees by handling a class of failures that supervisors alone cannot address: slow external dependencies. A supervisor excels at handling fast failures (process crashes), but it cannot help when an external API is responding slowly, consuming the calling process's time and resources without actually crashing.

Circuit breakers address this by monitoring failure rates and temporarily stopping requests to degraded dependencies. The pattern operates as a state machine:

- **Closed**: Normal operation. Requests pass through. Failures are counted.
- **Open**: Failure threshold exceeded. Requests immediately fail without attempting the external call. A timer starts for recovery probing.
- **Half-Open**: Timer expired. A limited number of test requests are allowed through. Success closes the circuit; failure re-opens it.

In the Prismatic Platform, circuit breakers protect every external dependency boundary: database connections, API calls to [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), [GreyNoise](@/glossary/greynoise.md), LLM provider calls to [Ollama](@/glossary/ollama.md), and inter-service communication.

## Graceful Degradation

Fault tolerance does not mean that all functionality is maintained during failures. It means that the system degrades gracefully: losing non-critical functionality while preserving core operations. The Prismatic Platform implements graceful degradation through a tiered service model:

| Service Tier | During Partial Failure | Example |
|-------------|----------------------|---------|
| **Critical** | Always maintained | Core epistemic pipeline, belief graph integrity |
| **Important** | Maintained with reduced performance | Agent execution, OSINT scanning |
| **Standard** | May queue or delay | Report generation, promo site building |
| **Optional** | May be temporarily disabled | Metrics dashboards, non-critical notifications |

The key design principle is **explicit degradation**: the system knows which services are critical and which are optional, and it makes deliberate choices about what to sacrifice. This is superior to the common pattern of implicit degradation, where random components fail unpredictably based on which resource is exhausted first.

## Comparison with Traditional Error Handling

The fault tolerance approach used in Prismatic (and OTP systems generally) differs fundamentally from the exception-handling paradigm dominant in languages like Java, Python, and JavaScript.

| Dimension | Traditional Exception Handling | OTP Fault Tolerance |
|-----------|-------------------------------|---------------------|
| **Philosophy** | Prevent crashes at all costs | Accept crashes, automate recovery |
| **Error location** | Inline with business logic | Separated into supervisor hierarchy |
| **State after error** | Uncertain (partially modified state) | Clean (fresh process with initial state) |
| **Recovery responsibility** | The function that caught the error | The supervisor that monitors the process |
| **Failure scope** | Entire thread/request may be compromised | Only the specific process is affected |
| **Cognitive burden** | Developer must anticipate every error | Developer handles expected cases; supervisor handles the rest |

The traditional approach produces code cluttered with try/catch blocks, null checks, and defensive validation. The OTP approach produces clean business logic focused on the happy path, with recovery logic centralized in the supervision tree. The result is code that is both more readable and more resilient.

```elixir
# OTP approach: handle expected cases, let supervisor handle the rest
defmodule PrismaticOSINT.Scanner do
  use GenServer

  @impl GenServer
  def handle_call({:scan, target}, _from, state) do
    case PrismaticOSINT.API.query(target) do
      {:ok, results} ->
        {:reply, {:ok, process_results(results)}, state}
      {:error, :rate_limited} ->
        {:reply, {:error, :retry_later}, state}
      # Unexpected errors? Process crashes. Supervisor restarts.
      # No catch-all needed. No silent error swallowing.
    end
  end
end
```

## BEAM VM Guarantees

The [BEAM](@/glossary/beam.md) virtual machine provides several guarantees that make OTP-style fault tolerance possible. These are not library features that can be replicated in other runtimes -- they are properties of the virtual machine itself:

| Guarantee | Description | Impact on Fault Tolerance |
|-----------|-------------|--------------------------|
| **Preemptive scheduling** | No process can monopolize the CPU | Infinite loops and runaway computations are contained |
| **Per-process GC** | Garbage collection pauses affect only one process | No system-wide GC pauses (unlike JVM stop-the-world) |
| **Soft real-time** | Scheduling guarantees bounded latency | System remains responsive even under load |
| **Hot code reload** | Code can be updated without stopping the system | Bug fixes can be deployed without downtime |
| **Distribution** | Transparent communication across nodes | Fault tolerance extends across physical machines |

These guarantees mean that the Prismatic Platform's fault tolerance is not aspirational -- it is architectural. The platform inherits industrial-grade resilience from the BEAM VM and extends it through application-level self-healing systems.

## Related Terms

- [Let It Crash](@/glossary/let-it-crash.md) -- Philosophy enabling fault tolerance through supervised failure
- [Supervisor](@/glossary/supervisor.md) -- OTP behavior implementing automatic recovery
- [Process Isolation](@/glossary/process-isolation.md) -- Memory isolation preventing cross-process corruption
- [Circuit Breaker](@/glossary/circuit-breaker.md) -- Pattern preventing cascading failures across boundaries
- [Self-Healing](@/glossary/self-healing.md) -- Platform-level automated recovery building on OTP foundations
- [BEAM](@/glossary/beam.md) -- Virtual machine providing fault tolerance guarantees
- [OTP](@/glossary/otp.md) -- Framework providing supervision and fault tolerance infrastructure
- [Backpressure](@/glossary/backpressure.md) -- Flow control preventing resource exhaustion failures
- [Chaos Engineering](@/glossary/chaos-engineering.md) -- Testing methodology that validates fault tolerance
- [Observability](@/glossary/observability.md) -- Monitoring enabling failure detection and diagnosis
- [Distributed System](@/glossary/distributed-system.md) -- Systems requiring fault tolerance across network boundaries
- [Message Passing](@/glossary/message-passing.md) -- Communication mechanism preserving process isolation

## See Also

- [Architecture](@/architecture/_index.md) -- Platform resilience architecture
- [Technologies](@/technologies/_index.md) -- BEAM VM and OTP technology details
- [Capabilities](@/capabilities/_index.md) -- Platform fault tolerance capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)