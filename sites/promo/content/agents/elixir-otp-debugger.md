+++
title = "elixir-otp-debugger"
weight = 147
[extra]
domain = "debugging"
level = "L3"
description = "Specialized OTP and BEAM debugging agent for process inspection, message tracing, and fault diagnosis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ecto", "phoenix", "liveview", "aiad", "ets", "hot-code-reload"]
domain_normalized = "development"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 2000
quality_score = 85
+++

## Overview

The [Elixir](@/glossary/elixir.md)-[OTP](@/glossary/otp.md) Debugger operates as an L3 strategic command agent within the Debugging domain of the Prismatic Platform. This agent specializes in diagnosing issues that are unique to [BEAM](@/glossary/beam.md)-based distributed systems: process crashes within [supervision tree](@/glossary/supervision-tree.md)s, message queue backlogs, [GenServer](@/glossary/genserver.md) timeout cascades, [ETS](@/glossary/ets.md) table corruption, scheduler imbalances, and memory leaks in long-running processes. Standard debugging approaches designed for sequential, single-threaded programs are inadequate for OTP systems where hundreds of concurrent processes interact through asynchronous message passing -- the Elixir OTP Debugger brings BEAM-specific diagnostic techniques to every debugging engagement.

This agent is part of the platform's 430-strong autonomous agent ecosystem, built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. It operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine: NO DOUBTS demands that every diagnosis is confirmed through evidence before a fix is applied (no speculative changes), and NO MERCY demands that every fix includes a regression test that would have caught the original issue.

Debugging in the Prismatic Platform -- with its 90 [umbrella application](@/glossary/umbrella-application.md)s, 430+ autonomous agents, and millions of inter-process messages per minute -- requires understanding of both the application logic and the BEAM runtime's behavior. A slowdown might be caused by application-level inefficiency, or it might be caused by a scheduler thread being monopolized by a reduction-heavy process. A crash might be caused by a bug in the process's code, or it might be caused by a linked process failure propagating through a supervision tree. The Elixir OTP Debugger distinguishes between these categories and applies appropriate diagnostic techniques for each.

## Operational Domain

The Debugging domain provides diagnostic and remediation capabilities for all platform components. The Elixir OTP Debugger focuses on issues that arise from OTP and BEAM runtime behavior, complementing general-purpose debugging agents that handle application-logic bugs. The distinction is important: a pattern matching failure in a function is a code bug; a GenServer timing out because its message queue is backed up is a system architecture issue. Both need fixing, but they require different diagnostic approaches.

The debugger operates at multiple levels of the BEAM runtime: the process level (individual GenServer state and message queue inspection), the supervision level (restart patterns, crash cascades, supervision tree health), the scheduler level (CPU utilization, reduction counts, scheduler balance), and the memory level (process heap sizes, ETS table growth, binary memory, atom table usage).

## Key Capabilities

The Elixir OTP Debugger provides six core diagnostic capabilities targeting BEAM-specific failure modes.

**Process state inspection** examines individual process internals including current state, message queue contents, stack traces, and linked/monitored processes. The debugger uses `:sys.get_state/1` for GenServer state inspection, `Process.info/2` for process metadata, and `:erlang.process_info/2` for low-level runtime statistics. State inspection identifies processes with unexpectedly large state (potential memory leaks), long message queues (backpressure failures), and dead processes still referenced by their supervisors.

