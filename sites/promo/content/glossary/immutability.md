+++
title = "Immutability"
weight = 27
[extra]
category = "architecture"
description = "Property where data cannot be modified after creation, ensuring referential transparency"
related_terms = ["pure-function", "event-sourcing", "pattern-matching", "pipe-operator", "beam", "process-isolation", "immutability"]
+++

## Definition

Immutability is the property of data structures that prevents modification after creation. Rather than changing existing data in place, operations on immutable data produce new data structures containing the desired modifications while leaving the original intact. In Elixir and other functional programming languages, all data is immutable by default -- there is no mechanism to mutate a variable's value, alter a map's key, or modify a list element in place. Every apparent "update" is actually the creation of a new data structure.

This design choice eliminates entire categories of bugs that plague systems built on mutable shared state: data races, temporal coupling, aliasing bugs, iterator invalidation, and the general difficulty of reasoning about code where any reference to data might change at any time from any thread. When data is immutable, a reference to a value is guaranteed to remain valid and unchanged for the lifetime of the reference. Functions that receive immutable data can reason about it locally without concern for concurrent modification by other threads, processes, or callbacks.

Immutability operates synergistically with [process isolation](@/glossary/process-isolation.md) in the BEAM virtual machine. Since each process has its own heap and data is copied during [message passing](@/glossary/message-passing.md), the combination of immutable data and isolated processes means that the BEAM provides the strongest possible concurrency safety guarantees: no process can observe or cause state changes in another process's data, and no piece of data can change after being created. This double guarantee is the foundation of Erlang/OTP's legendary reliability.

## How Immutability Works in Elixir

In Elixir, every data type -- integers, atoms, strings, lists, maps, tuples, structs -- is immutable. The `=` operator is the match operator, not an assignment operator, and rebinding a variable creates a new binding rather than modifying the old value:

```elixir
# Rebinding creates a new value -- the original is unchanged
list = [1, 2, 3]
new_list = [0 | list]
# list is still [1, 2, 3]
# new_list is [0, 1, 2, 3]

# Map "updates" create new maps
user = %{name: "Alice", role: :admin}
updated_user = %{user | role: :viewer}
# user is still %{name: "Alice", role: :admin}
# updated_user is %{name: "Alice", role: :viewer}

# Deeply nested updates via put_in/update_in create new structures at each level
config = %{
  security: %{
    tls: %{version: "1.2", cipher_suites: [:aes_256_gcm]}
  }
}
new_config = put_in(config, [:security, :tls, :version], "1.3")
# config is unchanged; new_config has the updated TLS version
```

## Structural Sharing

A naive immutability implementation would copy entire data structures on every modification, making it prohibitively expensive. Elixir (and Erlang) use structural sharing to make immutable updates efficient. When a new data structure is created from an old one, the new structure shares unchanged portions of the old structure rather than copying them:

```
Original list:  [1, 2, 3]
                 |  |  |
                 v  v  v
Memory:         [1]->[2]->[3]->[]

New list:       [0 | original]
                 |
                 v
Memory:         [0]->[1]->[2]->[3]->[]
                      ^
                      |
                      shared with original
```

| Operation | Time Complexity | Space Complexity | Structural Sharing |
|-----------|----------------|-----------------|-------------------|
| Prepend to list | O(1) | O(1) | Tail shared with original |
| Append to list | O(n) | O(n) | No sharing (new list created) |
| Map put/update | O(log n) | O(log n) | Unchanged branches shared |
| Tuple update | O(n) | O(n) | Full copy (flat structure) |
| Binary concat | O(m) | O(m) | Sub-binaries share underlying |
| Struct update | O(log n) | O(log n) | Same as map (struct = map) |

For maps (the most common data structure in Elixir applications), the internal Hash Array Mapped Trie (HAMT) representation enables O(log32 n) updates that share the vast majority of the tree structure with the original, making updates extremely efficient in practice.

## Immutability and Concurrency

The most significant engineering benefit of immutability is the elimination of concurrency hazards. In mutable-state systems, concurrent access to shared data requires explicit synchronization (locks, mutexes, atomic operations) that is notoriously difficult to implement correctly. Immutable data requires no synchronization because it cannot change:

| Concurrency Hazard | Mutable State | Immutable State |
|-------------------|--------------|-----------------|
| **Data Race** | Two threads modify same data simultaneously | Impossible -- data cannot be modified |
| **Lost Update** | Concurrent writes overwrite each other | Impossible -- "writes" create new values |
| **Dirty Read** | Thread reads partially-updated data | Impossible -- data is always consistent |
| **Deadlock** | Circular lock dependencies | Impossible -- no locks needed |
| **Priority Inversion** | High-priority thread blocked by low-priority lock holder | Impossible -- no locks |
| **ABA Problem** | Value changes from A to B back to A between checks | Impossible -- identity is value-based |

In the [BEAM](@/glossary/beam.md) context, immutability combines with [process isolation](@/glossary/process-isolation.md) to create an even stronger guarantee: not only can data not be mutated, but each process operates on its own private copy of data. This means that reasoning about concurrency in Elixir reduces to reasoning about message ordering -- a fundamentally simpler problem than reasoning about shared mutable state.

