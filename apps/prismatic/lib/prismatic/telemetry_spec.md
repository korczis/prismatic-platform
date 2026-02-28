# Prismatic Platform Telemetry Specification v1.0

**Version**: 1.0.0
**Last Updated**: 2025-11-12
**Status**: Production
**Authority**: RC1 Siege Phase 1 - Shared Contracts & Telemetry

---

## Overview

This document defines standardized telemetry event naming conventions, measurement types, and metadata schemas for the Prismatic Platform. All new telemetry emissions MUST conform to this specification.

## Telemetry Event Structure

All telemetry events follow this structure:

```elixir
:telemetry.execute(
  event_name,      # List of atoms: [:app, :domain, :component, :action]
  measurements,    # Map of numeric measurements: %{count: 1, duration: 1250}
  metadata         # Map of contextual data: %{user_id: "123", operation: "query"}
)
```

## Event Naming Convention

### Standard Format

```
[:prismatic, :domain, :component, :lifecycle | :operation]
```

### Event Name Components

1. **Application Namespace** (required): Always `:prismatic`
2. **Domain** (required): Major functional area (e.g., `:events`, `:ir`, `:blackboard`, `:llm`)
3. **Component** (required): Specific module or subsystem (e.g., `:enveloped_event`, `:packet`, `:frame`)
4. **Action** (required): Lifecycle or operation (e.g., `:created`, `:updated`, `:deleted`, `:executed`)

### Valid Actions

#### Lifecycle Events
- `:created` - Entity/resource created
- `:updated` - Entity/resource updated
- `:deleted` - Entity/resource deleted
- `:started` - Process/operation started
- `:stopped` - Process/operation stopped
- `:completed` - Operation completed successfully
- `:failed` - Operation failed

#### Operation Events
- `:executed` - Command/operation executed
- `:queried` - Data queried
- `:validated` - Validation performed
- `:cached` - Data cached
- `:expired` - Resource expired (TTL)
- `:retried` - Operation retried

## Domain-Specific Event Schemas

### 1. Events Domain (`:events`)

**Component**: `:enveloped_event`

#### Created Event
```elixir
:telemetry.execute(
  [:prismatic, :events, :enveloped_event, :created],
  %{count: 1},
  %{
    event_type: :user_registered,
    has_metadata: true,
    correlation_id: "uuid"
  }
)
```

**Measurements**:
- `count` (integer) - Number of events created (typically 1)

**Metadata**:
- `event_type` (atom) - Type of event created
- `has_metadata` (boolean) - Whether event has metadata
- `correlation_id` (string) - Correlation ID for tracing

---

### 2. Internal Routing Domain (`:ir`)

**Component**: `:packet`

#### Created Event
```elixir
:telemetry.execute(
  [:prismatic, :ir, :packet, :created],
  %{count: 1},
  %{
    source: :orchestrator,
    destination: :worker,
    operation: :execute,
    priority: :normal
  }
)
```

**Measurements**:
- `count` (integer) - Number of packets created

**Metadata**:
- `source` (atom) - Source component
- `destination` (atom) - Destination component
- `operation` (atom) - Operation to perform
- `priority` (atom) - Priority level (:critical | :high | :normal | :low)

#### Routed Event
```elixir
:telemetry.execute(
  [:prismatic, :ir, :packet, :routed],
  %{count: 1, duration_ms: 5},
  %{
    source: :orchestrator,
    destination: :worker,
    hops: 2,
    success: true
  }
)
```

**Measurements**:
- `count` (integer) - Number of packets routed
- `duration_ms` (integer) - Routing duration in milliseconds

**Metadata**:
- `source` (atom) - Original source
- `destination` (atom) - Final destination
- `hops` (integer) - Number of routing hops
- `success` (boolean) - Whether routing succeeded

#### Expired Event
```elixir
:telemetry.execute(
  [:prismatic, :ir, :packet, :expired],
  %{count: 1, age_ms: 10000},
  %{
    source: :orchestrator,
    destination: :worker,
    ttl_ms: 5000
  }
)
```

**Measurements**:
- `count` (integer) - Number of expired packets
- `age_ms` (integer) - Age of packet when expired

**Metadata**:
- `source` (atom) - Source component
- `destination` (atom) - Destination component
- `ttl_ms` (integer) - Time-to-live that was exceeded