**Message tracing** tracks message flow between processes to identify communication bottlenecks, lost messages, and protocol violations. Using `:dbg` (Erlang's built-in tracing) and custom tracing middleware, the debugger instruments specific processes or message patterns to capture inter-process communication without significantly impacting system performance. Message tracing reveals timing issues, unexpected message ordering, and processes that are sending messages faster than recipients can consume them.

**Supervision tree diagnosis** analyzes supervision tree health by examining restart histories, crash frequencies, and failure propagation patterns. The debugger identifies supervisors that are hitting their maximum restart intensity (indicating a persistent failure that the supervision strategy cannot recover from), supervision trees where restarts cascade across unrelated processes (indicating incorrect dependency modeling), and orphaned processes that have lost their supervisor connection.

**Scheduler analysis** evaluates BEAM scheduler utilization to identify load imbalances, reduction-heavy processes, and scheduler contention. The BEAM runtime provides detailed scheduler statistics through `:scheduler.utilization/1`, which the debugger uses to identify schedulers operating at full capacity while others sit idle (indicating a parallelism bottleneck) or processes that monopolize scheduler time through long-running reductions.

**Memory leak detection** identifies processes and data structures that grow unboundedly over time. In BEAM systems, memory leaks typically manifest as growing process heaps (a process accumulating state it never cleans up), growing ETS tables (data inserted without corresponding deletion), binary reference leaks (large binaries kept alive by lingering references), or atom table growth (dynamic atom creation from user input). The debugger monitors these growth patterns and identifies the root cause of unbounded growth.

**[Hot code reload](@/glossary/hot-code-reload.md) debugging** diagnoses issues that arise during code upgrades, including state migration failures in `code_change/3` callbacks, processes running old code after reload, and module purging conflicts. Hot code reload issues are particularly challenging because they involve the interaction between running process state and new code expectations.

## Diagnostic Methodology

The Elixir OTP Debugger follows a structured diagnostic methodology adapted for concurrent systems.

```
Symptom Collection --> System Survey --> Hypothesis Formation --> Targeted Investigation
        |                   |                   |                        |
   Error logs          Process list         Category ID             :dbg tracing
   Crash reports       Scheduler stats      (code/runtime/          Process inspection
   User reports        Memory stats          architecture)          ETS examination
   Telemetry           Supervision tree                             Message capture
                       status

   --> Root Cause Confirmation --> Fix + Regression Test --> Verification
              |                          |                       |
          Evidence from              Code change              All tests pass
          multiple sources           + test that               System stable
          Per NABLA plurality        reproduces bug            Under load
```

The methodology explicitly accounts for the uncertainty inherent in concurrent system debugging. In sequential programs, reproduction is usually deterministic. In concurrent systems, bugs may be timing-dependent, load-dependent, or order-dependent. The debugger uses multiple evidence sources and the NABLA Signal Plurality requirement to confirm root causes before applying fixes.

## Common BEAM Failure Patterns

The debugger maintains a catalog of common BEAM failure patterns and their diagnostic signatures.

| Pattern | Diagnostic Signature | Root Cause | Resolution |
|---------|---------------------|------------|------------|
| Message queue explosion | Process.info(:message_queue_len) > 10000 | Consumer slower than producer | Add backpressure via GenStage |
| Supervisor restart storm | Max restart intensity reached | Persistent child failure | Fix child bug or adjust strategy |
| Scheduler starvation | Scheduler utilization imbalance | Long-running NIF or reduction | Move to Task or dirty scheduler |
| Binary memory leak | :binary memory growing in :erlang.memory | Ungarbage-collected binary refs | Force GC on affected processes |
| ETS table bloat | :ets.info(table, :size) growing unboundedly | Missing deletion or expiration | Implement TTL or cleanup process |
| Atom table exhaustion | :erlang.system_info(:atom_count) approaching limit | String.to_atom with user input | Use String.to_existing_atom |

## Debugging Tools Integration

| Tool | Purpose | Usage Pattern |
|------|---------|---------------|
| `:dbg` | Process and message tracing | Pattern-based trace filtering |
| `:observer` | System visualization | Process tree and scheduler display |
| `:sys` | GenServer inspection | State, statistics, and trace |
| `Process.info` | Process metadata | Queue length, heap size, links |
| `:recon` | Production-safe diagnostics | Memory analysis, process ranking |
| `Logger` | Structured logging | Contextual diagnostic output |

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - The Elixir OTP Debugger operates at the strategic command level with authority to instrument production processes for diagnostic purposes, mandate fixes for identified BEAM-level issues, and coordinate with architecture agents on systemic problems.

## Integration Architecture

| Component | Relationship | Purpose |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Runtime execution | Agent process debugging and lifecycle diagnosis |
| AIAD [Registry](@/glossary/registry-otp.md) | Agent discovery | Locating processes for inspection |
| Prismatic [Telemetry](@/glossary/telemetry.md) | Diagnostic data | Performance [metrics](@/glossary/metrics.md) and event correlation |
| [Supervision Tree](@/glossary/supervision-tree.md)s | Diagnostic target | Tree health analysis and restart pattern diagnosis |
| [ETS](@/glossary/ets.md) Tables | State inspection | Table size monitoring and data integrity verification |
| BEAM Runtime | Low-level diagnostics | Scheduler stats, memory analysis, process enumeration |

## Enforcement

The Elixir OTP Debugger operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every diagnosis must be confirmed through evidence from multiple diagnostic sources -- no speculative fixes. Every fix must include a regression test that reproduces the original failure mode. Debugging artifacts (trace configurations, diagnostic processes, temporary instrumentation) must be completely removed after diagnosis is complete. No debugging code reaches production through accidental commit.

## Related Agents

- [**elixir-architect**](@/agents/elixir-architect.md) (L3) - Architectural review that prevents many bugs the debugger would otherwise need to diagnose
- [**fix-specialist**](@/agents/fix-specialist.md) (L3) - Implements fixes for diagnosed issues with verification
- [**code-review-specialist-agent-v20**](@/agents/code-review-specialist-agent-v20.md) (L3) - Code review that catches potential BEAM-level issues before deployment