## Context in Prismatic

Elixir's immutable-by-default semantics permeate the entire Prismatic Platform's architecture. All data flowing through GenServers, [Broadway](@/glossary/broadway.md) pipelines, and storage adapters is immutable. The platform leverages immutability at multiple levels:

- **Stack-Based Conversation Mode**: The Stack Conversation system enforces frame immutability -- once a conversation frame is created, it cannot be modified. New frames are appended; old frames remain unchanged. This provides a complete audit trail of every interaction.
- **Event Logs**: All system events are stored as immutable records. Quality gate results, agent execution traces, and security scan findings are appended to event logs but never modified, providing tamper-evident history.
- **Quality DNA Snapshots**: Quality metric snapshots are immutable records persisted across sessions. Each session creates new snapshots without modifying prior ones, enabling trend analysis over the platform's complete quality history.
- **[AIAD](@/glossary/agent.md) Agent Specifications**: Agent definitions in `.agent.md` files are treated as immutable specifications. Changes create new versions tracked through version control rather than modifying existing specifications in place.
- **Configuration State**: GenServer state in the platform's 434 agent processes is immutable at each point in time. State transitions create new state values via callbacks, with the previous state remaining valid until garbage collection.
- **Security Ratings**: Compliance assessment results in the [Perimeter](@/glossary/easm.md) module are immutable snapshots. Historical ratings are never modified, enabling accurate trend reporting and regulatory audit trails.

## Immutability Patterns in Elixir

### Accumulator Pattern

```elixir
# Building results through immutable accumulation
defmodule QualityReport do
  def generate(domains) do
    Enum.reduce(domains, %{total: 0, passed: 0, violations: []}, fn domain, acc ->
      result = check_domain(domain)
      %{
        total: acc.total + 1,
        passed: acc.passed + (if result.passed?, do: 1, else: 0),
        violations: acc.violations ++ result.violations
      }
    end)
  end
end
```

### Transform Pipeline

```elixir
# Immutable data flowing through transformation pipeline
defmodule AssetNormalizer do
  def normalize(raw_asset) do
    raw_asset
    |> downcase_domain()
    |> strip_trailing_dot()
    |> validate_format()
    |> enrich_metadata()
    |> tag_discovery_source()
  end

  # Each function returns a NEW map -- original is unchanged
  defp downcase_domain(%{domain: d} = asset),
    do: %{asset | domain: String.downcase(d)}

  defp strip_trailing_dot(%{domain: d} = asset),
    do: %{asset | domain: String.trim_trailing(d, ".")}
end
```

### State Machine with Immutable Transitions

```elixir
# GenServer state transitions create new state values
defmodule ScanWorker do
  use GenServer

  def handle_cast({:scan_complete, results}, %{status: :scanning} = state) do
    # New state created -- old state is unchanged and will be GC'd
    new_state = %{state | status: :complete, results: results, completed_at: DateTime.utc_now()}
    {:noreply, new_state}
  end
end
```

## Tradeoffs and Considerations

| Aspect | Benefit | Cost |
|--------|---------|------|
| **Memory** | Structural sharing minimizes copies | More allocations than in-place mutation |
| **GC Pressure** | Per-process GC limits impact | Frequent allocations increase GC frequency |
| **Reasoning** | Local reasoning, no spooky action at distance | Must learn functional update patterns |
| **Performance** | No lock overhead, parallel-safe | Some operations slower than in-place mutation |
| **Debugging** | Value at any point in time is stable | Cannot "watch" a variable change |
| **Persistence** | Natural fit for event sourcing and audit trails | Append-only storage grows over time |

For the Prismatic Platform's workloads -- agent coordination, security scanning, quality analysis, OSINT processing -- immutability's benefits vastly outweigh its costs. The I/O-bound nature of most operations means that the marginal memory overhead of immutable updates is negligible compared to network and database latency.

## Related Terms

- [Pure Function](@/glossary/pure-function.md) - Functions that depend only on immutable inputs and produce no side effects
- [Pattern Matching](@/glossary/pattern-matching.md) - Destructuring technique working with immutable data structures
- [Pipe Operator](@/glossary/pipe-operator.md) - Composition operator chaining immutable transformations
- [Process Isolation](@/glossary/process-isolation.md) - BEAM isolation that complements immutability for concurrency safety
- [BEAM](@/glossary/beam.md) - Virtual machine with immutable data as a foundational property
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern leveraging immutable event logs for state reconstruction
- [Message Passing](@/glossary/message-passing.md) - Communication mechanism using copy semantics over immutable data
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System property enabled by immutable state and process isolation
- [Property-Based Testing](@/glossary/property-based-testing.md) - Testing approach that benefits from deterministic immutable operations
- [Backpressure](@/glossary/backpressure.md) - Flow control in immutable data pipelines

## See Also

- [Architecture](@/architecture/_index.md) - Immutability as a core platform design principle
- [Technologies](@/technologies/_index.md) - Elixir's functional programming foundations
- [Capabilities](@/capabilities/_index.md) - Platform capabilities built on immutable data guarantees

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)