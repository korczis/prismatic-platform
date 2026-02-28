# Stack-Based Conversation Mode

**Epistemic Architecture for AI Conversations**

> *"Conversations are not linear streams but explorable knowledge graphs. Each exchange creates an immutable frame. Understanding emerges through disciplined frame management and backtracking capabilities."*

## Overview

Stack-Based Conversation Mode transforms how AI conversations are managed by treating dialogue as an explorable knowledge graph rather than a linear stream. Every user↔assistant exchange creates an **immutable frame** on the Active Stack.

**Authority Level**: COSMIC CLEARANCE - Universal Implementation

## Core Concepts

### Frames

A **Frame** represents a single user↔assistant exchange:

```elixir
%Prismatic.StackMode.Frame{
  frame_id: 0,                    # Sequential, immutable ID
  user_summary: "Asked about...", # 1-2 line summary
  assistant_summary: "Explained...", # 1-3 line summary
  assumptions: ["Assumption 1"],  # Key assumptions introduced
  decisions: ["Decision 1"],      # Conclusions reached
  bifurcation_markers: [],        # Potential branch points
  checkpoint_tags: ["safe"],      # Named restore points
  created_at: ~U[2026-01-23 10:30:00Z]
}
```

### Active Stack

The **Active Stack** is the current sequence of frames that defines context:

```
┌─────────────────────────────────────────────┐
│              ACTIVE STACK                   │
├─────────────────────────────────────────────┤
│ Frame 0: Initial context                    │
│ Frame 1: First exchange                     │
│ Frame 2: Follow-up (checkpoint: "safe")     │
│ Frame 3: Current state ← TOP               │
└─────────────────────────────────────────────┘
```

### State Isolation

**Critical Principle**: Once frames are popped or forked away, they are **GONE**:
- Their assumptions are discarded
- Their decisions are forgotten
- No cross-branch knowledge merging
- Continue as if they never existed

## Control Plane Commands

| Command | Function | Description |
|---------|----------|-------------|
| `/stack` | `StackMode.stack/2` | Display all frames with summaries |
| `/frame N` | `StackMode.frame/2` | Show full details of frame N |
| `/pop N` | `StackMode.pop/2` | Remove last N frames, revert state |
| `/fork N` | `StackMode.fork/2` | Branch from frame N, discard subsequent |
| `/checkpoint <name>` | `StackMode.checkpoint/2` | Mark current frame with name |
| `/goto <name>` | `StackMode.goto/2` | Restore to named checkpoint |

## API Reference

### Session Management

```elixir
# Start a new session
{:ok, pid} = StackMode.start_session("conv-123")

# Stop a session (frames lost)
:ok = StackMode.stop_session("conv-123")

# Get or create session (recommended)
{:ok, pid} = StackMode.ensure_session("conv-123")

# Check session existence
true = StackMode.session_exists?("conv-123")

# List all sessions
["conv-123", "conv-456"] = StackMode.list_sessions()
```

### Frame Operations

```elixir
# Push new frame
{:ok, frame} = StackMode.push("conv-123",
  "User asked about testing",
  "Explained ExUnit and property testing",
  assumptions: ["Using Elixir 1.17+"],
  decisions: ["Will use StreamData"]
)

# View stack (summary)
{:ok, output} = StackMode.stack("conv-123")
# "Active Stack (3 frames):\nFrame 0: ..."

# View stack (full details)
{:ok, output} = StackMode.stack("conv-123", format: :full)

# View specific frame
{:ok, details} = StackMode.frame("conv-123", 0)

# Get current top frame
{:ok, frame} = StackMode.top("conv-123")

# Get stack size
{:ok, 5} = StackMode.size("conv-123")
```

### State Control

