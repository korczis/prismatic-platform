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

## Overview

Prismatic Claude provides the deep integration layer between the Prismatic Platform and Anthropic's Claude AI models. It implements stack-based conversation management, session lifecycle hooks, and the infrastructure for AI-assisted development, quality enforcement, and autonomous platform evolution.

This application is the backbone of the platform's AI-powered development workflow, managing conversation state, context windows, and the bidirectional communication between human operators and the 404+ [agent ecosystem](/apps/prismatic-agents/).

## Key Features

### Stack-Based Conversation Management

The StackConversation GenServer implements a frame-based conversation model where every interaction is tracked as an immutable frame on a stack.

```elixir
# Stack operations
{:ok, stack} = PrismaticClaude.StackConversation.get_stack()
{:ok, frame} = PrismaticClaude.StackConversation.get_frame(5)

# Create a checkpoint
:ok = PrismaticClaude.StackConversation.checkpoint("before-refactor")

# Fork conversation from frame 3
{:ok, new_stack} = PrismaticClaude.StackConversation.fork(3, "alternative-approach")

# Restore to checkpoint
:ok = PrismaticClaude.StackConversation.goto("before-refactor")

# Pop last 2 frames (destructive)
{:ok, popped} = PrismaticClaude.StackConversation.pop(2)
```

### Session Lifecycle Management

The SessionLifecycle GenServer manages hooks that execute at session boundaries, ensuring quality gates, evolution triggers, and context preservation happen automatically.

```elixir
# Session lifecycle triggers
PrismaticClaude.SessionLifecycle.trigger(:session_start)
# => Executes: autoheal.baseline, autoevolve status, context loading

PrismaticClaude.SessionLifecycle.trigger(:pre_command)
# => Executes: quality.gates.check --fast

PrismaticClaude.SessionLifecycle.trigger(:post_command)
# => Executes: autoevolve.scan --quick

PrismaticClaude.SessionLifecycle.trigger(:session_end)
# => Executes: autoheal.cycle, autoevolve.mega, context save
```

### Hook Registration

```elixir
# Register a custom session hook
PrismaticClaude.SessionLifecycle.register_hook(%{
  name: "custom-quality-check",
  phase: :pre_command,
  priority: 50,
  callback: &MyModule.quality_check/1,
  enabled: true
})

# List registered hooks
{:ok, hooks} = PrismaticClaude.SessionLifecycle.list_hooks()
```

## Architecture

```
User Input → StackConversation (Frame Creation)
                    ↓
             SessionLifecycle (Hook Execution)
                    ↓
             Agent Dispatch → [404+ Agents]
                    ↓
             Quality DNA Update → Telemetry Events
                    ↓
             Frame Completion → Stack Update
```

### Core Components

| Component | Purpose | Storage |
|-----------|---------|---------|
| **StackConversation** | Frame-based conversation tracking | ETS + disk persistence |
| **SessionLifecycle** | Hook execution at session boundaries | GenServer state |
| **SessionHooks** | Default hook implementations | Module functions |
| **Quality DNA** | Cross-session quality state | JSON file persistence |

### OTP Supervision

```
PrismaticClaude.Application
├── PrismaticClaude.StackConversation (GenServer)
├── PrismaticClaude.SessionLifecycle (GenServer)
└── PrismaticClaude.Telemetry (setup)
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Agents](/apps/prismatic-agents/) | Agent dispatch and execution |
| [Prismatic Safety](/apps/prismatic-safety/) | Quality gates and floor guardian |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Event emission and metrics |
| [Prismatic Storage](/apps/prismatic-storage/) | Stack and session persistence |

## Telemetry Events

```elixir
# Emitted events
[:prismatic_claude, :stack_conversation, :frame_created]
[:prismatic_claude, :stack_conversation, :frame_popped]
[:prismatic_claude, :stack_conversation, :checkpoint_created]
[:prismatic_claude, :stack_conversation, :fork_created]
[:prismatic_claude, :session_lifecycle, :hook_executed]
[:prismatic_claude, :session_lifecycle, :phase_triggered]
```

## Circuit Breaker

The SessionLifecycle includes a circuit breaker pattern to prevent cascading failures from flaky mix tasks:

```elixir
# Circuit breaker configuration
%{
  failure_threshold: 3,     # Opens after 3 consecutive failures
  reset_timeout: 60_000,    # Auto-resets after 60 seconds
  half_open_max: 1          # Allows 1 test request when half-open
}
```

## Related Agents

- **archer-supreme** - Supreme tactical authority, primary Claude interaction agent
- **supreme-coordinator** - Platform-wide strategic coordination
- **chronic-documentation-specialist** - Automated documentation from session data

## Production Status

**Status**: Production Core - Always Active
**Stack Storage**: ETS-backed with `.claude/stack-conversation/` persistence
**Session Hooks**: 6 default hooks across 4 lifecycle phases
**Circuit Breaker**: Auto-recovery after 60 seconds
**Telemetry**: Full event coverage for monitoring
