+++
title = "Sparkline"
weight = 74
[extra]
category = "architecture"
description = "Contract-locked integration component with canonicalized interfaces"
related_terms = ["behaviour", "protocol", "quality-gates", "white-team", "regression-test", "property-based-testing"]
+++

## Definition and Overview

Sparkline is a contract-locked integration framework within the Prismatic Platform that enforces strict interface canonicalization and comprehensive contract testing between platform subsystems. The term "sparkline" evokes the concept of a small, dense visual representation of data -- similarly, a Sparkline contract is a compact, precise specification of exactly how two systems interact, leaving no room for ambiguity, drift, or unverified assumptions.

In a platform with 90 umbrella applications and 434 runtime agents, the number of potential inter-system interaction points grows combinatorially. Without formal contracts, these interactions become fragile: a change in one application's return type silently breaks a consumer in another application, a renamed field causes runtime crashes that unit tests in either application would not catch, and behavioral guarantees that exist only as developer assumptions erode during refactoring. Sparkline contracts address this by formalizing every inter-application boundary into an explicit, tested, and verified specification.

The SPARKLINE NEXT initiative (Milestone MS-6253645) established the current generation of immutable API contracts across the platform. Once locked, these contracts cannot change without explicit renegotiation -- a deliberate process requiring White Team formal verification and Purple Team closure approval. This immutability prevents the "gradual drift" problem where small, individually-reasonable changes accumulate into incompatible interfaces over time.

Sparkline contracts operate at two verification levels: compile-time through Elixir Behaviour callbacks that enforce function signatures, and runtime through property-based testing that verifies behavioral guarantees under diverse input conditions. This dual-level approach catches both structural errors (wrong types, missing functions) and behavioral errors (correct types but wrong semantics) that single-level approaches miss.

## Technical Deep Dive

### Contract Specification Format

Sparkline contracts are specified as Elixir Behaviours with comprehensive type specifications:

```elixir
defmodule PrismaticStorageCore.Traits.StorageAdapter do
  @moduledoc """
  Sparkline contract for storage adapters.
  All storage implementations must satisfy this contract.
  Verified by White Team at L0-L5 progressive methodology.
  """

  @type key :: String.t() | atom()
  @type value :: term()
  @type opts :: keyword()
  @type error :: {:error, :not_found | :conflict | :timeout | term()}

  @callback get(key(), opts()) :: {:ok, value()} | error()
  @callback put(key(), value(), opts()) :: :ok | error()
  @callback delete(key(), opts()) :: :ok | error()
  @callback list(opts()) :: {:ok, [key()]} | error()
  @callback exists?(key(), opts()) :: boolean()

  @doc """
  Behavioral guarantees (verified by property-based testing):
  1. get after put returns the same value
  2. get after delete returns {:error, :not_found}
  3. exists? after put returns true
  4. exists? after delete returns false
  5. list includes key after put
  6. list excludes key after delete
  """
  @callback __sparkline_contract__() :: :v1
end
```

### Contract Compliance Verification

Sparkline contracts are verified at both compile time and runtime:

```elixir
defmodule Prismatic.Sparkline.ContractVerifier do
  @moduledoc """
  Verifies that implementations comply with Sparkline contracts.
  Runs compile-time and runtime verification.
  """

  @type verification_result :: %{
    contract: module(),
    implementation: module(),
    compile_check: :pass | {:fail, [String.t()]},
    runtime_check: :pass | {:fail, [String.t()]},
    property_check: :pass | {:fail, [String.t()]},
    overall: :compliant | :non_compliant
  }

  @spec verify(module(), module()) :: verification_result()
  def verify(contract, implementation) do
    compile = verify_compile_time(contract, implementation)
    runtime = verify_runtime(contract, implementation)
    property = verify_properties(contract, implementation)

    %{
      contract: contract,
      implementation: implementation,
      compile_check: compile,
      runtime_check: runtime,
      property_check: property,
      overall: if(all_pass?([compile, runtime, property]), do: :compliant, else: :non_compliant)
    }
  end

  defp verify_compile_time(contract, implementation) do
    required = contract.behaviour_info(:callbacks)
    implemented = implementation.__info__(:functions)

    missing =
      required
      |> Enum.reject(fn {name, arity} ->
        Enum.member?(implemented, {name, arity})
      end)

    case missing do
      [] -> :pass
      fns -> {:fail, Enum.map(fns, fn {n, a} -> "#{n}/#{a} not implemented" end)}
    end
  end

  defp verify_properties(contract, implementation) do
    properties = contract.__sparkline_properties__()

    results =
      Enum.map(properties, fn property ->
        case StreamData.check_all(property.generator, fn input ->
          property.assertion.(implementation, input)
        end) do
          {:ok, _} -> :pass
          {:error, failure} -> {:fail, failure}
        end
      end)

    case Enum.filter(results, &match?({:fail, _}, &1)) do
      [] -> :pass
      failures -> {:fail, failures}
    end
  end
end
```