---

### 3. Blackboard Domain (`:blackboard`)

**Component**: `:frame`

#### Created Event
```elixir
:telemetry.execute(
  [:prismatic, :blackboard, :frame, :created],
  %{count: 1},
  %{
    type: :user_input,
    level: :raw,
    tags_count: 3,
    slots_count: 5
  }
)
```

**Measurements**:
- `count` (integer) - Number of frames created
- (Optional) `duration_ms` (integer) - Creation duration

**Metadata**:
- `type` (atom) - Frame type
- `level` (atom) - Frame level (:raw | :features | :analysis | :decisions)
- `tags_count` (integer) - Number of tags
- `slots_count` (integer) - Number of slots

#### Updated Event
```elixir
:telemetry.execute(
  [:prismatic, :blackboard, :frame, :updated],
  %{count: 1},
  %{
    frame_id: "uuid",
    type: :analysis,
    slots_added: 2,
    tags_added: 1
  }
)
```

**Measurements**:
- `count` (integer) - Number of frames updated

**Metadata**:
- `frame_id` (string) - Frame UUID
- `type` (atom) - Frame type
- `slots_added` (integer) - Number of new slots
- `tags_added` (integer) - Number of new tags

#### Queried Event
```elixir
:telemetry.execute(
  [:prismatic, :blackboard, :frame, :queried],
  %{count: 1, results: 15, duration_ms: 25},
  %{
    filter_type: :tags,
    filter_value: [:weather, :urgent],
    cache_hit: false
  }
)
```

**Measurements**:
- `count` (integer) - Number of queries executed
- `results` (integer) - Number of frames returned
- `duration_ms` (integer) - Query duration

**Metadata**:
- `filter_type` (atom) - Filter type (:tags | :type | :level)
- `filter_value` (term) - Filter value used
- `cache_hit` (boolean) - Whether query hit cache

---

### 4. LLM Domain (`:llm`)

**Component**: `:orchestrator`, `:memory_manager`, `:chat_session`

#### Request Started
```elixir
:telemetry.execute(
  [:prismatic, :llm, :request, :started],
  %{count: 1},
  %{
    provider: :openai,
    model: "gpt-4",
    session_id: "uuid",
    user_id: "user-123"
  }
)
```

#### Request Completed
```elixir
:telemetry.execute(
  [:prismatic, :llm, :request, :completed],
  %{count: 1, duration_ms: 1250, tokens_used: 500},
  %{
    provider: :openai,
    model: "gpt-4",
    session_id: "uuid",
    success: true
  }
)
```

**Measurements**:
- `count` (integer) - Number of requests
- `duration_ms` (integer) - Request duration
- `tokens_used` (integer) - Tokens consumed

**Metadata**:
- `provider` (atom) - LLM provider
- `model` (string) - Model identifier
- `session_id` (string) - Chat session UUID
- `success` (boolean) - Whether request succeeded

#### Memory Stored
```elixir
:telemetry.execute(
  [:prismatic, :llm, :memory, :stored],
  %{count: 1, memory_size_bytes: 1024},
  %{
    memory_type: :episodic,
    session_id: "uuid",
    importance_score: 0.85
  }
)
```

**Measurements**:
- `count` (integer) - Number of memories stored
- `memory_size_bytes` (integer) - Size of memory

**Metadata**:
- `memory_type` (atom) - Type of memory (:short | :long | :vector | :episodic)
- `session_id` (string) - Session UUID
- `importance_score` (float) - Importance score (0.0-1.0)

---

### 5. Storage Domain (`:storage`)

**Component**: `:adapter`, `:cache`

#### Operation Executed
```elixir
:telemetry.execute(
  [:prismatic, :storage, :operation, :executed],
  %{count: 1, duration_ms: 15, bytes: 2048},
  %{
    adapter: :ets,
    operation: :put,
    key: "user:123",
    cache_hit: false
  }
)
```

**Measurements**:
- `count` (integer) - Number of operations
- `duration_ms` (integer) - Operation duration
- `bytes` (integer) - Data size in bytes

**Metadata**:
- `adapter` (atom) - Storage adapter used
- `operation` (atom) - Operation type (:get | :put | :delete | :query)
- `key` (string) - Storage key (sanitized)
- `cache_hit` (boolean) - Whether operation hit cache

