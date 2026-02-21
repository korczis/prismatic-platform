+++
title = "Idempotency"
weight = 30
[extra]
category = "architecture"
description = "Property where repeating an operation produces the same result as executing it once"
related_terms = ["rest-api", "event-sourcing", "eventual-consistency", "fault-tolerance", "ecto", "cqrs", "idempotency"]
+++

## Definition

Idempotency is the property of an operation where executing it multiple times produces the same result and the same system state as executing it exactly once. In mathematical terms, a function `f` is idempotent if `f(f(x)) = f(x)` for all values of `x`. In distributed systems engineering, idempotency means that retrying a failed request -- whether due to network timeout, message duplication, partial processing, or client uncertainty about completion -- is always safe and will not produce unintended side effects such as duplicate records, double charges, or inconsistent state.

Idempotency is not merely a convenience property; in distributed systems it is a fundamental correctness requirement. Networks are unreliable, messages can be delivered more than once, clients cannot always distinguish between "the server never received my request" and "the server processed my request but I never received the response," and at-least-once delivery semantics mean that consumers may process the same event multiple times. Without idempotent operations, each of these failure modes can introduce data corruption that is difficult to detect and expensive to repair.

The concept operates at multiple levels of abstraction. At the HTTP protocol level, RFC 7231 defines specific idempotency guarantees for standard methods. At the application level, idempotency must be designed into business logic through techniques like idempotency keys, conditional writes, and upsert operations. At the infrastructure level, message processing systems must implement deduplication or ensure that their handlers are idempotent by construction.

## HTTP Method Idempotency

The HTTP specification defines clear idempotency semantics for standard methods, which forms the basis for [REST API](@/glossary/rest-api.md) design:

| Method | Idempotent | Safe | Typical Use | Retry Safety |
|--------|-----------|------|-------------|-------------|
| **GET** | Yes | Yes | Read resource | Always safe to retry |
| **HEAD** | Yes | Yes | Read headers only | Always safe to retry |
| **PUT** | Yes | No | Replace entire resource | Safe -- same state regardless of retries |
| **DELETE** | Yes | No | Remove resource | Safe -- resource absent after first call |
| **PATCH** | No* | No | Partial update | Depends on implementation |
| **POST** | No | No | Create resource | Requires idempotency keys for safety |
| **OPTIONS** | Yes | Yes | Capability query | Always safe to retry |

*PATCH can be made idempotent through careful design (e.g., "set field X to value Y" rather than "increment field X").

## Implementation Strategies

Several well-established patterns exist for implementing idempotent operations in distributed systems:

### Idempotency Keys

The most general approach assigns a unique key to each logical operation. The server tracks processed keys and returns the cached result for duplicate requests:

```elixir
defmodule IdempotentProcessor do
  @moduledoc """
  Processes operations idempotently using client-provided idempotency keys.
  Duplicate requests return the cached result without re-executing.
  """

  alias PrismaticStorage.Repo
  alias PrismaticStorage.IdempotencyRecord

  @spec process(String.t(), map(), (map() -> {:ok, any()} | {:error, any()})) ::
          {:ok, any()} | {:error, any()}
  def process(idempotency_key, params, operation_fn) do
    case Repo.get_by(IdempotencyRecord, key: idempotency_key) do
      %IdempotencyRecord{status: :completed, result: cached_result} ->
        # Duplicate request -- return cached result without re-execution
        {:ok, cached_result}

      %IdempotencyRecord{status: :processing} ->
        # Operation in progress -- client should retry later
        {:error, :operation_in_progress}

      nil ->
        # First time seeing this key -- process the operation
        execute_with_tracking(idempotency_key, params, operation_fn)
    end
  end

  defp execute_with_tracking(key, params, operation_fn) do
    Repo.transaction(fn ->
      # Insert tracking record (or fail if race condition)
      {:ok, record} = Repo.insert(%IdempotencyRecord{
        key: key,
        status: :processing,
        params_hash: hash(params)
      })

      case operation_fn.(params) do
        {:ok, result} ->
          Repo.update!(Ecto.Changeset.change(record, status: :completed, result: result))
          result

        {:error, reason} ->
          Repo.update!(Ecto.Changeset.change(record, status: :failed, error: reason))
          Repo.rollback(reason)
      end
    end)
  end

  defp hash(params), do: :crypto.hash(:sha256, :erlang.term_to_binary(params))
end
```

### Conditional Writes (Upserts)

Database upsert operations are naturally idempotent -- inserting the same record with the same unique key either succeeds on first execution or is a no-op on subsequent attempts:

```elixir
# Ecto upsert -- idempotent by construction
defmodule AssetStore do
  def upsert_asset(attrs) do
    %Asset{}
    |> Asset.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:updated_at, :status, :metadata]},
      conflict_target: [:domain, :asset_type]
    )
  end
end
```

### Event Processing Deduplication

For [event sourcing](@/glossary/event-sourcing.md) systems, idempotent event handlers use event IDs to prevent duplicate processing:

```elixir
defmodule EventHandler do
  def handle(%Event{id: event_id} = event) do
    if already_processed?(event_id) do
      # Idempotent: return success without re-processing
      {:ok, :already_processed}
    else
      result = apply_event(event)
      mark_processed(event_id)
      result
    end
  end
end
```

## Context in Prismatic

The Prismatic Platform enforces idempotency in all critical paths, treating it as a non-negotiable correctness requirement rather than an optimization. This principle is enforced across several architectural layers:

- **Storage Adapter Operations**: All storage adapters ([ETS](@/glossary/ecto.md), [Ecto](@/glossary/ecto.md), Meilisearch, KuzuDB) implement upsert semantics. Writing the same entity twice with the same identifier produces the same state as writing it once.
- **Quality Gate Checks**: Running `mix quality.gates` multiple times produces the same verdict. The quality checking pipeline is referentially transparent -- it reads code, analyzes it, and produces a report without modifying the codebase.
- **Autoheal Cycles**: The SEADF healing framework is designed so that running `mix autoheal.cycle` multiple times converges to the same platform state. Each healing operation checks current state before acting, making repeated execution safe.
- **API Endpoints**: The [REST API](@/glossary/rest-api.md) follows HTTP idempotency conventions. PUT operations are inherently idempotent. POST operations that create resources accept client-provided idempotency keys for safe retry.
- **Agent Execution**: [Agent](@/glossary/agent.md) task handlers are designed to be idempotent. Re-executing an agent's task with the same parameters produces the same result, enabling safe retry after process crashes.
- **[QDP](@/glossary/qdp.md) Elimination**: Quality debt elimination operations are idempotent -- applying the same fix to already-fixed code is a no-op.

## Idempotency in Distributed Elixir

In a [clustered](@/glossary/cluster.md) BEAM deployment, idempotency is especially critical because network partitions between nodes can cause message duplication:

| Scenario | Without Idempotency | With Idempotency |
|----------|---------------------|------------------|
| **Network timeout during write** | Client retries, creates duplicate record | Client retries, same result returned |
| **Message delivered twice** | Event processed twice, double side effects | Second processing detected and skipped |
| **Node restart mid-operation** | Partial state left inconsistent | Retry completes or detects prior completion |
| **Split-brain recovery** | Conflicting states on each partition | Convergent state through idempotent reconciliation |
| **GenServer restart** | Lost in-flight operations | Operations retried safely by callers |

## Idempotency vs. Related Concepts

| Concept | Definition | Relationship to Idempotency |
|---------|-----------|---------------------------|
| **[Pure Function](@/glossary/pure-function.md)** | Same output for same input, no side effects | Pure functions are inherently idempotent for state |
| **Determinism** | Same output for same input (may have side effects) | Necessary but not sufficient for idempotency |
| **[Eventual Consistency](@/glossary/eventual-consistency.md)** | All replicas converge to same state | Relies on idempotent convergence operations |
| **At-Least-Once Delivery** | Messages delivered one or more times | Requires idempotent handlers for correctness |
| **Exactly-Once Semantics** | Messages processed exactly once | Achieved through idempotency + deduplication |
| **[Immutability](@/glossary/immutability.md)** | Data cannot be changed after creation | Naturally supports idempotent append operations |

## Testing Idempotent Operations

Idempotency must be verified through specific test patterns:

```elixir
defmodule IdempotencyTest do
  use ExUnit.Case, async: true

  describe "asset upsert idempotency" do
    test "inserting the same asset twice produces one record" do
      attrs = %{domain: "example.com", asset_type: :domain, status: :active}

      {:ok, first} = AssetStore.upsert_asset(attrs)
      {:ok, second} = AssetStore.upsert_asset(attrs)

      # Same record returned
      assert first.id == second.id

      # Only one record in database
      assert Repo.aggregate(Asset, :count) == 1
    end

    test "processing same event twice has no additional effect" do
      event = %Event{id: "evt-001", type: :asset_discovered, payload: %{domain: "example.com"}}

      {:ok, _} = EventHandler.handle(event)
      {:ok, :already_processed} = EventHandler.handle(event)

      # State is identical regardless of processing count
      assert AssetRepo.count_by_domain("example.com") == 1
    end
  end
end
```

## Common Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| **Auto-increment as identity** | Retried inserts create new records | Use natural keys or client-generated UUIDs |
| **Non-idempotent counters** | `UPDATE SET count = count + 1` doubles on retry | Use `UPDATE SET count = :new_value` or track operation IDs |
| **Timestamp-dependent logic** | Different execution times produce different results | Use client-provided timestamps or event timestamps |
| **Side-effect ordering** | Email sent on each retry | Track side-effect completion separately from business logic |
| **Missing conflict handling** | Unique constraint violations on retry | Use `ON CONFLICT` / upsert patterns |

## Related Terms

- [REST API](@/glossary/rest-api.md) - HTTP methods with defined idempotency semantics
- [Event Sourcing](@/glossary/event-sourcing.md) - Event replay requires idempotent projection handlers
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model relying on idempotent convergence
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Idempotency enables safe recovery from failures
- [CQRS](@/glossary/cqrs.md) - Command handlers benefit from idempotent design
- [Pure Function](@/glossary/pure-function.md) - Pure functions are naturally idempotent for state
- [Ecto](@/glossary/ecto.md) - Database library providing upsert and conflict resolution
- [Immutability](@/glossary/immutability.md) - Immutable data supports idempotent append patterns
- [Distributed System](@/glossary/distributed-system.md) - Environment where idempotency is essential
- [Self-Healing](@/glossary/self-healing.md) - Healing operations must be idempotent for convergence

## See Also

- [Architecture](@/architecture/_index.md) - Platform reliability and consistency patterns
- [Technologies](@/technologies/_index.md) - Implementation approaches for idempotent systems
- [Capabilities](@/capabilities/_index.md) - Idempotency in platform capability design

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)