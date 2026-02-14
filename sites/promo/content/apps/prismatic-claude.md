+++
title = "Prismatic Claude"
weight = 9
[extra]
icon = "brain"
color = "violet"
description = "Claude AI integration with stack-based conversation management and session lifecycle"
category = "AI"
files = "680"
status = "Production"
port = "N/A"
+++

## Abstract

Prismatic Claude provides the deep integration layer between the Prismatic Platform and Anthropic's Claude AI models, implementing stack-based conversation management, session lifecycle hooks, and the infrastructure for AI-assisted development, quality enforcement, and autonomous platform evolution. The StackConversation [GenServer](@/glossary/genserver.md) implements a frame-based conversation model where every interaction is tracked as an immutable frame on a stack, supporting operations including checkpoint creation, conversation forking, frame popping, and checkpoint restoration. The SessionLifecycle GenServer manages hooks that execute at four session boundaries (session_start, pre_command, post_command, session_end), ensuring [quality gates](@/glossary/quality-gates.md), evolution triggers, and context preservation happen automatically. A [circuit breaker](@/glossary/circuit-breaker.md) pattern protects against cascading failures from flaky [mix task](@/glossary/mix-task.md)s, auto-opening after three consecutive failures and auto-resetting after 60 seconds. The application manages bidirectional communication between human operators and the 404+ agent ecosystem through [Prismatic Agents](/apps/prismatic-agents/).

## 1. Introduction

### 1.1 Problem Statement

AI-assisted development requires structured conversation management that preserves context across interactions, enforces quality gates at session boundaries, and enables exploration of alternative approaches through conversation branching. Without structured conversation tracking, context is lost between sessions, quality checks are skipped, and the relationship between AI interactions and code changes becomes untraceable.

Prismatic Claude solves this by providing an [OTP](@/glossary/otp.md)-compliant infrastructure for conversation state management, session lifecycle automation, and [quality DNA](@/glossary/quality-dna.md) persistence across sessions.

### 1.2 Design Goals

1. **Stack-based conversation tracking** -- every interaction is an immutable frame on a stack, enabling replay, branching, and rollback.
2. **Session lifecycle automation** -- hooks at session boundaries ensure quality gates, evolution checks, and context preservation.
3. **Circuit breaker protection** -- flaky mix tasks cannot cascade into session lifecycle failures.
4. **Quality DNA persistence** -- cross-session quality state enables trend analysis and intervention tracking.
5. **Agent integration** -- structured dispatch to the 404+ agent ecosystem.
6. **[Telemetry](@/glossary/telemetry.md) coverage** -- every significant operation emits telemetry events for monitoring.

### 1.3 Scope

Prismatic Claude covers conversation management, session lifecycle, and AI integration infrastructure. It does not implement the AI models themselves (which are external) or agent-specific logic (which resides in [Prismatic Agents](/apps/prismatic-agents/)).

## 2. Architecture

### 2.1 System Design

```
User Input
       |
  StackConversation (Frame Creation)
  (immutable frame with input/output summary)
       |
  SessionLifecycle (Hook Execution)
  (pre_command quality gates, post_command evolution)
       |
  Agent Dispatch → [404+ Agents]
       |
  Quality DNA Update → Telemetry Events
       |
  Frame Completion → Stack Update
       |
  ETS + Disk Persistence
  (.claude/stack-conversation/)
```

### 2.2 Core Components

| Module | Responsibility |
|--------|----------------|
| `PrismaticClaude.StackConversation` | GenServer: frame-based conversation tracking with [ETS](@/glossary/ets.md) and disk persistence |
| `PrismaticClaude.SessionLifecycle` | GenServer: hook execution at session boundaries with circuit breaker |
| `PrismaticClaude.SessionHooks` | Default hook implementations for quality gates and evolution triggers |
| `PrismaticClaude.QualityDna` | Cross-session quality state persistence in JSON format |
| `PrismaticClaude.Telemetry` | Telemetry event setup for conversation and session [metrics](@/glossary/metrics.md) |

### 2.3 Process Topology

