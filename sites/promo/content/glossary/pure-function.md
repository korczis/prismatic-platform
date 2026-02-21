+++
title = "Pure Function"
weight = 28
[extra]
category = "architecture"
description = "Function with no side effects whose output depends only on its inputs"
related_terms = ["immutability", "pattern-matching", "pipe-operator", "property-based-testing", "pure-function"]
+++

## Definition

A pure function is a function that satisfies two invariants: it always produces the same output for the same inputs (determinism), and it produces no observable side effects (referential transparency). Pure functions do not read from or write to external state, perform I/O operations, modify global variables, mutate their arguments, or depend on any information other than their explicit parameters. The return value of a pure function is entirely determined by its arguments, making it equivalent to a mathematical function -- a mapping from domain to codomain.

Referential transparency, the formal property underlying purity, means that a pure function call can be replaced with its return value anywhere in a program without changing the program's behavior. This property enables equational reasoning about code, aggressive compiler optimizations, safe memoization, trivial parallelization, and fundamentally simpler testing. When a function is pure, testing it requires no setup, no teardown, no mocking of external services, and no concern about execution order.

In Elixir and functional programming more broadly, pure functions serve as the primary building blocks of computation. Complex systems are constructed by composing small pure functions through the [pipe operator](@/glossary/pipe-operator.md) and higher-order functions, with side effects (database writes, network calls, file I/O) confined to the outermost layers of the application through architectural patterns like ports and adapters. This separation creates systems where the vast majority of code is pure, testable, and predictable, with side effects managed at well-defined boundaries.

## Formal Properties

A function `f` is pure if and only if both of the following conditions hold:

| Property | Formal Statement | Practical Meaning |
|----------|-----------------|-------------------|
| **Determinism** | For all inputs `x`, `f(x)` always returns the same value | No dependency on time, random state, global variables, or external systems |
| **No Side Effects** | Evaluating `f(x)` produces no observable changes to the world | No database writes, no file I/O, no network calls, no process messages, no state mutation |

Together these properties yield **referential transparency**: the expression `f(x)` can be replaced by its result value `v` in any context without changing program behavior. This is the foundation of equational reasoning in functional programming.

## Pure vs. Impure Functions in Elixir

The distinction between pure and impure functions has direct architectural implications:

```elixir
# PURE: Output depends only on input, no side effects
defmodule SecurityRating do
  @spec calculate(map()) :: {:ok, float()} | {:error, String.t()}
  def calculate(%{vulnerabilities: vulns, patches: patches, config: config}) do
    base_score = 900.0
    vuln_penalty = Enum.reduce(vulns, 0.0, &(&2 + severity_weight(&1)))
    patch_bonus = length(patches) * 2.5
    config_factor = config_score(config)

    score = base_score - vuln_penalty + patch_bonus + config_factor
    clamped = max(300.0, min(900.0, score))
    {:ok, clamped}
  end

  defp severity_weight(%{severity: :critical}), do: 100.0
  defp severity_weight(%{severity: :high}), do: 50.0
  defp severity_weight(%{severity: :medium}), do: 20.0
  defp severity_weight(%{severity: :low}), do: 5.0

  defp config_score(%{mfa_enabled: true, encryption: true}), do: 50.0
  defp config_score(%{mfa_enabled: true}), do: 25.0
  defp config_score(_), do: 0.0
end

# IMPURE: Reads from database, writes logs -- side effects present
defmodule SecurityRatingService do
  def assess(domain) do
    # Side effect: database read
    {:ok, asset_data} = AssetRepo.fetch_by_domain(domain)

    # Pure core: all logic is in the pure function
    {:ok, score} = SecurityRating.calculate(asset_data)

    # Side effect: database write
    {:ok, _} = RatingRepo.insert(%{domain: domain, score: score})

    # Side effect: logging
    Logger.info("Security rating calculated", domain: domain, score: score)

    {:ok, score}
  end
end
```

| Characteristic | Pure Function | Impure Function |
|---------------|--------------|-----------------|
| **Testability** | Test with inputs/outputs only | Requires mocks, stubs, test databases |
| **Parallelization** | Safe to run concurrently | May have race conditions |
| **Memoization** | Safe to cache results | Cache may become stale |
| **Reasoning** | Local reasoning sufficient | Must consider global state |
| **Composition** | Compose freely via pipe | Ordering and error handling critical |
| **Refactoring** | Move anywhere safely | Sensitive to context and timing |

## Referential Transparency in Practice

Referential transparency enables several powerful programming techniques:

```elixir
# Because SecurityRating.calculate/1 is pure, these are ALL equivalent:
input = %{vulnerabilities: [%{severity: :high}], patches: [1, 2], config: %{mfa_enabled: true}}

# Direct call
result = SecurityRating.calculate(input)

# Cached result (memoization is safe)
cached = {:ok, 855.0}
# 'cached' can replace 'SecurityRating.calculate(input)' anywhere

# Parallel execution (safe -- no shared state to coordinate)
tasks = Enum.map(inputs, fn input ->
  Task.async(fn -> SecurityRating.calculate(input) end)
end)
results = Enum.map(tasks, &Task.await/1)

# Property-based testing (safe -- deterministic behavior)
property "score is always between 300 and 900" do
  check all input <- input_generator() do
    {:ok, score} = SecurityRating.calculate(input)
    assert score >= 300.0 and score <= 900.0
  end
end
```

## Context in Prismatic