---

### 6. Agent Domain (`:agents`)

**Component**: `:coordinator`, `:worker`, `:execution`

#### Task Executed
```elixir
:telemetry.execute(
  [:prismatic, :agents, :task, :executed],
  %{count: 1, duration_ms: 3500},
  %{
    agent_type: :osint_analyzer,
    task_type: :domain_analysis,
    success: true,
    retry_count: 0
  }
)
```

**Measurements**:
- `count` (integer) - Number of tasks executed
- `duration_ms` (integer) - Execution duration

**Metadata**:
- `agent_type` (atom) - Type of agent
- `task_type` (atom) - Type of task
- `success` (boolean) - Whether task succeeded
- `retry_count` (integer) - Number of retries

---

### 7. OSINT Domain (`:osint`)

**Component**: `:investigation`, `:crawler`, `:analyzer`

#### Investigation Started
```elixir
:telemetry.execute(
  [:prismatic, :osint, :investigation, :started],
  %{count: 1},
  %{
    target_type: :domain,
    target_value: "example.com",
    investigation_id: "uuid",
    scope: :comprehensive
  }
)
```

#### Data Source Queried
```elixir
:telemetry.execute(
  [:prismatic, :osint, :source, :queried],
  %{count: 1, duration_ms: 850, results: 25},
  %{
    source: :ares,
    query_type: :business_registry,
    cache_hit: false,
    success: true
  }
)
```

**Measurements**:
- `count` (integer) - Number of queries
- `duration_ms` (integer) - Query duration
- `results` (integer) - Number of results returned

**Metadata**:
- `source` (atom) - OSINT source identifier
- `query_type` (atom) - Type of query
- `cache_hit` (boolean) - Whether cached data used
- `success` (boolean) - Whether query succeeded

---

## Measurements Standards

### Required Measurements

Every telemetry event MUST include at least one measurement:

- **Count** (integer): Number of occurrences (typically 1 for single events)

### Optional Measurements

Common optional measurements:

- **duration_ms** (integer): Duration in milliseconds
- **duration_microseconds** (integer): Duration in microseconds (for high-precision)
- **bytes** (integer): Data size in bytes
- **count** (integer): Item count (results, records, etc.)
- **latency_ms** (integer): Latency measurement
- **throughput** (float): Items per second

### Measurement Naming Convention

- Use snake_case for measurement keys
- Include units in key name: `duration_ms`, `size_bytes`, `rate_per_sec`
- Prefer integers over floats for precision
- Use microseconds for sub-millisecond precision

---

## Metadata Standards

### Common Metadata Fields

Standard metadata fields used across domains:

- `user_id` (string): User identifier
- `tenant_id` (string): Tenant identifier (multi-tenancy)
- `session_id` (string): Session identifier
- `correlation_id` (string): Correlation ID for distributed tracing
- `request_id` (string): Request identifier
- `ip_address` (string): IP address (sanitized)
- `success` (boolean): Whether operation succeeded
- `error_type` (atom): Error type if failed

### Metadata Naming Convention

- Use snake_case for metadata keys
- Use descriptive names: `operation_type` not `op`
- Boolean metadata: Use `is_*` or positive assertions (`success` not `failed`)
- Enum values: Use atoms for known values

### Sensitive Data Handling

**DO NOT** include sensitive data in metadata:
- ❌ Passwords, API keys, tokens
- ❌ Full email addresses (use hash or domain only)
- ❌ Full IP addresses (truncate or hash)
- ❌ Personal identifiable information (PII)
- ❌ Credit card numbers, financial data

**Sanitization Example**:
```elixir
# ❌ BAD
metadata: %{email: "user@example.com"}

# ✅ GOOD
metadata: %{email_domain: "example.com", email_hash: hash(email)}
```

---

## Event Lifecycle Patterns

### Start/Stop Pattern

For long-running operations:

```elixir
# Start
:telemetry.execute(
  [:prismatic, :domain, :operation, :started],
  %{count: 1},
  %{operation_id: id, params: params}
)

# Stop
:telemetry.execute(
  [:prismatic, :domain, :operation, :stopped],
  %{count: 1, duration_ms: duration},
  %{operation_id: id, success: true}
)
```

### Span Pattern

Using telemetry spans for automatic timing:

```elixir
:telemetry.span(
  [:prismatic, :domain, :operation],
  %{operation_id: id},
  fn ->
    result = perform_operation()
    {result, %{success: true}}
  end
)
```

This automatically emits:
- `[:prismatic, :domain, :operation, :start]`
- `[:prismatic, :domain, :operation, :stop]` (or `:exception`)

---

## Testing Telemetry Events

### Unit Test Example

```elixir
defmodule Prismatic.Events.EnvelopedEventTest do
  use ExUnit.Case

  test "emits telemetry event on creation" do
    # Attach test handler
    :telemetry.attach(
      "test-handler",
      [:prismatic, :events, :enveloped_event, :created],
      fn event_name, measurements, metadata, _config ->
        send(self(), {:telemetry, event_name, measurements, metadata})
      end,
      nil
    )

    # Create event
    EnvelopedEvent.new(:user_registered, %{user_id: "123"})

    # Assert telemetry emitted
    assert_receive {:telemetry, event_name, measurements, metadata}
    assert event_name == [:prismatic, :events, :enveloped_event, :created]
    assert measurements.count == 1
    assert metadata.event_type == :user_registered

    # Cleanup
    :telemetry.detach("test-handler")
  end
end
```

---

## Migration Guide

### Migrating Existing Events

1. **Identify non-compliant events**:
   ```bash
   rg ':telemetry.execute' --type elixir | grep -v '\[:prismatic'
   ```

2. **Update event names to standard format**:
   ```elixir
   # ❌ OLD
   :telemetry.execute([:my_module, :thing_happened], %{}, %{})

   # ✅ NEW
   :telemetry.execute([:prismatic, :domain, :module, :happened], %{count: 1}, %{})
   ```

3. **Add required measurements**:
   ```elixir
   # ❌ OLD - no measurements
   :telemetry.execute([:event], %{}, metadata)

   # ✅ NEW - at least count
   :telemetry.execute([:event], %{count: 1}, metadata)
   ```

4. **Sanitize sensitive metadata**:
   Review all metadata for PII/sensitive data and sanitize.

---

## Best Practices

### 1. Event Naming

✅ **DO**:
- Use descriptive, consistent names
- Follow the standard format
- Use snake_case for all atoms
- Be specific: `:user_registered` not `:registered`

❌ **DON'T**:
- Use abbreviations: `:usr_reg` ❌
- Mix naming conventions: `:userRegistered` ❌
- Create overly generic names: `:event` ❌
- Include verbs in domain/component: `:create_user` ❌ (use `:user, :created`)

### 2. Measurements

✅ **DO**:
- Always include at least `count: 1`
- Use appropriate precision (ms vs microseconds)
- Include duration for operations
- Use integers when possible

❌ **DON'T**:
- Omit measurements entirely
- Use strings as measurements
- Mix units: `duration: 1.5` (seconds or ms?)

### 3. Metadata

✅ **DO**:
- Include contextual information
- Use atoms for known values
- Sanitize sensitive data
- Keep metadata small and relevant

❌ **DON'T**:
- Include PII or secrets
- Use strings for enum-like values
- Include large nested structures
- Duplicate information from measurements

### 4. Performance

- Keep telemetry execution fast (<1ms)
- Avoid expensive computations in metadata
- Use sampling for high-frequency events
- Consider async emission for slow handlers

---

## Enforcement

### Pre-Commit Hooks

Quality gates enforce telemetry standards:

```bash
mix quality.telemetry  # Validates telemetry events
```

Checks:
- Event naming compliance
- Required measurements present
- Sensitive data detection
- Metadata structure validation

### CI/CD Pipeline

All PRs must pass telemetry validation:
- Event naming compliance
- Measurement standards
- Metadata sanitization
- Documentation updates

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2025-11-12 | Initial specification from RC1 Siege Phase 1 |

---

## References

- [Elixir Telemetry Documentation](https://hexdocs.pm/telemetry/readme.html)
- [Telemetry Metrics](https://hexdocs.pm/telemetry_metrics/Telemetry.Metrics.html)
- [OpenTelemetry Standards](https://opentelemetry.io/)
- [RC1 Siege Mission Document](.claude/reports/2025-11-12-RC1-SIEGE-MISSION.md)

---

**End of Specification**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