```
PrismaticClaude.Application (Supervisor, :one_for_one)
+-- PrismaticClaude.StackConversation (GenServer, 1128 lines)
|     ETS-backed frame storage with disk persistence
|     Commands: get_stack, get_frame, pop, fork, checkpoint, goto
+-- PrismaticClaude.SessionLifecycle (GenServer, 905 lines)
|     Hook registration, execution, circuit breaker
|     Phases: session_start, pre_command, post_command, session_end
+-- PrismaticClaude.Telemetry (setup)
      Event handler registration
```

### 2.4 Data Flow

User input triggers frame creation in StackConversation. The frame records input summary, assumptions, and decisions. SessionLifecycle executes registered hooks for the current phase. Hooks run mix tasks (quality gates, evolution scans) in isolated processes with timeout protection. The circuit breaker prevents cascading failures. After agent dispatch and response generation, the frame is completed with output summary and persisted to ETS and disk.

## 3. Implementation

### 3.1 Key Algorithms

**Frame [Immutability](@/glossary/immutability.md)**. Once a frame is created and completed, it cannot be modified. The `pop` operation removes frames from the stack but does not alter them. The `fork` operation creates a new branch starting from a specified frame, preserving the original stack.

**Circuit Breaker**. The SessionLifecycle circuit breaker tracks consecutive failures per hook. After three failures, the circuit opens, bypassing the hook for 60 seconds. After the reset timeout, the circuit enters half-open state, allowing one test execution. Success closes the circuit; failure reopens it.

### 3.2 Data Structures

```elixir
defmodule PrismaticClaude.StackConversation do
  use GenServer

  @type frame :: %{
    id: pos_integer(),
    input_summary: String.t(),
    output_summary: String.t(),
    assumptions: [String.t()],
    decisions: [String.t()],
    timestamp: DateTime.t(),
    checkpoint: String.t() | nil
  }

  @type state :: %{
    frames: [frame()],
    checkpoints: %{String.t() => pos_integer()},
    current_frame_id: pos_integer()
  }
end
```

### 3.3 API Surface

```elixir
# Stack operations
@spec get_stack() :: {:ok, [frame()]}
PrismaticClaude.StackConversation.get_stack()

@spec get_frame(pos_integer()) :: {:ok, frame()} | {:error, :not_found}
PrismaticClaude.StackConversation.get_frame(5)

@spec pop(pos_integer()) :: {:ok, [frame()]}
PrismaticClaude.StackConversation.pop(2)

@spec fork(pos_integer(), String.t()) :: {:ok, [frame()]}
PrismaticClaude.StackConversation.fork(3, "alternative-approach")

@spec checkpoint(String.t()) :: :ok
PrismaticClaude.StackConversation.checkpoint("before-refactor")

@spec goto(String.t()) :: :ok | {:error, :not_found}
PrismaticClaude.StackConversation.goto("before-refactor")

# Session lifecycle
@spec trigger(atom()) :: :ok
PrismaticClaude.SessionLifecycle.trigger(:session_start)
PrismaticClaude.SessionLifecycle.trigger(:pre_command)
PrismaticClaude.SessionLifecycle.trigger(:post_command)
PrismaticClaude.SessionLifecycle.trigger(:session_end)

# Hook registration
@spec register_hook(map()) :: :ok
PrismaticClaude.SessionLifecycle.register_hook(%{
  name: "custom-quality-check",
  phase: :pre_command,
  priority: 50,
  callback: &MyModule.quality_check/1,
  enabled: true
})
```

### 3.4 Configuration

```elixir
config :prismatic_claude,
  stack_persistence_path: ".claude/stack-conversation/",
  quality_dna_path: ".claude/quality-dna/current-state.json",
  session_context_path: ".claude/session-context/",
  circuit_breaker: %{
    failure_threshold: 3,
    reset_timeout: 60_000,
    half_open_max: 1
  },
  default_hooks: [:autoheal_baseline, :quality_gates, :autoevolve_scan, :session_save]
```

## 4. Integration

### 4.1 Dependencies

| Application | Relationship |
|-------------|--------------|
| [Prismatic Agents](/apps/prismatic-agents/) | Agent dispatch and execution |
| [Prismatic Safety](/apps/prismatic-safety/) | Quality gates and floor guardian |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Event emission and metrics |
| [Prismatic Storage](/apps/prismatic-storage/) | Stack and session persistence |

### 4.2 Dependents

