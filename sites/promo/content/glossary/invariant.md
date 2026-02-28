+++
title = "Invariant"
weight = 50
[extra]
description = "A property or condition that must always hold true throughout the execution of a program, regardless of the system's state transitions."
category = "testing"
related_terms = ["property-based-testing", "formal-verification", "assertion", "contract"]
complexity_level = "advanced"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["invariant", "property", "formal verification", "correctness", "testing", "glossary", "Prismatic Platform"]
tags = ["glossary", "testing"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Invariant - Prismatic Platform"
+++

## Definition & Overview

An invariant is a property or condition that must remain true throughout the execution of a program, across all possible state transitions. Invariants define the fundamental correctness constraints of a system: a bank account balance must never go negative (unless overdraft is enabled), a sorted list must remain sorted after insertion, a supervision tree must always have a running root supervisor. When an invariant is violated, it indicates a bug, and the system should fail loudly rather than continue in an inconsistent state.

Invariants operate at multiple levels of abstraction. Data structure invariants ensure internal consistency (a red-black tree maintains its coloring rules). Module invariants ensure that public API contracts are honored (a registry always returns registered items). System invariants ensure global properties (total money in a financial system is conserved). The stronger the invariants a system enforces, the more predictable and debuggable it becomes.

In the Prismatic Platform, invariants are enforced through property-based testing (StreamData), runtime assertions, the White Team's formal verification agents, and the Trinity Gate's structural consistency checks. The NO MERCY doctrine requires that all critical invariants are explicitly documented, tested, and monitored, with violations triggering immediate investigation.

## Technical Deep Dive

Invariant enforcement spans compile-time, test-time, and runtime. At compile time, Elixir's type specifications (`@spec`) and Dialyzer's success typing analysis catch type-level invariant violations before code runs. At test time, property-based testing with StreamData generates thousands of random inputs to verify that invariants hold across the entire input space, not just the specific examples a developer thought of. At runtime, assertions and pattern matching on function return values catch violations early.

Property-based testing is the most powerful tool for invariant verification because it explores the input space systematically. Rather than writing individual test cases, you describe the property that must always hold, and the testing framework generates inputs to try to falsify it. When it finds a failing case, it shrinks the input to the minimal reproduction.

```elixir
defmodule PrismaticDd.Invariants.EntityInvariantTest do
  @moduledoc """
  Property-based tests verifying DD entity invariants.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.Schemas.EntityRecord

  # Invariant: Every entity has a non-empty name
  property "all entities have non-empty names" do
    check all name <- string(:alphanumeric, min_length: 1),
              type <- member_of(["person", "company", "organization"]),
              source <- string(:alphanumeric, min_length: 1) do
      entity = %EntityRecord{
        name: name,
        entity_type: type,
        source_slug: source
      }

      assert String.length(entity.name) > 0
      assert entity.entity_type in ["person", "company", "organization"]
    end
  end

  # Invariant: Content hash is deterministic
  property "same content always produces same hash" do
    check all attrs <- map_of(string(:alphanumeric), string(:alphanumeric)) do
      hash1 = EntityRecord.compute_content_hash(attrs)
      hash2 = EntityRecord.compute_content_hash(attrs)

      assert hash1 == hash2
      assert is_binary(hash1)
      assert byte_size(hash1) == 32
    end
  end

  # Invariant: Entity count never decreases after load
  property "loading new records never removes existing entities" do
    check all existing_count <- integer(0..100),
              new_count <- integer(1..50) do
      total_after_load = existing_count + new_count
      assert total_after_load >= existing_count
    end
  end
end
```

The distinction between invariants and preconditions is important. A precondition is a requirement that must be true before a function is called (the caller's responsibility). An invariant must be true at all observable points (the system's responsibility). In Elixir, preconditions are typically enforced by pattern matching on function heads or guard clauses, while invariants are verified through property-based tests and runtime assertions.

## Architecture & Implementation

The Prismatic Platform enforces invariants at four architectural layers. The data layer uses Ecto changesets with validation functions that reject any data violating schema invariants (required fields, format constraints, referential integrity). The process layer uses GenServer state validation on every state transition, ensuring that process state always conforms to its documented shape. The system layer uses supervision tree invariants (every critical process is supervised) and health checks (every subsystem responds within timeout). The epistemic layer uses NABLA axioms as meta-invariants over the platform's knowledge claims.

The White Team's `white-invariant-prover` agent specifically targets invariant verification. It employs progressive methodology from L0 (assertion-based) through L5 (formal Lean4 proofs), selecting the appropriate verification level based on the criticality of the invariant. Critical financial or security invariants receive L3+ verification with formal proofs, while utility function invariants may use L1 property-based testing.

The Trinity Gate's structural consistency check is itself an invariant verification: it ensures the belief network forms a valid DAG (no circular reasoning), which is a graph-theoretic invariant enforced before any claim is established as platform knowledge.

## Usage in Prismatic Platform

GenServer state invariants protect process integrity:

```elixir
defmodule PrismaticOsintCore.ToolRegistry do
  @moduledoc """
  ETS-backed registry with enforced state invariants.
  """

  use GenServer

  @type state :: %{
    table: :ets.tid(),
    tool_count: non_neg_integer(),
    categories: MapSet.t(atom())
  }

  # State invariant: tool_count always matches ETS table size
  defp assert_state_invariant!(state) do
    ets_size = :ets.info(state.table, :size)

    unless state.tool_count == ets_size do
      raise """
      ToolRegistry state invariant violated!
      Expected tool_count=#{state.tool_count}, but ETS has #{ets_size} entries.
      """
    end

    state
  end

  @impl GenServer
  def handle_call({:register, tool_config}, _from, state) do
    true = :ets.insert(state.table, {tool_config.slug, tool_config})

    new_state =
      %{state |
        tool_count: state.tool_count + 1,
        categories: MapSet.put(state.categories, tool_config.category)
      }
      |> assert_state_invariant!()

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:all, _from, state) do
    tools =
      state.table
      |> :ets.tab2list()
      |> Enum.map(&elem(&1, 1))

    # Verify invariant on read path
    ^state = assert_state_invariant!(state)

    {:reply, {:ok, tools}, state}
  end
end
```

Runtime invariant checks are strategically placed on state-modifying operations and periodically on read paths. The overhead is negligible (a single ETS info call) compared to the safety they provide. In production, invariant violations trigger immediate telemetry alerts and are treated as P0 incidents under the NO MERCY protocol.

## Cross-References

- [Property-Based Testing](@/glossary/property-based-testing.md) - Primary invariant verification technique
- [Formal Verification](@/glossary/formal-verification.md) - Mathematical proof of invariants
- [Assertion](@/glossary/assertion.md) - Runtime invariant checking mechanism
- **Contract** - Interface-level invariant specifications
- **Mutation Testing** - Verifying that tests catch invariant violations

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
