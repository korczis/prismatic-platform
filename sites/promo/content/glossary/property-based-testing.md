+++
title = "Property-Based Testing"
weight = 42
[extra]
category = "testing"
description = "Testing methodology that verifies properties hold for randomly generated inputs rather than hand-written examples, discovering edge cases that example-based tests miss."
related_terms = ["trinity-gate", "exunit", "chaos-engineering", "formal-verification", "theorem-proving", "typespec", "code-coverage", "qdp"]
+++

## Definition

Property-based testing is a testing methodology where instead of writing individual test cases with specific inputs and expected outputs, the developer declares properties (invariants) that should hold for all valid inputs, and the testing framework generates hundreds or thousands of random inputs to verify those properties. When a property violation is found, the framework automatically shrinks the failing input to the minimal reproducible case -- the simplest input that still triggers the failure. This shrinking process is what makes property-based testing uniquely powerful for debugging: rather than receiving a complex, 500-character random string that causes a failure, the developer receives the minimal example, often just one or two characters, that exposes the bug.

The approach was pioneered by Koen Claessen and John Hughes with QuickCheck for Haskell (2000), and has since been ported to virtually every programming language. The key insight is that developers are poor at imagining edge cases: they test the happy path, maybe a null input and an empty string, but miss the Unicode surrogate pairs, the maximum-length inputs, the negative numbers, the deeply nested structures, and the concurrent access patterns that cause real-world failures. Property-based testing shifts the burden of test case generation from human imagination to algorithmic exploration of the input space.

The Prismatic Platform uses property-based testing through StreamData, Elixir's property-based testing library, for verifying storage adapter contracts, serialization round-trips, agent decision invariants, and epistemic pipeline properties. The platform's Quality Floor Guardian monitors property test coverage as part of its quality enforcement. The [Trinity Gate](@/glossary/trinity-gate.md) system's structural consistency layer uses property-based approaches to verify data structure invariants, and the [formal verification](@/glossary/formal-verification.md) pipeline complements property-based testing with mathematical proofs for critical properties.

## Core Concepts

### Generators

Generators produce random values of a given type. StreamData provides built-in generators for all Elixir primitive types and combinators for building complex custom generators:

```elixir
# Built-in generators
StreamData.integer()           # Random integers
StreamData.string(:alphanumeric)  # Random alphanumeric strings
StreamData.float()             # Random floats
StreamData.boolean()           # true or false

# Custom generators for domain types
def security_grade_generator do
  StreamData.member_of([:A, :B, :C, :D, :F])
end

def security_score_generator do
  StreamData.integer(300..900)
end

def domain_generator do
  StreamData.bind(
    StreamData.string(:alphanumeric, min_length: 1, max_length: 63),
    fn label ->
      StreamData.member_of(["com", "org", "net", "io", "cz"])
      |> StreamData.map(fn tld -> "#{label}.#{tld}" end)
    end
  )
end

def security_rating_generator do
  StreamData.fixed_map(%{
    domain: domain_generator(),
    grade: security_grade_generator(),
    score: security_score_generator(),
    assessed_at: datetime_generator()
  })
end
```

### Properties

A property is a boolean predicate that should hold for all generated inputs. Properties describe relationships and invariants rather than specific input-output pairs:

| Property Type | Description | Example |
|--------------|-------------|---------|
| **Roundtrip** | Encoding then decoding returns the original | `decode(encode(x)) == x` |
| **Idempotency** | Applying operation twice yields same result | `normalize(normalize(x)) == normalize(x)` |
| **Invariant** | Some condition always holds | `length(sort(list)) == length(list)` |
| **Commutative** | Order doesn't matter | `merge(a, b) == merge(b, a)` |
| **Monotonic** | Output grows/shrinks with input | `score(evidence ++ more) >= score(evidence)` |
| **Oracle** | Two implementations agree | `fast_sort(list) == Enum.sort(list)` |

### Shrinking

When a generated input causes a property violation, the framework systematically reduces it to the minimal failing case:

```
Generated failing input: [42, -17, 0, 99, -3, 8, 0, -1, 55, 12]
Shrinking step 1:       [42, -17, 0, 99, -3]         (still fails)
Shrinking step 2:       [-17, 0, -3]                   (still fails)
Shrinking step 3:       [-17, 0]                       (still fails)
Shrinking step 4:       [-1, 0]                        (still fails)
Shrinking step 5:       [0, 0]                         (passes!)
Minimal failing input:  [-1, 0]                        (minimal that fails)
```