The Prismatic Platform enforces functional purity as a core architectural principle, following the Elixir meta-rule: "if the same solution could be written identically in Node.js, it's WRONG." Business logic across all 89 umbrella applications is implemented as pure functions, with side effects pushed to system edges through the port/adapter pattern.

Key areas where purity is enforced:

- **Security Rating Calculations**: All scoring algorithms in the [Perimeter](@/glossary/easm.md) module are pure functions mapping asset data to numeric scores, enabling deterministic compliance assessments.
- **Quality Gate Checks**: The 13 quality domain validators are pure functions that accept code analysis results and return pass/fail verdicts with violation details.
- **Data Transformations**: ETL pipelines, OSINT data normalization, and entity resolution logic use pure transformation functions composed through [pipe operators](@/glossary/pipe-operator.md).
- **[NABLA](@/glossary/nabla-infinity.md) Epistemic Operations**: Belief graph calculations, [confidence scoring](@/glossary/confidence-scoring.md), and [Trinity Gate](@/glossary/trinity-gate.md) verification are pure functions operating on immutable evidence structures.
- **Agent Decision Logic**: The decision-making core of each [agent](@/glossary/agent.md) is a pure function, with I/O operations handled by the surrounding GenServer shell.

## The Functional Core / Imperative Shell Pattern

Prismatic follows the established pattern of maintaining a pure functional core surrounded by a thin imperative shell that handles side effects:

```
+--------------------------------------------------+
|  Imperative Shell (thin)                         |
|  - Database reads/writes (Ecto)                  |
|  - HTTP requests (network I/O)                   |
|  - File system operations                        |
|  - Process messaging (GenServer callbacks)        |
|  - Telemetry emission                            |
|                                                  |
|  +--------------------------------------------+  |
|  |  Functional Core (thick)                   |  |
|  |  - Security scoring algorithms             |  |
|  |  - Quality gate validation logic           |  |
|  |  - Data transformation pipelines           |  |
|  |  - Compliance assessment rules             |  |
|  |  - Epistemic confidence calculations       |  |
|  |  - Entity resolution matching              |  |
|  +--------------------------------------------+  |
+--------------------------------------------------+
```

This architecture means the majority of the codebase is pure and testable with simple input/output assertions, while the smaller shell layer handles integration with the outside world.

## Composition of Pure Functions

Pure functions compose naturally because they have no hidden dependencies or ordering constraints:

```elixir
defmodule ComplianceAssessment do
  # Each function is pure -- takes data in, returns data out
  def assess(asset_data) do
    asset_data
    |> normalize_fields()
    |> calculate_vulnerability_score()
    |> calculate_configuration_score()
    |> calculate_patch_score()
    |> combine_scores()
    |> assign_grade()
    |> format_report()
  end

  defp assign_grade(%{score: score} = assessment) when score >= 800,
    do: Map.put(assessment, :grade, :A)
  defp assign_grade(%{score: score} = assessment) when score >= 650,
    do: Map.put(assessment, :grade, :B)
  defp assign_grade(%{score: score} = assessment) when score >= 500,
    do: Map.put(assessment, :grade, :C)
  defp assign_grade(%{score: score} = assessment) when score >= 350,
    do: Map.put(assessment, :grade, :D)
  defp assign_grade(assessment),
    do: Map.put(assessment, :grade, :F)
end
```

## Benefits for Testing

Pure functions dramatically simplify testing because they eliminate the need for complex test infrastructure:

| Testing Aspect | Pure Functions | Impure Functions |
|---------------|--------------|-----------------|
| **Setup** | None -- just provide inputs | Database seeding, mock configuration, state initialization |
| **Assertions** | Compare output to expected value | Verify state changes, mock call counts, side effect ordering |
| **Isolation** | Automatic -- no external dependencies | Manual -- requires mocking/stubbing external services |
| **Determinism** | Guaranteed -- same inputs = same outputs | Fragile -- depends on test database state, timing, network |
| **Speed** | Microseconds (no I/O) | Milliseconds to seconds (database, network) |
| **[Property-Based Testing](@/glossary/property-based-testing.md)** | Natural fit -- generate random inputs | Difficult -- side effects complicate generators |

## Related Terms

- [Immutability](@/glossary/immutability.md) - Data property that enables and reinforces function purity
- [Pattern Matching](@/glossary/pattern-matching.md) - Declarative input destructuring in pure function clauses
- [Pipe Operator](@/glossary/pipe-operator.md) - Composition operator for chaining pure function calls
- [Property-Based Testing](@/glossary/property-based-testing.md) - Testing technique that exploits function purity and determinism
- [Idempotency](@/glossary/idempotency.md) - Related property where repeated application yields the same result
- [CQRS](@/glossary/cqrs.md) - Pattern that separates pure queries from side-effectful commands
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern using pure projection functions over immutable event logs
- [Data Pipeline](@/glossary/data-pipeline.md) - Architectural pattern composed of pure transformation stages
- [Behaviour](@/glossary/behaviour.md) - OTP contracts often implemented with pure callback functions
- [Formal Verification](@/glossary/formal-verification.md) - Proof techniques that benefit from referential transparency

## See Also

- [Architecture](@/architecture/_index.md) - Functional core / imperative shell design principles
- [Technologies](@/technologies/_index.md) - Elixir functional programming foundations
- [Capabilities](@/capabilities/_index.md) - Platform capabilities built on pure function composition

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)