### Property-Based Contract Testing

The runtime behavioral guarantees are verified through property-based testing using StreamData:

```elixir
defmodule Prismatic.Sparkline.PropertyTests do
  @moduledoc """
  Property-based tests for Sparkline contract compliance.
  Generates random inputs to verify behavioral guarantees hold
  under diverse conditions.
  """

  use ExUnit.Case
  use ExUnitProperties

  @doc """
  Verifies the put-get roundtrip property:
  For any key and value, get(key) after put(key, value) returns {:ok, value}.
  """
  property "put-get roundtrip" do
    check all key <- string(:alphanumeric, min_length: 1),
              value <- term() do
      adapter = PrismaticStorage.ETS

      adapter.put(key, value, [])
      assert {:ok, ^value} = adapter.get(key, [])
    end
  end

  @doc """
  Verifies the delete-get property:
  For any key, get(key) after delete(key) returns {:error, :not_found}.
  """
  property "delete removes entry" do
    check all key <- string(:alphanumeric, min_length: 1),
              value <- term() do
      adapter = PrismaticStorage.ETS

      adapter.put(key, value, [])
      adapter.delete(key, [])
      assert {:error, :not_found} = adapter.get(key, [])
    end
  end

  @doc """
  Verifies the exists?-put consistency property:
  exists?(key) returns true if and only if key was put and not deleted.
  """
  property "exists? consistency" do
    check all key <- string(:alphanumeric, min_length: 1),
              value <- term() do
      adapter = PrismaticStorage.ETS

      refute adapter.exists?(key, [])
      adapter.put(key, value, [])
      assert adapter.exists?(key, [])
      adapter.delete(key, [])
      refute adapter.exists?(key, [])
    end
  end
end
```

### Contract Locking Mechanism

Once verified, contracts are locked to prevent uncontrolled changes:

```elixir
defmodule Prismatic.Sparkline.ContractLock do
  @moduledoc """
  Manages Sparkline contract locking.
  Locked contracts cannot be modified without explicit renegotiation.
  """

  @type lock_record :: %{
    contract: module(),
    version: String.t(),
    locked_at: DateTime.t(),
    locked_by: String.t(),
    hash: String.t(),
    consumers: [module()]
  }

  @spec lock(module(), keyword()) :: {:ok, lock_record()} | {:error, term()}
  def lock(contract, opts \\ []) do
    hash = compute_contract_hash(contract)

    record = %{
      contract: contract,
      version: Keyword.get(opts, :version, "1.0.0"),
      locked_at: DateTime.utc_now(),
      locked_by: Keyword.get(opts, :locked_by, "system"),
      hash: hash,
      consumers: discover_consumers(contract)
    }

    persist_lock(record)
    {:ok, record}
  end

  @spec verify_lock(module()) :: :valid | {:broken, String.t()}
  def verify_lock(contract) do
    case load_lock(contract) do
      {:ok, record} ->
        current_hash = compute_contract_hash(contract)
        if current_hash == record.hash do
          :valid
        else
          {:broken, "Contract #{contract} has been modified since locking"}
        end

      {:error, :not_found} ->
        {:broken, "Contract #{contract} is not locked"}
    end
  end

  defp compute_contract_hash(contract) do
    callbacks = contract.behaviour_info(:callbacks)
    :crypto.hash(:sha256, :erlang.term_to_binary(callbacks)) |> Base.encode16()
  end
end
```

## Architecture and Implementation

### Contract Coverage Across the Platform

Sparkline contracts cover all major inter-application boundaries:

| Contract Domain | Applications | Contracts | Status |
|----------------|-------------|-----------|--------|
| Storage Adapters | Core, ETS, Ecto, Meilisearch, KuzuDB | 5 | Locked |
| Agent Communication | prismatic_agents, domain apps | 12 | Locked |
| API Endpoints | prismatic_api, facade modules | 8 | Locked |
| Security Operations | Color Team agents | 6 | Locked |
| Quality Systems | prismatic_safety, prismatic_claude | 4 | Locked |

### White Team Verification

The White Team validates Sparkline contracts through progressive L0-L5 methodology:

| Level | Verification Method | What It Proves |
|-------|-------------------|----------------|
| L0 | Type checking (Dialyzer) | Structural type compliance |
| L1 | Unit testing | Individual function correctness |
| L2 | Property-based testing | Behavioral invariants under random input |
| L3 | Integration testing | Cross-application contract compliance |
| L4 | Contract fuzzing | Edge case and boundary condition handling |
| L5 | Formal proof (Lean4) | Mathematical correctness guarantees |

## Usage in Prismatic Platform

### Implementing a Contract-Compliant Module

```elixir
defmodule PrismaticStorage.ETS do
  @moduledoc """
  ETS-backed storage adapter implementing the StorageAdapter Sparkline contract.
  """

  @behaviour PrismaticStorageCore.Traits.StorageAdapter

  @impl true
  def get(key, opts) do
    table = Keyword.get(opts, :table, :default_store)
    case :ets.lookup(table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def put(key, value, opts) do
    table = Keyword.get(opts, :table, :default_store)
    :ets.insert(table, {key, value})
    :ok
  end

  @impl true
  def delete(key, opts) do
    table = Keyword.get(opts, :table, :default_store)
    :ets.delete(table, key)
    :ok
  end

  @impl true
  def list(opts) do
    table = Keyword.get(opts, :table, :default_store)
    keys = :ets.foldl(fn {key, _}, acc -> [key | acc] end, [], table)
    {:ok, keys}
  end

  @impl true
  def exists?(key, opts) do
    table = Keyword.get(opts, :table, :default_store)
    :ets.member(table, key)
  end

  @impl true
  def __sparkline_contract__, do: :v1
end
```

### Verifying Contract Compliance

```elixir
# Verify a single implementation
result = Prismatic.Sparkline.ContractVerifier.verify(
  PrismaticStorageCore.Traits.StorageAdapter,
  PrismaticStorage.ETS
)

# Check all locked contracts
Prismatic.Sparkline.ContractLock.verify_all_locks()
```

## Best Practices

1. **Define contracts before implementations**. Contract-first design ensures that interfaces are designed for consumers rather than shaped by implementation details.

2. **Include behavioral properties in every contract**. Function signatures alone do not specify behavior. Property-based testing verifies that implementations behave correctly under diverse conditions.

3. **Lock contracts as early as possible**. Unlocked contracts drift. Lock them as soon as they are verified to prevent unintentional changes.

4. **Renegotiate rather than silently modify**. When a contract needs to change, create a new version through explicit renegotiation with all consumers rather than modifying the existing contract.

5. **Run contract verification in CI**. Contract compliance should be checked on every commit, not just during periodic audits.

## Common Pitfalls

- **Treating Behaviour callbacks as sufficient contracts**: Callbacks define function signatures but not behavioral semantics. Property-based testing is essential for complete contract verification.

- **Over-specifying contracts**: Contracts that are too specific constrain implementations unnecessarily. Specify the minimum behavioral guarantees required by consumers.

- **Ignoring contract versioning**: When contracts must change, versioned contracts allow gradual migration rather than breaking all consumers simultaneously.

- **Not testing the contract test itself**: A property-based test that never fails is likely not testing anything meaningful. Verify that tests fail when given deliberately non-compliant implementations.

## Related Concepts

- [Behaviour](@/glossary/behaviour.md) -- Compile-time contract mechanism underlying Sparkline
- [Protocol](@/glossary/protocol.md) -- Type-based dispatch complementing module contracts
- [White Team](@/glossary/white-team.md) -- Verification team validating contracts formally
- [Property-Based Testing](@/glossary/property-based-testing.md) -- Runtime contract validation methodology
- [Quality Gates](@/glossary/quality-gates.md) -- Pipeline enforcing contract compliance on every commit
- [Regression Test](@/glossary/regression-test.md) -- Tests preventing contract drift

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)