```elixir
# Pop frames (destructive)
{:ok, new_top, message} = StackMode.pop("conv-123", 2)
# {:ok, 3, "Popped 2 frame(s). New top: Frame 3"}

# Fork from frame (destructive)
{:ok, frame_id, message} = StackMode.fork("conv-123", 1)
# {:ok, 1, "Forked from Frame 1. Subsequent frames discarded."}

# Create checkpoint
{:ok, frame_id, message} = StackMode.checkpoint("conv-123", "safe-point")
# {:ok, 5, "Checkpoint 'safe-point' saved at Frame 5"}

# List checkpoints
{:ok, checkpoints} = StackMode.checkpoints("conv-123")
# {:ok, %{"safe-point" => 5, "milestone" => 3}}

# Goto checkpoint (destructive)
{:ok, frame_id, message} = StackMode.goto("conv-123", "safe-point")
# {:ok, 5, "Restored to checkpoint 'safe-point' (Frame 5)"}
```

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                      Prismatic.StackMode                     │
│                     (High-Level Unified API)                 │
├──────────────────────────────────────────────────────────────┤
│                              │                               │
│  ┌────────────────┐    ┌─────┴──────┐    ┌────────────────┐ │
│  │   Supervisor   │────│  Registry  │────│   FrameStack   │ │
│  │ (DynamicSup)   │    │ (per-sess) │    │  (GenServer)   │ │
│  └────────────────┘    └────────────┘    └────────────────┘ │
│                                                │             │
│                                          ┌─────┴─────┐       │
│                                          │   Frame   │       │
│                                          │ (Struct)  │       │
│                                          └───────────┘       │
└──────────────────────────────────────────────────────────────┘
```

### Components

1. **Frame** (`frame.ex`) - Immutable data structure for exchanges
2. **FrameStack** (`frame_stack.ex`) - GenServer managing frame stack state
3. **Supervisor** (`supervisor.ex`) - DynamicSupervisor for per-session processes
4. **StackMode** (`stack_mode.ex`) - High-level unified API

## OTP Supervision

```elixir
# In Prismatic.Application supervision tree:
{Registry, keys: :unique, name: Prismatic.StackMode.Registry},
Prismatic.StackMode.Supervisor
```

- **Registry**: Process discovery by session_id
- **DynamicSupervisor**: Creates FrameStack per session on demand
- **Strategy**: `:one_for_one` - Independent session failure isolation

## Testing

### Test Files

- `frame_test.exs` - 55 unit tests for Frame struct
- `frame_stack_test.exs` - 51 tests for GenServer operations
- `supervisor_test.exs` - Supervisor lifecycle and telemetry tests
- `stack_mode_test.exs` - 43 integration tests for API
- `property_test.exs` - 19 property-based invariant tests
- `coverage_completion_test.exs` - Edge case coverage tests

### Running Tests

```bash
# Run all stack_mode tests
mix test apps/prismatic/test/prismatic/stack_mode/

# Run with coverage
mix test apps/prismatic/test/prismatic/stack_mode/ --cover

# Run specific test file
mix test apps/prismatic/test/prismatic/stack_mode/frame_test.exs
```

### Coverage

| Module | Coverage | Tests |
|--------|----------|-------|
| `frame.ex` | 100% | 55 unit tests |
| `frame_stack.ex` | 96.1% | 51 tests + 19 properties |
| `supervisor.ex` | 92.3% | Telemetry & lifecycle |
| `stack_mode.ex` | ~80%* | 43 integration tests |

*Coverage percentage affected by @moduledoc and @doc attribute line counting

## Telemetry Events

### Session Events

```elixir
[:prismatic, :stack_mode, :supervisor, :session_started]
[:prismatic, :stack_mode, :supervisor, :session_stopped]
```

### Frame Events

```elixir
[:prismatic, :stack_mode, :frame_stack, :frame_pushed]
[:prismatic, :stack_mode, :frame_stack, :frames_popped]
[:prismatic, :stack_mode, :frame_stack, :fork]
[:prismatic, :stack_mode, :frame_stack, :checkpoint]
[:prismatic, :stack_mode, :frame_stack, :goto]
```

## Integration

### With NO MERCY / NO DOUBTS Doctrine

- **NO MERCY**: Frame-based precision eliminates ambiguous context
- **NO DOUBTS**: Stack operations provide clear decision audit trails

### With NABLA Integration

- **Exploration Phase** → Frame accumulation
- **Execution Trigger** → Stack operations (pop/fork/goto)

## Primary Goals

- **Epistemic Clarity**: Transparent reasoning progression
- **Backtracking**: Ability to return to any previous state
- **Alternative Paths**: Explore different reasoning branches
- **Decision Auditability**: Complete trace of all decisions

## Example Workflow

```elixir
# Start conversation
{:ok, _} = StackMode.start_session("debug-session")

# Initial context
StackMode.push("debug-session",
  "User reports login failure",
  "Identified: Session token expired"
)

# Checkpoint before investigation
StackMode.checkpoint("debug-session", "pre-investigation")

# Investigation path 1
StackMode.push("debug-session",
  "Checked OAuth configuration",
  "OAuth settings valid"
)

# Dead end - go back
StackMode.goto("debug-session", "pre-investigation")

# Investigation path 2
StackMode.push("debug-session",
  "Checked session storage",
  "Found Redis connection timeout"
)

# Solution found!
StackMode.push("debug-session",
  "Fixed Redis config",
  "Login working - verified"
)

# Review conversation path
{:ok, stack} = StackMode.stack("debug-session", format: :full)
IO.puts(stack)
```

## Version History

- **v1.0.0** (2026-01-23): Initial implementation
  - All 6 control plane commands
  - 179 tests (160 unit + 19 property)
  - Full OTP supervision tree integration
  - Telemetry instrumentation

## See Also

- [CLAUDE.md - Stack-Based Conversation Mode Section](../../../../CLAUDE.md#-stack-based-conversation-mode)
- [Agent Registry](.claude/AGENT_REGISTRY.md)
- [NO MERCY / NO DOUBTS Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