| Application | Relationship |
|-------------|--------------|
| [Prismatic Web](/apps/prismatic-web/) | Development workflow dashboard |
| [Prismatic Annihilation](/apps/prismatic-annihilation/) | Auto-evolution trigger integration |

### 4.3 Inter-Process Communication

StackConversation uses ETS for fast frame access with periodic disk persistence. SessionLifecycle executes hooks as isolated processes with timeout protection. Telemetry events provide asynchronous [observability](@/glossary/observability.md).

### 4.4 External Integrations

Anthropic Claude API for AI model interaction. [Ollama](@/glossary/ollama.md) for local AI model execution. Mix build system for quality gate tasks.

## 5. Performance

### 5.1 Benchmarks

| Operation | Latency | Notes |
|-----------|---------|-------|
| Frame creation | < 1ms | ETS write + async disk persist |
| Stack retrieval | < 100 microseconds | ETS read |
| Checkpoint creation | < 1ms | ETS metadata update |
| Hook execution | 100ms-30s | Depends on mix task duration |
| Circuit breaker check | < 1 microsecond | State comparison |

### 5.2 Scalability

Single StackConversation per session (by design). SessionLifecycle supports multiple concurrent hook executions with priority ordering.

### 5.3 Resource Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 128 MB | 256 MB |
| Disk | 50 MB | 200 MB (session history) |

## 6. Testing Strategy

### 6.1 Unit Tests

StackConversation tests verify frame creation, immutability, pop, fork, checkpoint, and goto operations. Circuit breaker tests verify state transitions through closed, open, and half-open states.

### 6.2 Integration Tests

Full session lifecycle tests exercise hook registration, execution, and circuit breaker behavior with simulated mix task failures.

### 6.3 Property-Based Testing

StreamData generators produce random frame sequences to verify that stack operations maintain consistency and that checkpoint/goto operations are reversible.

## 7. Security Considerations

### 7.1 Threat Model

Session context may contain sensitive information. Disk persistence is restricted to the project directory. Frame content is not encrypted at rest.

### 7.2 Access Control

Prismatic Claude is a development-time tool with local filesystem access. No network-facing access control.

## 8. Operational Considerations

### 8.1 Deployment

Deploys as part of the umbrella [release](@/glossary/release.md). Persistence directories are created on first run.

### 8.2 Monitoring

Telemetry events: `[:prismatic_claude, :stack_conversation, :frame_created]`, `[:prismatic_claude, :session_lifecycle, :hook_executed]`, `[:prismatic_claude, :session_lifecycle, :circuit_opened]`.

### 8.3 Troubleshooting

| Symptom | Likely Cause | Resolution |
|---------|-------------|------------|
| Hooks not executing | Circuit breaker open | Wait for auto-reset or fix underlying task |
| Stack not persisting | Disk write permissions | Check directory permissions |
| Quality DNA stale | Session lifecycle not triggered | Verify session hooks registered |

## 9. Future Work

Planned enhancements include multi-session conversation merging, AI-powered frame summarization, automatic context compression for long sessions, and distributed session state across cluster nodes.

## References

- [Prismatic Agents](/apps/prismatic-agents/) -- Agent runtime
- [Prismatic Safety](/apps/prismatic-safety/) -- Quality enforcement
- [Anthropic Claude](https://claude.ai/) -- AI model provider
- [Ollama](https://ollama.ai/) -- Local AI model runtime

## Related Agents

- [ChatGPT Analyze](@/agents/chatgpt-analyze.md) -- Provides AI model analysis capabilities that complement Claude integration for multi-model intelligence workflows
- [Evolution Orchestrator Supreme](@/agents/evolution-orchestrator-supreme.md) -- Drives autonomous platform evolution through session lifecycle hooks and quality gate enforcement
- [DX Brutalist Analyst](@/agents/dx-brutalist-analyst.md) -- Evaluates developer experience of the Claude integration layer with uncompromising quality standards

## Related Capabilities

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Governs the interface between Claude AI sessions and the 404 agent ecosystem through standardized dispatch protocols
- [Session Discipline](@/capabilities/session-discipline.md) -- Enforces mandatory session lifecycle requirements including context preservation, commit discipline, and quality gate compliance
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Epistemic framework ensuring AI-generated claims carry proper confidence scores and provenance tracking
