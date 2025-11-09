# ARCHITEKTURA.md - Prismatic Platform LLM Runtime Architecture

**Version**: 1.0 (P0 Stabilization - October 2025)
**Status**: Production-Ready
**Architecture Pattern**: Unified Adapter with Deterministic Replay

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Architecture Overview](#architecture-overview)
3. [Component Interaction Sequences](#component-interaction-sequences)
4. [Constraints and Invariants](#constraints-and-invariants)
5. [Anti-Patterns (Forbidden Practices)](#anti-patterns-forbidden-practices)
6. [Data Flow Diagrams](#data-flow-diagrams)
7. [Testing Strategy](#testing-strategy)
8. [Deployment Considerations](#deployment-considerations)
9. [Monitoring and Observability](#monitoring-and-observability)
10. [Troubleshooting Guide](#troubleshooting-guide)

---

## Executive Summary

The Prismatic Platform LLM Runtime implements a **unified adapter pattern** to provide:

✅ **Deterministic replay** - Record and replay LLM interactions from JSON snapshots
✅ **Centralized logging** - All LLM calls logged to Blackboard for auditability
✅ **Real-time UI updates** - Phoenix PubSub broadcasts for live dashboard
✅ **Circuit breaker protection** - Automatic failure threshold detection
✅ **Provider abstraction** - Swap LLM providers without code changes
✅ **Session management** - Track conversation history and context

### Key Design Principles

1. **Single Responsibility**: RuntimeAdapter is the ONLY entry point for LLM calls
2. **Separation of Concerns**: UI, business logic, and provider are decoupled
3. **Fail-Safe Defaults**: Circuit breaker prevents cascading failures
4. **Explicit Over Implicit**: All LLM interactions must declare provider and session
5. **Determinism**: Event replay produces identical results

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                         ARCHITECTURE LAYERS                         │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                    UI LAYER (LiveView)                      │  │
│  │  - ChatLive                                                 │  │
│  │  - FlowDesignerLive                                         │  │
│  │  - ReplayTimelineLive                                       │  │
│  └────────────────────────────────────────────────────────────┘  │
│                            ▲                                        │
│                            │ PubSub                                 │
│                            │ Events                                 │
│                            ▼                                        │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │              ORCHESTRATION LAYER                            │  │
│  │  ┌───────────────────────────────────────────────────┐     │  │
│  │  │        Prismatic.LLM.RuntimeAdapter               │     │  │
│  │  │  ┌─────────────────────────────────────────┐     │     │  │
│  │  │  │  • send_request/1                       │     │     │  │
│  │  │  │  • stream_request/1                     │     │     │  │
│  │  │  │  • handle_response/1                    │     │     │  │
│  │  │  │  • broadcast_session_update/2           │     │     │  │
│  │  │  └─────────────────────────────────────────┘     │     │  │
│  │  │                                                   │     │  │
│  │  │  Session Management │ Circuit Breaker │ Telemetry│     │  │
│  │  └───────────────────────────────────────────────────┘     │  │
│  └────────────────────────────────────────────────────────────┘  │
│                            │                                        │
│                            │ Standardized                           │
│                            │ Interface                              │
│                            ▼                                        │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │              PROVIDER LAYER (Adapters)                      │  │
│  │  - Ollama Client                                            │  │
│  │  - OpenAI Client                                            │  │
│  │  - Anthropic Client                                         │  │
│  │  - LMStudio Client                                          │  │
│  └────────────────────────────────────────────────────────────┘  │
│                            │                                        │
│                            │ HTTP/gRPC                              │
│                            ▼                                        │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │              PERSISTENCE LAYER                              │  │
│  │  - KnowledgeSaver (JSON snapshots)                          │  │
│  │  - Blackboard (event log)                                   │  │
│  │  - ETS (session state)                                      │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Component Interaction Sequences

### Sequence 1: Normal Request Flow

```
User → ChatLive → RuntimeAdapter → Provider → Blackboard → PubSub → UI
```

**Detailed Steps**:

```mermaid
sequenceDiagram
    participant User
    participant ChatLive
    participant RuntimeAdapter
    participant Provider
    participant Blackboard
    participant KnowledgeSaver
    participant PubSub
    participant UI

    User->>ChatLive: Send message "Hello"
    ChatLive->>RuntimeAdapter: send_request(provider: :ollama, prompt: "Hello", session_id: "abc123")

    Note over RuntimeAdapter: 1. Validate parameters<br/>2. Check circuit breaker<br/>3. Create/update session

    RuntimeAdapter->>Blackboard: post_frame(type: :request, payload: {prompt, session_id, ts})
    RuntimeAdapter->>KnowledgeSaver: record_event(session_id, :user_message, data)

    RuntimeAdapter->>Provider: chat(prompt, context, opts)
    Provider-->>RuntimeAdapter: {:ok, response}

    RuntimeAdapter->>Blackboard: post_frame(type: :response, payload: {response, duration_ms})
    RuntimeAdapter->>KnowledgeSaver: record_event(session_id, :llm_response, data)

    RuntimeAdapter->>PubSub: broadcast("chat:abc123", {:runtime_response, data})
    PubSub-->>ChatLive: {:runtime_response, "abc123", response}

    ChatLive-->>UI: Update chat interface
    UI-->>User: Display response
```

### Sequence 2: Error Handling Flow

```mermaid
sequenceDiagram
    participant ChatLive
    participant RuntimeAdapter
    participant Provider
    participant CircuitBreaker
    participant PubSub

    ChatLive->>RuntimeAdapter: send_request(...)
    RuntimeAdapter->>CircuitBreaker: check_status()
    CircuitBreaker-->>RuntimeAdapter: :closed (healthy)

    RuntimeAdapter->>Provider: chat(...)
    Provider-->>RuntimeAdapter: {:error, :timeout}

    RuntimeAdapter->>CircuitBreaker: record_failure()
    CircuitBreaker->>CircuitBreaker: failures++

    alt Failures >= Threshold
        CircuitBreaker->>CircuitBreaker: open_circuit()
        RuntimeAdapter-->>ChatLive: {:error, :circuit_open}
    else Failures < Threshold
        RuntimeAdapter-->>ChatLive: {:error, :timeout}
    end

    RuntimeAdapter->>PubSub: broadcast("chat:abc123", {:error, reason})
    PubSub-->>ChatLive: Display error to user
```

### Sequence 3: Deterministic Replay Flow

```mermaid
sequenceDiagram
    participant User
    participant ReplayTimelineLive
    participant KnowledgeLoader
    participant RuntimeAdapter
    participant PubSub

    User->>ReplayTimelineLive: Load session "abc123"
    ReplayTimelineLive->>KnowledgeLoader: load_session("abc123")
    KnowledgeLoader-->>ReplayTimelineLive: {:ok, events, snapshots}

    loop For each event
        ReplayTimelineLive->>RuntimeAdapter: replay_event(event)
        RuntimeAdapter->>RuntimeAdapter: reconstruct_state(event)
        RuntimeAdapter->>PubSub: broadcast_replay_update(event)
        PubSub-->>ReplayTimelineLive: Update timeline UI
    end

    ReplayTimelineLive-->>User: Show complete replay
```

---

## Constraints and Invariants

### Hard Constraints (MUST be enforced)

#### C1: Single Entry Point
**Constraint**: All LLM calls MUST go through `RuntimeAdapter.send_request/1` or `RuntimeAdapter.stream_request/1`.

**Enforcement**:
- Custom Credo check: `Prismatic.LLM.Credo.Check.LLMAdapterEnforcement`
- CI/CD pipeline blocks on violations
- Pre-commit hook rejects direct provider calls

**Rationale**: Ensures centralized logging, session management, and deterministic replay.

#### C2: Session ID Required
**Constraint**: Every LLM request MUST include a valid `session_id`.

**Enforcement**:
```elixir
def send_request(opts) do
  case Keyword.get(opts, :session_id) do
    nil -> {:error, :session_id_required}
    "" -> {:error, :session_id_required}
    session_id when is_binary(session_id) -> process_request(opts)
  end
end
```

**Rationale**: Session ID links requests to conversation history and enables context tracking.

#### C3: Prompt Not Empty
**Constraint**: `prompt` parameter MUST be non-empty string.

**Enforcement**:
```elixir
def send_request(opts) do
  case Keyword.get(opts, :prompt) do
    nil -> {:error, :prompt_required}
    "" -> {:error, :prompt_required}
    prompt when is_binary(prompt) -> process_request(opts)
  end
end
```

#### C4: Provider Validation
**Constraint**: `provider` MUST be one of: `:ollama`, `:openai`, `:anthropic`, `:lmstudio`

**Enforcement**:
```elixir
@valid_providers [:ollama, :openai, :anthropic, :lmstudio]

def send_request(opts) do
  provider = Keyword.get(opts, :provider, :ollama)

  unless provider in @valid_providers do
    {:error, :invalid_provider}
  end
end
```

#### C5: Event Ordering
**Constraint**: Events MUST be stored in chronological order in `events.jsonl`.

**Enforcement**:
- Sequential file writes with `:append` mode
- Monotonically increasing sequence numbers
- Property tests verify ordering

**Rationale**: Deterministic replay requires correct event ordering.

#### C6: Versioned JSON Format
**Constraint**: All sessions MUST include `version: "1.0"` in metadata.

**Enforcement**:
```elixir
defp prepare_session_metadata(input_metadata, session_id) do
  metadata = %{
    session_id: session_id,
    version: "1.0",  # REQUIRED
    started_at: DateTime.utc_now(),
    # ...
  }
end
```

**Rationale**: Enables backward-compatible schema migrations.

### Soft Constraints (SHOULD be followed)

#### C7: Response Time SLA
**Constraint**: LLM requests SHOULD complete within 30 seconds.

**Monitoring**: Telemetry events track duration.

#### C8: Circuit Breaker Threshold
**Constraint**: Circuit opens after 3 consecutive failures.

**Configuration**: Adjustable via RuntimeAdapter startup options.

#### C9: Snapshot Interval
**Constraint**: Create snapshot every 25 events.

**Configuration**: Adjustable in KnowledgeSaver config.

---

## Anti-Patterns (Forbidden Practices)

### ❌ Anti-Pattern 1: Direct Provider Calls

**DON'T**:
```elixir
# ❌ FORBIDDEN: Bypasses RuntimeAdapter
defmodule MyController do
  def handle_request do
    Prismatic.LLM.Client.Ollama.chat("Hello", %{}, [])
  end
end
```

**DO**:
```elixir
# ✅ CORRECT: Use RuntimeAdapter
defmodule MyController do
  def handle_request do
    RuntimeAdapter.send_request(
      provider: :ollama,
      prompt: "Hello",
      session_id: "session_123"
    )
  end
end
```

**Why This Matters**:
- Direct calls bypass Blackboard logging (no audit trail)
- No session management (lost context)
- No circuit breaker protection (cascading failures)
- No UI broadcasting (stale dashboards)
- Cannot replay (non-deterministic)

---

### ❌ Anti-Pattern 2: Missing Session ID

**DON'T**:
```elixir
# ❌ FORBIDDEN: No session_id
RuntimeAdapter.send_request(
  provider: :ollama,
  prompt: "Hello"
)
# Returns: {:error, :session_id_required}
```

**DO**:
```elixir
# ✅ CORRECT: Always include session_id
RuntimeAdapter.send_request(
  provider: :ollama,
  prompt: "Hello",
  session_id: generate_session_id()
)
```

---

### ❌ Anti-Pattern 3: Ignoring Errors

**DON'T**:
```elixir
# ❌ FORBIDDEN: Ignoring error tuple
RuntimeAdapter.send_request(opts)
# Continues execution even if request fails
```

**DO**:
```elixir
# ✅ CORRECT: Pattern match on result
case RuntimeAdapter.send_request(opts) do
  {:ok, response} ->
    # Handle success
    process_response(response)

  {:error, :circuit_open} ->
    # Circuit breaker is open
    Logger.error("LLM provider circuit open")
    {:error, :service_unavailable}

  {:error, reason} ->
    # Other errors
    Logger.error("LLM request failed", reason: reason)
    {:error, reason}
end
```

---

### ❌ Anti-Pattern 4: Manual ETS Table Management

**DON'T**:
```elixir
# ❌ FORBIDDEN: Direct ETS manipulation
:ets.insert(:runtime_adapter_sessions, {session_id, data})
```

**DO**:
```elixir
# ✅ CORRECT: Use RuntimeAdapter API
RuntimeAdapter.get_session(session_id)
RuntimeAdapter.list_sessions(filter_opts)
```

**Why**: RuntimeAdapter manages ETS table lifecycle and data structure internally.

---

### ❌ Anti-Pattern 5: Blocking on Long Requests

**DON'T**:
```elixir
# ❌ FORBIDDEN: Blocking LiveView process
def handle_event("send_message", %{"prompt" => prompt}, socket) do
  # This blocks the LiveView process for 30+ seconds
  {:ok, response} = RuntimeAdapter.send_request(...)
  {:noreply, assign(socket, :response, response)}
end
```

**DO**:
```elixir
# ✅ CORRECT: Subscribe to PubSub, let response arrive async
def handle_event("send_message", %{"prompt" => prompt}, socket) do
  session_id = socket.assigns.session_id

  # Subscribe to session updates
  RuntimeAdapter.subscribe_session(session_id)

  # Send request asynchronously
  Task.start(fn ->
    RuntimeAdapter.send_request(
      provider: :ollama,
      prompt: prompt,
      session_id: session_id
    )
  end)

  {:noreply, socket}
end

def handle_info({:runtime_response, session_id, response}, socket) do
  {:noreply, assign(socket, :response, response)}
end
```

---

### ❌ Anti-Pattern 6: Not Using Circuit Breaker Status

**DON'T**:
```elixir
# ❌ FORBIDDEN: Retry without checking circuit breaker
def retry_request(opts, attempts \\ 5) do
  case RuntimeAdapter.send_request(opts) do
    {:error, _} when attempts > 0 ->
      Process.sleep(1000)
      retry_request(opts, attempts - 1)  # May hit circuit breaker

    result -> result
  end
end
```

**DO**:
```elixir
# ✅ CORRECT: Check circuit breaker before retry
def retry_request(opts, attempts \\ 5) do
  stats = RuntimeAdapter.get_stats()

  case stats.circuit_breaker.status do
    :open ->
      # Circuit breaker open, don't retry
      {:error, :circuit_open}

    _ ->
      case RuntimeAdapter.send_request(opts) do
        {:error, _} when attempts > 0 ->
          Process.sleep(1000)
          retry_request(opts, attempts - 1)

        result -> result
      end
  end
end
```

---

## Data Flow Diagrams

### Request Data Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                        REQUEST FLOW                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  User Input                                                     │
│      │                                                          │
│      ▼                                                          │
│  ┌─────────────┐                                               │
│  │  ChatLive   │                                               │
│  └──────┬──────┘                                               │
│         │                                                       │
│         │ send_request(provider, prompt, session_id)           │
│         ▼                                                       │
│  ┌──────────────────────────────────────────┐                 │
│  │      RuntimeAdapter.send_request/1        │                 │
│  │  ┌────────────────────────────────────┐  │                 │
│  │  │ 1. Validate params                 │  │                 │
│  │  │ 2. Check circuit breaker           │  │                 │
│  │  │ 3. Get/create session              │  │                 │
│  │  │ 4. Build context from history      │  │                 │
│  │  └────────────────────────────────────┘  │                 │
│  └──────┬───────────────────────────────────┘                 │
│         │                                                       │
│         ├─────────────────────────────────┐                   │
│         │                                  │                   │
│         ▼                                  ▼                   │
│  ┌──────────────┐                  ┌──────────────┐           │
│  │  Blackboard  │                  │ Knowledge    │           │
│  │  post_frame  │                  │ Saver        │           │
│  │  (request)   │                  │ record_event │           │
│  └──────────────┘                  └──────────────┘           │
│         │                                                       │
│         ▼                                                       │
│  ┌──────────────────────────────────────────┐                 │
│  │      LLM Provider (Ollama/OpenAI/etc)    │                 │
│  └──────┬───────────────────────────────────┘                 │
│         │                                                       │
│         │ {:ok, response}                                      │
│         ▼                                                       │
│  ┌──────────────────────────────────────────┐                 │
│  │    RuntimeAdapter.handle_response/1      │                 │
│  │  ┌────────────────────────────────────┐  │                 │
│  │  │ 1. Update session stats            │  │                 │
│  │  │ 2. Reset circuit breaker           │  │                 │
│  │  │ 3. Emit telemetry                  │  │                 │
│  │  └────────────────────────────────────┘  │                 │
│  └──────┬───────────────────────────────────┘                 │
│         │                                                       │
│         ├───────────────────────────────────┐                 │
│         │                                    │                 │
│         ▼                                    ▼                 │
│  ┌──────────────┐                    ┌──────────────┐        │
│  │  Blackboard  │                    │ PubSub       │        │
│  │  post_frame  │                    │ broadcast    │        │
│  │  (response)  │                    │ "chat:123"   │        │
│  └──────────────┘                    └──────┬───────┘        │
│                                              │                 │
│                                              ▼                 │
│                                       ┌─────────────┐         │
│                                       │  ChatLive   │         │
│                                       │  handle_info│         │
│                                       └──────┬──────┘         │
│                                              │                 │
│                                              ▼                 │
│                                          UI Update             │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Testing Strategy

### Unit Tests
- `RuntimeAdapter` API functions (`send_request`, `stream_request`, etc.)
- Session management (create, update, get, list)
- Circuit breaker logic (open/close/half-open states)
- Parameter validation

### Integration Tests
- Full request flow (User → RuntimeAdapter → Provider → UI)
- PubSub broadcasting
- Blackboard logging integration
- KnowledgeSaver event recording

### Property Tests (GenerEx/StreamData)
- **Idempotency**: Same input → same output
- **Event Ordering**: Chronological storage preserved
- **TTL**: Session expiration works correctly
- **Deterministic Replay**: Events reproduce exact state

### E2E Tests
- Complete chat interaction with real provider
- Error handling and recovery
- Circuit breaker triggers correctly
- Replay from JSON snapshots

---

## Deployment Considerations

### Environment Variables

```bash
# Required
DATABASE_URL=postgres://...
SECRET_KEY_BASE=...

# LLM Providers
OLLAMA_BASE_URL=http://localhost:11434
OPENAI_API_KEY=sk-...
ANTHROPIC_API_KEY=sk-ant-...

# Optional
CIRCUIT_BREAKER_THRESHOLD=3
CIRCUIT_BREAKER_TIMEOUT=300000  # 5 minutes
SNAPSHOT_INTERVAL=25
```

### Production Checklist

- [ ] Zero compilation warnings (`mix compile --warnings-as-errors`)
- [ ] All Credo checks pass (`mix credo --strict`)
- [ ] Property tests pass (`mix test apps/prismatic/test/**/*property_test.exs`)
- [ ] Circuit breaker configured
- [ ] Blackboard enabled
- [ ] Telemetry dashboards set up
- [ ] Error alerting configured

---

## Monitoring and Observability

### Key Metrics

```elixir
# Request metrics
[:prismatic, :runtime_adapter, :request, :start]
[:prismatic, :runtime_adapter, :request, :stop]
[:prismatic, :runtime_adapter, :request, :exception]

# Session metrics
[:prismatic, :runtime_adapter, :session, :created]
[:prismatic, :runtime_adapter, :session, :updated]

# Circuit breaker metrics
[:prismatic, :runtime_adapter, :circuit_breaker, :opened]
[:prismatic, :runtime_adapter, :circuit_breaker, :closed]
```

### Dashboards

**Health Dashboard**: `/dashboard`
- Request count per provider
- Average response time
- Circuit breaker status
- Error rate by provider

**Session Dashboard**: `/sessions`
- Active sessions
- Request count per session
- Provider distribution

**Replay Dashboard**: `/replay`
- Session timeline
- Event visualization
- Snapshot browser

---

## Troubleshooting Guide

### Problem: "Session not found" error

**Symptom**: `{:error, :session_not_found}` when calling `RuntimeAdapter.send_request/1`

**Cause**: ETS table `:runtime_adapter_sessions` doesn't exist or session was deleted.

**Fix**:
```elixir
# Verify ETS table exists
:ets.whereis(:runtime_adapter_sessions)

# If :undefined, restart RuntimeAdapter
GenServer.stop(Prismatic.LLM.RuntimeAdapter)
Prismatic.LLM.RuntimeAdapter.start_link([])
```

---

### Problem: Circuit breaker stuck open

**Symptom**: All requests return `{:error, :circuit_open}`

**Cause**: Failure threshold reached and timeout not expired.

**Fix**:
```elixir
# Check circuit breaker status
stats = RuntimeAdapter.get_stats()
stats.circuit_breaker.status  # :open

# Wait for timeout or manually reset (dev only)
# In production, circuit breaker will auto-recover
```

---

### Problem: PubSub messages not received

**Symptom**: UI doesn't update after LLM response.

**Cause**: Not subscribed to PubSub topic.

**Fix**:
```elixir
# In LiveView mount
def mount(_params, session, socket) do
  session_id = session["session_id"]

  # Subscribe to session updates
  RuntimeAdapter.subscribe_session(session_id)

  {:ok, assign(socket, :session_id, session_id)}
end
```

---

## Appendix A: Configuration Reference

```elixir
# apps/prismatic/config/config.exs
config :prismatic, Prismatic.LLM.RuntimeAdapter,
  # Circuit breaker settings
  circuit_breaker: %{
    failure_threshold: 3,
    recovery_timeout: :timer.minutes(5)
  },

  # Feature toggles
  blackboard_enabled: true,
  ui_broadcast_enabled: true,
  mcp_enabled: false,

  # Session settings
  session_timeout: :timer.hours(24),
  max_sessions: 10_000,

  # Provider settings
  default_provider: :ollama,
  provider_timeout: :timer.seconds(30)
```

---

## Appendix B: API Quick Reference

```elixir
# Send request
RuntimeAdapter.send_request(
  provider: :ollama,
  prompt: "Hello",
  session_id: "abc123",
  context: %{},
  options: []
)

# Stream request
RuntimeAdapter.stream_request(
  provider: :ollama,
  prompt: "Write a story",
  session_id: "abc123"
)

# Session management
RuntimeAdapter.get_session(session_id)
RuntimeAdapter.list_sessions(limit: 10, provider: :ollama)

# Monitoring
RuntimeAdapter.health_check()
RuntimeAdapter.get_stats()

# PubSub
RuntimeAdapter.subscribe_session(session_id)
RuntimeAdapter.unsubscribe_session(session_id)
```

---

**Document Version**: 1.0
**Last Updated**: October 31, 2025
**Authors**: Claude (Anthropic AI) + P0 Stabilization Team
**Status**: ✅ Production-Ready