The shrunk input immediately reveals the bug: the function fails when the list contains a negative number followed by zero. This insight would take much longer to extract from the original 10-element input.

## StreamData in Practice

### Storage Adapter Contract Testing

The Prismatic Platform uses property-based testing to verify that all storage adapters ([ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md), Meilisearch, KuzuDB) satisfy the same behavioral contract:

```elixir
defmodule PrismaticStorage.AdapterContractTest do
  use ExUnit.Case
  use ExUnitProperties

  # Shared property tests for ALL storage adapters
  defmacro __using__(opts) do
    adapter = Keyword.fetch!(opts, :adapter_module)

    quote do
      property "store then retrieve returns original entity" do
        check all entity <- entity_generator() do
          {:ok, stored} = unquote(adapter).store(entity)
          {:ok, retrieved} = unquote(adapter).retrieve(stored.id)
          assert retrieved.data == entity.data
        end
      end

      property "delete then retrieve returns not_found" do
        check all entity <- entity_generator() do
          {:ok, stored} = unquote(adapter).store(entity)
          :ok = unquote(adapter).delete(stored.id)
          assert {:error, :not_found} = unquote(adapter).retrieve(stored.id)
        end
      end

      property "store is idempotent on same entity" do
        check all entity <- entity_generator() do
          {:ok, first} = unquote(adapter).store(entity)
          {:ok, second} = unquote(adapter).store(entity)
          assert first.data == second.data
        end
      end
    end
  end
end

# Usage in adapter test files
defmodule PrismaticStorage.ETS.AdapterTest do
  use PrismaticStorage.AdapterContractTest, adapter_module: PrismaticStorage.ETS
end

defmodule PrismaticStorage.Ecto.AdapterTest do
  use PrismaticStorage.AdapterContractTest, adapter_module: PrismaticStorage.Ecto
end
```

### Serialization Roundtrip Properties

```elixir
property "JSON serialization roundtrip preserves security ratings" do
  check all rating <- security_rating_generator() do
    encoded = Jason.encode!(rating)
    decoded = Jason.decode!(encoded, keys: :atoms)

    assert decoded.domain == rating.domain
    assert decoded.grade == rating.grade
    assert decoded.score == rating.score
  end
end

property "term_to_binary roundtrip preserves all Elixir terms" do
  check all term <- StreamData.term() do
    assert term == :erlang.binary_to_term(:erlang.term_to_binary(term))
  end
end
```

### Epistemic Pipeline Properties

Properties verifying invariants of the epistemic pipeline:

```elixir
property "confidence scoring is monotonic: more evidence never decreases confidence" do
  check all base_evidence <- list_of(evidence_generator(), min_length: 2),
            additional <- evidence_generator() do
    base_score = ConfidenceScoring.calculate(base_evidence)
    augmented_score = ConfidenceScoring.calculate([additional | base_evidence])

    assert augmented_score >= base_score,
      "Adding evidence should not decrease confidence: " <>
      "base=#{base_score}, augmented=#{augmented_score}"
  end
end

property "time decay is monotonically decreasing" do
  check all initial_confidence <- StreamData.float(min: 0.0, max: 1.0),
            time_elapsed <- StreamData.positive_integer() do
    decayed = TimeDecay.apply(initial_confidence, time_elapsed)
    assert decayed <= initial_confidence
    assert decayed >= 0.0
  end
end
```

## State Machine Testing

Property-based testing extends to stateful systems through state machine testing, where the framework generates sequences of operations and verifies that the system maintains its invariants throughout:

```elixir
defmodule PrismaticStorage.StateMachineTest do
  use ExUnit.Case
  use ExUnitProperties

  property "storage maintains consistency through arbitrary operation sequences" do
    check all operations <- list_of(operation_generator(), max_length: 100) do
      model = %{}  # Simple map as reference model
      {:ok, adapter} = PrismaticStorage.ETS.start_test_instance()

      Enum.reduce(operations, model, fn op, model ->
        case op do
          {:store, key, value} ->
            PrismaticStorage.ETS.put(adapter, key, value)
            Map.put(model, key, value)

          {:delete, key} ->
            PrismaticStorage.ETS.delete(adapter, key)
            Map.delete(model, key)

          {:retrieve, key} ->
            actual = PrismaticStorage.ETS.get(adapter, key)
            expected = Map.get(model, key)
            assert match_result(actual, expected)
            model
        end
      end)
    end
  end
end
```

