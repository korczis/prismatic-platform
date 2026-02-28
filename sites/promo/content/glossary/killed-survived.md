+++
title = "Killed/Survived"
weight = 50
[extra]
description = "In mutation testing, Killed means a test suite detected and failed on a code mutant, while Survived means the mutant escaped detection -- indicating a gap in test coverage or assertion strength"
category = "quality"
related_terms = ["mutation-testing", "mutation-score", "mutant", "mutation", "property-test", "quality-floor"]
tags = ["glossary", "mutation-testing", "killed", "survived", "test-quality", "coverage", "quality-assurance"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "A killed mutant proves test effectiveness while a survived mutant reveals gaps in test coverage or assertion precision that require remediation"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["killed mutant", "survived mutant", "mutation testing", "test effectiveness", "test quality", "mutant detection", "assertion strength"]
image = "/images/sections/glossary.png"
image_alt = "Killed/Survived - Prismatic Platform"
word_count = 920
see_also = ["capabilities", "quality-floor", "mutation-testing"]
+++

## Definition

In mutation testing, every syntactic change (mutant) introduced into source code is classified as either **killed** or **survived** after the test suite executes against it. A **killed** mutant is one where at least one test failed -- proving that the test suite detected the defect introduced by the mutation. A **survived** mutant is one where all tests still passed despite the code change -- indicating that no test validates the behavior altered by the mutation. The ratio of killed to total mutants produces the mutation score, a precise metric of test suite effectiveness that goes beyond simple code coverage.

The killed/survived classification is binary and unambiguous: either the test suite rejects the mutant or it does not. This binary nature makes mutation testing a more rigorous quality metric than line or branch coverage, which can show 100% even when tests make no meaningful assertions.

## Technical Deep Dive

Mutation operators create specific categories of mutants: arithmetic operator replacement (`+` to `-`), conditional boundary changes (`>` to `>=`), negation insertion, return value modification, and void method call removal. Each operator targets a specific class of programming errors. When a mutant survives, the operator category tells you exactly what kind of logic your tests fail to verify.

Equivalent mutants present a theoretical challenge: some mutations produce semantically identical code (e.g., replacing `x * 1` with `x`). These mutants cannot be killed because the behavior is unchanged. Production mutation testing tools handle this through heuristics, timeout detection (infinite loops from boundary mutations), and statistical filtering. In the BEAM ecosystem, the immutable data structures and pattern matching make certain mutation categories more detectable than in imperative languages -- a mutated pattern match typically causes immediate `FunctionClauseError` failures.

The computational cost of mutation testing is significant: for N mutants and a test suite of duration T, naive execution costs O(N * T). Optimization strategies include mutant schemata (compiling all mutants into a single binary with runtime switches), coverage-based mutant filtering (only running tests that cover the mutated line), and parallel execution across BEAM processes.

## Usage in Prismatic Platform

The Prismatic Platform's NO MERCY doctrine demands 100% test coverage, but the platform goes further by tracking mutation scores through Quality DNA. The Quality Floor Guardian monitors killed/survived ratios across all 115 umbrella apps, triggering alerts when survived mutants exceed thresholds. Each quality domain maintains its own mutation score baseline, and regression in any domain blocks commits through the 11-phase pre-commit pipeline.

The platform's property-based testing (using StreamData) is particularly effective at killing mutants because property tests generate hundreds of random inputs that exercise boundary conditions -- exactly the conditions that mutation operators target. A property test asserting `length(list) >= 0` will kill boundary mutants that a single example-based test might miss.

## Code Examples

```elixir
defmodule PrismaticSafety.MutationAnalyzer do
  @moduledoc "Analyzes mutation testing results and classifies mutant outcomes."

  @type mutant_status :: :killed | :survived | :equivalent | :timeout

  @spec classify_mutant(map()) :: mutant_status()
  def classify_mutant(%{test_results: results, original_behavior: original}) do
    cond do
      any_test_failed?(results) -> :killed
      timed_out?(results) -> :timeout
      equivalent_behavior?(results, original) -> :equivalent
      true -> :survived
    end
  end

  @spec mutation_score([mutant_status()]) :: float()
  def mutation_score(statuses) do
    total = Enum.count(statuses, &(&1 != :equivalent))
    killed = Enum.count(statuses, &(&1 == :killed))

    if total > 0, do: killed / total, else: 1.0
  end

  defp any_test_failed?(results), do: Enum.any?(results, &(&1.status == :failed))
  defp timed_out?(results), do: Enum.any?(results, &(&1.status == :timeout))
  defp equivalent_behavior?(results, original), do: results == original
end

# Property test that kills boundary mutants
defmodule PrismaticTest.PropertyKiller do
  use ExUnit.Case
  use ExUnitProperties

  property "sort/1 produces ordered output for any input" do
    check all list <- list_of(integer()) do
      sorted = Enum.sort(list)
      assert length(sorted) == length(list)
      assert Enum.zip(sorted, tl(sorted ++ [0])) |> Enum.all?(fn {a, b} -> a <= b end)
    end
  end
end
```

## Best Practices

Prioritize killing survived mutants in business-critical modules first -- not all survived mutants carry equal risk. Use property-based testing to achieve high kill rates with minimal test code. Track mutation scores per module over time through Quality DNA to detect test quality regression. When a survived mutant is found, write a targeted test that fails on the specific mutation before adding assertions. Never ignore survived mutants in modules that handle security, financial calculations, or OSINT data validation. Automate mutation testing in CI/CD pipelines with time-boxed execution to balance thoroughness with build speed.

## Related Terms

- **Mutation Testing** -- the testing methodology that produces killed/survived classifications
- **Mutation Score** -- the quantitative metric derived from killed/survived ratios
- **Mutant** -- the modified code variant being classified
- **Property Test** -- testing approach highly effective at killing mutants
- **Quality Floor** -- minimum quality threshold enforced by mutation analysis

## See Also

- [Capabilities](/capabilities/) -- platform quality capabilities including mutation analysis
- [Architecture](/architecture/) -- quality enforcement architecture

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
