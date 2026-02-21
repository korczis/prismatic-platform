+++
title = "GenStatem"
weight = 38
[extra]
category = "technology"
description = "OTP state machine behaviour for modeling complex stateful protocols"
related_terms = ["genserver", "otp", "behaviour", "supervision-tree", "beam", "message-passing"]
+++

## Definition and Overview

GenStatem (`:gen_statem`) is an OTP behaviour for building finite state machines (FSMs) and event-driven state processes on the BEAM virtual machine. While [GenServer](@/glossary/genserver.md) manages arbitrary state through a uniform callback interface, GenStatem enforces explicit state transitions with dedicated callback functions per state, making complex protocols, handshakes, multi-phase workflows, and connection management type-safe and auditable. Every state transition is explicit, documented, and verifiable -- there are no hidden state changes or implicit transitions.

GenStatem was introduced in Erlang/OTP 19 as a replacement for the older `gen_fsm` behaviour, which it supersedes with a more powerful and flexible API. The key improvement over `gen_fsm` is the introduction of two callback modes (`:state_functions` and `:handle_event_function`) and state-enter callbacks, which execute automatically when transitioning into a state. These features address common shortcomings of ad hoc state machine implementations: forgotten state transitions, missing cleanup on state exit, and the difficulty of reasoning about valid state sequences.

The fundamental design principle of GenStatem is that state machines should make illegal states unrepresentable. By defining explicit callback functions for each state, the compiler and [Dialyzer](@/glossary/dialyzer.md) can verify that all states have handlers and that transitions follow the declared patterns. This is a significant improvement over tracking state in a GenServer's state map, where nothing prevents an invalid state value from being set.

## Technical Deep Dive

### Callback Modes

GenStatem supports two callback modes that determine how state handlers are organized:

| Mode | Handler Organization | Use Case |
|------|---------------------|----------|
| `:state_functions` | One function per state (`def idle/3`, `def active/3`) | Clearly defined states, separate logic per state |
| `:handle_event_function` | Single function with state pattern matching | Dynamic states, state data as state names |

In `:state_functions` mode, each state is a separate Elixir function:

```elixir
defmodule ConnectionFSM do
  @behaviour :gen_statem

  # State: :disconnected
  def disconnected(:cast, :connect, data) do
    {:next_state, :connecting, %{data | attempts: data.attempts + 1}}
  end

  # State: :connecting
  def connecting(:cast, {:connected, socket}, data) do
    {:next_state, :connected, %{data | socket: socket}}
  end

  def connecting(:cast, :timeout, data) do
    {:next_state, :disconnected, %{data | last_error: :timeout}}
  end

  # State: :connected
  def connected(:cast, :disconnect, data) do
    {:next_state, :disconnecting, data}
  end
end
```

In `:handle_event_function` mode, a single function handles all state-event combinations:

```elixir
defmodule DynamicFSM do
  @behaviour :gen_statem

  def handle_event(:cast, :connect, :disconnected, data) do
    {:next_state, :connecting, data}
  end

  def handle_event(:cast, {:connected, socket}, :connecting, data) do
    {:next_state, :connected, %{data | socket: socket}}
  end
end
```

### State-Enter Callbacks

State-enter callbacks execute automatically when a state is entered, regardless of which transition led to it. This eliminates duplicated initialization logic:

```elixir
defmodule ProtocolFSM do
  @behaviour :gen_statem

  @impl :gen_statem
  def callback_mode, do: [:state_functions, :state_enter]

  # State-enter callback for :idle state
  def idle(:enter, _old_state, data) do
    # Cleanup and resource release on entering idle
    actions = [{:state_timeout, 30_000, :session_timeout}]
    {:keep_state, %{data | active_since: nil}, actions}
  end

  # Normal event handler for :idle state
  def idle(:cast, {:request, payload}, data) do
    {:next_state, :processing, %{data | payload: payload}}
  end

  def idle(:state_timeout, :session_timeout, data) do
    {:next_state, :terminated, data}
  end

  # State-enter callback for :processing state
  def processing(:enter, _old_state, data) do
    actions = [{:state_timeout, 5_000, :processing_timeout}]
    {:keep_state, %{data | active_since: DateTime.utc_now()}, actions}
  end

  def processing(:cast, {:result, result}, data) do
    {:next_state, :idle, %{data | last_result: result}}
  end

  def processing(:state_timeout, :processing_timeout, data) do
    {:next_state, :error, %{data | last_error: :timeout}}
  end
end
```

### Timeout Types

GenStatem provides three distinct timeout mechanisms, each serving different purposes:

| Timeout Type | Scope | Cancelled By | Use Case |
|-------------|-------|-------------|----------|
| **Event timeout** | Any event cancels | Any incoming event | Inactivity detection |
| **State timeout** | State change cancels | Entering a different state | Per-state deadlines |
| **Generic timeout** | Explicit cancel only | `{:timeout, name}` action | Named timers, retries |

```elixir
# Event timeout: resets on any event
{:keep_state, data, [{:timeout, 5_000, :inactivity}]}

# State timeout: cancelled by state change
{:keep_state, data, [{:state_timeout, 10_000, :deadline}]}

# Generic timeout: persists across events and states
{:keep_state, data, [{{:timeout, :retry}, 3_000, :retry_attempt}]}
```

### Transition Actions

State transitions can include actions that execute atomically with the transition:

```elixir
# Reply to a caller, set a timeout, and postpone an event
{:next_state, :new_state, new_data, [
  {:reply, from, :ok},
  {:state_timeout, 5_000, :deadline},
  :postpone,
  {:next_event, :internal, :initialize}
]}
```

| Action | Purpose |
|--------|---------|
| `{:reply, from, reply}` | Reply to a `call` caller |
| `{:state_timeout, ms, event}` | Set state-scoped timeout |
| `{:timeout, ms, event}` | Set event timeout |
| `{{:timeout, name}, ms, event}` | Set named generic timeout |
| `:postpone` | Re-queue current event for the new state |
| `{:next_event, type, event}` | Generate an internal event |
| `:hibernate` | Hibernate process to reduce memory |

## Architecture and Implementation

### State Machine Visualization

A well-designed GenStatem should have a clear state transition diagram:

```
                    connect
    ┌──────────┐ ──────────> ┌──────────────┐
    │DISCONNECTED│            │  CONNECTING   │
    │            │ <────────  │              │
    └──────────┘   timeout   └──────────────┘
         ^                         |
         |                         | connected
         | disconnect              v
         |                   ┌──────────────┐
         └────────────────── │  CONNECTED   │
                             │              │
                             └──────────────┘
                                   |
                                   | error
                                   v
                             ┌──────────────┐
                             │    ERROR     │
                             │              │
                             └──────────────┘
```

### EASM Scanner State Machine

```elixir
defmodule PrismaticPerimeter.Scanner.FSM do
  @moduledoc """
  State machine for EASM asset scanning lifecycle.
  Models the multi-phase discovery process with explicit state transitions.
  """
  @behaviour :gen_statem

  defstruct [:domain, :findings, :phase, :started_at, errors: []]

  @impl :gen_statem
  def callback_mode, do: [:state_functions, :state_enter]

  def start_link(domain) do
    :gen_statem.start_link(__MODULE__, domain, [])
  end

  @impl :gen_statem
  def init(domain) do
    data = %__MODULE__{domain: domain, findings: [], started_at: DateTime.utc_now()}
    {:ok, :initializing, data}
  end

  # Initializing state
  def initializing(:enter, _old, data) do
    actions = [{:state_timeout, 30_000, :init_timeout}]
    {:keep_state, data, actions}
  end

  def initializing(:cast, :start, data) do
    {:next_state, :dns_enumeration, data}
  end

  # DNS enumeration state
  def dns_enumeration(:enter, _old, data) do
    actions = [
      {:state_timeout, 60_000, :dns_timeout},
      {:next_event, :internal, :run_dns}
    ]
    {:keep_state, data, actions}
  end

  def dns_enumeration(:internal, :run_dns, data) do
    case PrismaticPerimeter.DNS.enumerate(data.domain) do
      {:ok, records} ->
        new_data = %{data | findings: data.findings ++ records}
        {:next_state, :certificate_scan, new_data}
      {:error, reason} ->
        new_data = %{data | errors: [{:dns, reason} | data.errors]}
        {:next_state, :certificate_scan, new_data}
    end
  end

  # Certificate scanning state
  def certificate_scan(:enter, _old, data) do
    actions = [
      {:state_timeout, 60_000, :cert_timeout},
      {:next_event, :internal, :run_cert_scan}
    ]
    {:keep_state, data, actions}
  end

  def certificate_scan(:internal, :run_cert_scan, data) do
    case PrismaticPerimeter.CertTransparency.scan(data.domain) do
      {:ok, certs} ->
        new_data = %{data | findings: data.findings ++ certs}
        {:next_state, :service_fingerprint, new_data}
      {:error, reason} ->
        new_data = %{data | errors: [{:cert, reason} | data.errors]}
        {:next_state, :service_fingerprint, new_data}
    end
  end

  # Service fingerprinting state
  def service_fingerprint(:enter, _old, data) do
    actions = [
      {:state_timeout, 120_000, :fingerprint_timeout},
      {:next_event, :internal, :run_fingerprint}
    ]
    {:keep_state, data, actions}
  end

  def service_fingerprint(:internal, :run_fingerprint, data) do
    case PrismaticPerimeter.ServiceScanner.fingerprint(data.findings) do
      {:ok, enriched} ->
        {:next_state, :complete, %{data | findings: enriched}}
      {:error, reason} ->
        new_data = %{data | errors: [{:fingerprint, reason} | data.errors]}
        {:next_state, :complete, new_data}
    end
  end

  # Complete state
  def complete(:enter, _old, data) do
    duration = DateTime.diff(DateTime.utc_now(), data.started_at, :second)
    :telemetry.execute([:perimeter, :scan, :complete], %{
      duration_seconds: duration,
      finding_count: length(data.findings),
      error_count: length(data.errors)
    }, %{domain: data.domain})
    {:keep_state, data}
  end
end
```