## Comparison with Other Testing Approaches

| Approach | Input Generation | Coverage | Guarantee | Failure Output |
|----------|-----------------|----------|-----------|----------------|
| **Example-based** ([ExUnit](@/glossary/exunit.md)) | Hand-written | Developer imagination | Specific cases | Exact failing test |
| **Property-based** (StreamData) | Random + shrinking | Statistical (high) | "No bug found in N tests" | Minimal failing case |
| **Fuzz testing** | Random mutation | Crash/security focused | "No crash in N runs" | Crashing input |
| **[Formal verification](@/glossary/formal-verification.md)** ([Lean4](@/glossary/lean4.md)) | Mathematical proof | Universal | "Proven for all inputs" | Counterexample or proof |
| **[Chaos engineering](@/glossary/chaos-engineering.md)** | Fault injection | System resilience | "System survives failures" | Failure scenario |

The Prismatic Platform uses all five approaches at different levels. Example-based tests verify specific business scenarios. Property-based tests verify invariants across random inputs. Formal verification proves critical properties mathematically. The approaches form a verification pyramid:

```
        /\
       /  \  Formal Verification (Lean4)
      /    \  Proves universal properties
     /------\
    /        \ Property-Based Testing (StreamData)
   /          \ Statistical verification across random inputs
  /------------\
 /              \ Example-Based Testing (ExUnit)
/                \ Specific scenarios and edge cases
------------------
```

## Integration with Quality Enforcement

Property-based tests are a core component of the platform's NO MERCY quality enforcement:

| Quality Gate | Property Requirement |
|-------------|---------------------|
| Storage adapter compliance | All contract properties pass for every adapter |
| Serialization correctness | Roundtrip properties for all serializable types |
| Pipeline invariants | Monotonicity, idempotency, and ordering properties |
| [Typespec](@/glossary/typespec.md) compliance | Generated inputs respect function typespecs |
| [Code Coverage](@/glossary/code-coverage.md) | Property tests contribute to 100% coverage target |

## Best Practices

| Practice | Description |
|----------|-------------|
| **Start with roundtrip properties** | `decode(encode(x)) == x` catches the most common bugs |
| **Test invariants, not implementations** | Properties should describe what, not how |
| **Customize generators for domain** | Generic generators miss domain-specific edge cases |
| **Run enough iterations** | Default 100 may miss rare bugs; use 1,000+ for critical paths |
| **Investigate all shrunk failures** | Minimal failing cases reveal fundamental issues |
| **Combine with example tests** | Properties verify invariants; examples document expected behavior |

## Related Terms

- [ExUnit](@/glossary/exunit.md) -- Elixir's test framework providing the `check all` macro for property tests
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification gate using property-based approaches for structural consistency
- [Formal Verification](@/glossary/formal-verification.md) -- Mathematical proof complement to statistical property verification
- [Theorem Proving](@/glossary/theorem-proving.md) -- Formal proof technique providing universal guarantees
- [Chaos Engineering](@/glossary/chaos-engineering.md) -- Fault injection testing complementing property-based input testing
- [Typespec](@/glossary/typespec.md) -- Type specifications guiding generator construction
- [Code Coverage](@/glossary/code-coverage.md) -- Coverage metrics that property tests contribute to
- [QDP](@/glossary/qdp.md) -- Quality debt eliminated through comprehensive property test suites
- [Lean4](@/glossary/lean4.md) -- Theorem prover providing formal verification beyond property testing
- [Behaviour](@/glossary/behaviour.md) -- Callback contracts verified through property-based adapter testing
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Storage adapters validated through shared property test suites

## See Also

- [Architecture](@/architecture/_index.md) -- Platform testing architecture and verification pyramid
- [Technologies](@/technologies/_index.md) -- Testing technology stack (StreamData, ExUnit, Lean4)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)