## Usage in Prismatic Platform

Within the Prismatic Platform, GenStatem models complex multi-phase workflows where explicit state transitions are critical for correctness and auditability.

### Application Areas

| Component | State Machine Purpose | States |
|-----------|----------------------|--------|
| **EASM Scanner** | Asset discovery lifecycle | initializing, dns_enum, cert_scan, fingerprint, complete |
| **Compliance Assessment** | Multi-phase compliance evaluation | setup, collecting, analyzing, reporting, complete |
| **Agent Lifecycle** | Agent startup, operation, shutdown | initializing, ready, active, pausing, stopped |
| **Connection Pool** | Database connection management | disconnected, connecting, connected, draining |

### OTP-First Mandate

The platform's OTP-first mandate favors GenStatem over ad hoc state tracking in GenServer whenever a process has well-defined states and transitions. The decision criteria are:

| Criteria | Use GenServer | Use GenStatem |
|----------|--------------|---------------|
| Number of distinct states | 1-2 | 3+ |
| State-dependent behavior | Minimal | Significant |
| State transition validation | Not critical | Critical |
| Timeout per state | Not needed | Needed |
| Auditability requirement | Low | High |

## Best Practices

**Use `:state_functions` mode for clarity.** When states are well-defined and finite, separate functions per state produce the most readable and maintainable code. Each function handles exactly the events valid in that state, and unhandled events produce clear function clause errors.

**Leverage state-enter callbacks for initialization and cleanup.** State-enter callbacks eliminate duplicated setup code that would otherwise appear in every transition leading to a state. They ensure consistent initialization regardless of the transition path.

**Define state transition diagrams before coding.** Drawing the state diagram forces explicit thinking about all valid transitions and helps identify missing error handling paths. The diagram serves as documentation and can be validated against the code.

**Use state timeouts for deadlines.** State timeouts automatically cancel when leaving the state, preventing stale timeout events from arriving in the wrong state. This is safer and simpler than manual timer management.

**Log all state transitions.** State machine debugging requires understanding the sequence of transitions. Emit telemetry events on every transition for observability.

## Common Pitfalls

**Forgetting to handle all events in all states.** An unhandled event in a state causes the process to crash. For events that should be ignored in certain states, add explicit handlers that return `{:keep_state_and_data, []}`.

**Complex state data masking state machine logic.** If the state machine's complexity comes from data processing rather than state transitions, GenStatem adds unnecessary ceremony. Use GenServer for data-processing-heavy workflows and GenStatem for protocol-heavy workflows.

**Missing postpone for out-of-order events.** When events arrive in a state that cannot handle them yet, use `:postpone` to re-queue them for the next state rather than dropping them or implementing complex buffering.

**Using GenStatem when GenServer suffices.** GenStatem adds complexity over GenServer. If a process has two states (running/stopped) with no complex transitions, GenServer with a boolean flag is simpler and sufficient.

**Infinite state timeout chains.** Setting a state timeout that transitions to a state with another timeout can create infinite loops. Ensure timeout chains have a terminal state.

## Related Concepts

- [GenServer](@/glossary/genserver.md) -- Simpler stateful process behaviour for non-FSM use cases
- [OTP](@/glossary/otp.md) -- Framework providing GenStatem and other standard behaviours
- [Behaviour](@/glossary/behaviour.md) -- Callback mechanism that GenStatem implements
- [Supervision Tree](@/glossary/supervision-tree.md) -- Process monitoring ensuring state machine fault tolerance
- [BEAM](@/glossary/beam.md) -- Virtual machine executing GenStatem processes
- [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) -- EASM scanning using GenStatem for multi-phase workflows
- [Dialyzer](@/glossary/dialyzer.md) -- Type analysis verifying state machine callback contracts

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Applications using GenStatem for protocol modeling

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)