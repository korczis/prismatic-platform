+++
title = "Code Coverage"
weight = 11
[extra]
category = "quality"
description = "Measurement of which code lines and branches are exercised by the test suite, enforced at 100% for all new code."
related_terms = ["exunit", "clean-run", "qdp", "mix", "property-based-testing", "dialyzer", "typespec", "beam"]
+++

## Definition

Code coverage is a software quality metric that measures the proportion of source code executed during test suite runs. By instrumenting compiled code to record which lines, branches, and functions are exercised, coverage analysis identifies untested code paths, dead code, and areas requiring additional test cases. The metric is typically expressed as a percentage -- 100% line coverage means every source line was executed at least once during testing, though this does not guarantee correctness (a line can be executed without its output being verified).

Coverage analysis operates at multiple granularities. Line coverage (the most common metric) tracks whether each source line was executed. Branch coverage tracks whether both true and false paths of every conditional expression (`if`, `case`, `cond`, `with`) were tested. Function coverage tracks whether each function was called. Path coverage -- the most rigorous -- tracks whether every possible execution path through a function was exercised. Each level provides progressively more confidence that the test suite exercises the code comprehensively.

In the Elixir ecosystem, coverage is measured through Erlang's `:cover` module, which performs compile-time instrumentation of [BEAM](@/glossary/beam.md) bytecode. When a covered module executes, the instrumented code increments counters for each line and clause, producing a detailed execution map after tests complete. The `mix test --cover` command provides basic coverage reporting, while ExCoveralls and `mix coveralls` provide richer reporting with HTML output, threshold enforcement, and CI integration.

## Implementation in Prismatic Platform

The Prismatic Platform enforces 100% code coverage for all new code as a non-negotiable requirement of the NO MERCY doctrine. Coverage is measured via `mix test --cover` and enforced through quality gates, CI/CD pipelines, and the Quality Floor Guardian. The platform's 5,532 test files achieve comprehensive coverage across all 90 umbrella applications. The Mandatory Regression Test Protocol requires that every bug fix includes a regression test proving the bug existed before the fix and is resolved after -- ensuring that coverage is not just broad but targeted at actual failure modes.

Coverage reports are integrated into the platform's quality infrastructure. The [QDP](@/glossary/qdp.md) system counts insufficient coverage as quality debt, and the Quality Floor Guardian monitors coverage trends across sessions. When coverage drops below thresholds, commits are blocked until tests are added. The [Clean Run](@/glossary/clean-run.md) standard requires zero warnings during test compilation, ensuring that the test code itself meets the same quality bar as production code.

## Coverage Measurement in Elixir

Erlang's `:cover` module instruments BEAM bytecode at compile time, inserting counters at each executable line:

```elixir
# mix.exs configuration for coverage
def project do
  [
    test_coverage: [
      tool: ExCoveralls,
      summary: [threshold: 90]
    ],
    preferred_cli_env: [
      coveralls: :test,
      "coveralls.detail": :test,
      "coveralls.html": :test
    ]
  ]
end
```

```bash
# Basic Erlang :cover reporting
mix test --cover

# ExCoveralls with HTML report
mix coveralls.html

# Coverage with minimum threshold enforcement
mix coveralls --threshold 90

# Per-file coverage details
mix coveralls.detail
```

The instrumentation process follows a clear pipeline:

```
Source (.ex) --> Compilation --> Instrumented BEAM bytecode
                                      |
                                      v
                              Test execution (mix test)
                                      |
                                      v
                              Line execution counters
                                      |
                                      v
                              Coverage report (HTML/JSON/console)
```

## Coverage Granularity Levels

Different coverage metrics provide different levels of confidence:

| Level | Measures | Confidence | Effort | Example |
|-------|----------|-----------|--------|---------|
| **Line** | Was each line executed? | Basic | Low | Every line runs at least once |
| **Branch** | Was each conditional path taken? | Moderate | Medium | Both `true` and `false` of every `if` |
| **Function** | Was each function called? | Minimal | Low | Every `def` invoked at least once |
| **Clause** | Was each function clause matched? | Good | Medium | Every pattern in multi-clause function |
| **Path** | Was every execution path traversed? | High | High | Every combination of branch decisions |

```elixir
# Example: branch coverage requirements
defmodule PrismaticPerimeter.RiskScorer do
  @spec score(map()) :: {:ok, float()} | {:error, atom()}
  def score(%{vulnerabilities: vulns, tls: tls}) do
    # Branch 1: vulnerability check
    base = if vulns > 0, do: vulns * 2.5, else: 0.0

    # Branch 2: TLS validation
    tls_penalty = case tls do
      :valid -> 0.0          # Branch 2a
      :expired -> 15.0       # Branch 2b
      :self_signed -> 25.0   # Branch 2c
      :missing -> 50.0       # Branch 2d
    end

    {:ok, min(base + tls_penalty, 100.0)}
  end

  def score(_), do: {:error, :invalid_input}  # Clause coverage: this clause too
end

# 100% branch coverage requires tests for:
# - vulns > 0 (true) AND vulns > 0 (false)
# - tls :valid, :expired, :self_signed, :missing
# - valid map input AND invalid input
```

## Coverage Reporting

ExCoveralls generates detailed reports showing per-module and per-line coverage:

| Report Type | Command | Output | Use Case |
|-------------|---------|--------|----------|
| **Console** | `mix coveralls` | Summary table to stdout | Quick CI check |
| **HTML** | `mix coveralls.html` | Interactive HTML in `cover/` | Developer analysis |
| **JSON** | `mix coveralls.json` | Machine-readable JSON | CI integration |
| **Lcov** | `mix coveralls.lcov` | Standard lcov format | IDE integration |
| **GitHub** | `mix coveralls.github` | GitHub Actions integration | PR coverage comments |

Console output example:

```
----------------
COV    FILE                                        LINES RELEVANT   MISSED
100.0% lib/prismatic_perimeter/scanner.ex              95       42        0
 97.3% lib/prismatic_perimeter/risk_scorer.ex          67       37        1
100.0% lib/prismatic_perimeter/security_rating.ex      54       28        0
 95.8% lib/prismatic_perimeter/asset_discovery.ex     128       72        3
----------------
[TOTAL]  98.3%
```

## Coverage vs. Quality

Coverage is a necessary but insufficient quality indicator. High coverage without meaningful assertions provides false confidence:

| Metric | Measures | Does NOT Measure |
|--------|----------|-----------------|
| **Line Coverage** | Code execution | Correct behavior |
| **Branch Coverage** | Decision paths taken | Edge case handling |
| **Function Coverage** | Functions called | Return value correctness |
| **Assertion Density** | Assertions per test | Assertion quality |

```elixir
# BAD: 100% coverage, 0% value (no meaningful assertions)
test "calculate runs without error" do
  SecurityRating.calculate(%{assets: []})
  # Missing: assert on return value, grade, score range
end

# GOOD: 100% coverage WITH meaningful assertions
test "calculate returns B grade for moderate risk assets" do
  result = SecurityRating.calculate(%{assets: moderate_risk_assets()})
  assert {:ok, rating} = result
  assert rating.grade == :B
  assert rating.score >= 700
  assert rating.score < 850
  assert rating.confidence > 0.8
end
```

The Prismatic Platform addresses this gap through complementary quality measures: [Property-based testing](@/glossary/property-based-testing.md) via StreamData generates thousands of randomized inputs, [Dialyzer](@/glossary/dialyzer.md) catches type mismatches that tests may miss, and [ExUnit](@/glossary/exunit.md) doctests verify documentation examples remain accurate.

## CI/CD Integration

Coverage enforcement in the Prismatic CI pipeline:

```yaml
# GitLab CI coverage job
test:coverage:
  stage: test
  script:
    - mix deps.get
    - mix coveralls.json --threshold 90
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: cover/excoveralls.json
  coverage: '/\[TOTAL\]\s+(\d+\.\d+)%/'
```

| Enforcement Level | Threshold | Action on Failure |
|-------------------|-----------|-------------------|
| **Warning** | < 95% | Log warning, allow merge |
| **Block** | < 90% | Block merge request |
| **Critical** | < 80% | Block + escalate to quality review |
| **Emergency** | < 70% | Block + immediate remediation required |

## Coverage Anti-Patterns

| Anti-Pattern | Problem | Solution |
|-------------|---------|----------|
| **Testing implementation** | Tests break on refactoring | Test behavior, not internals |
| **Coverage-only tests** | No assertions, just execution | Add meaningful assertions |
| **Ignoring branches** | Only happy path tested | Test error paths and edge cases |
| **Excluding files** | Coverage gaps hidden by config | Minimize exclusions, justify each one |
| **Mocking everything** | Tests pass but integration fails | Use contract tests and integration tests |

## Best Practices

**Measure Branch Coverage**: Line coverage alone is insufficient. A function with multiple conditional paths can achieve 100% line coverage while leaving critical branches untested. Branch coverage ensures both true and false paths of every conditional are exercised.

**Pair Coverage with Assertions**: Coverage without meaningful assertions provides false confidence. Every test should verify behavior, not just execute code paths. The Mandatory Regression Test Protocol ensures that bug fix tests prove both the existence of the bug and its resolution.

**Set Minimum Thresholds**: Configure coverage thresholds in CI (90%+ for blocking, 95%+ for warning) to catch coverage drops before they accumulate into significant gaps.

**Focus on Business Logic**: Prioritize high coverage on domain logic modules (risk scoring, compliance assessment, security rating calculation) over boilerplate modules (schemas, migrations, configuration).

## Use Cases

- **Regression Prevention**: Ensuring that every bug fix includes a test that would have caught the bug, verified by coverage analysis
- **Quality Gate Enforcement**: Blocking merge requests that reduce overall coverage below the configured threshold
- **Dead Code Detection**: Identifying modules with 0% coverage as candidates for removal or documentation
- **Test Suite Health Assessment**: Monitoring coverage trends across sessions through Quality DNA persistence
- **CI/CD Integration**: Generating coverage reports in Cobertura format for GitLab merge request annotations

## Related Concepts

- [ExUnit](@/glossary/exunit.md) - Test framework that generates coverage data
- [Clean Run](@/glossary/clean-run.md) - Zero-warning standard including coverage requirements
- [QDP](@/glossary/qdp.md) - Quality debt system tracking insufficient coverage
- [Property-Based Testing](@/glossary/property-based-testing.md) - Generative testing for higher effective coverage
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis complementing runtime coverage
- [Typespec](@/glossary/typespec.md) - Type annotations enabling compile-time verification
- [Mix](@/glossary/mix.md) - Build tool running coverage via `mix test --cover`
- [BEAM](@/glossary/beam.md) - VM whose bytecode is instrumented for coverage
- [Immutability](@/glossary/immutability.md) - Data model simplifying test isolation
- [Pattern Matching](@/glossary/pattern-matching.md) - Clause coverage for multi-clause functions

## See Also

- [Architecture](@/architecture/_index.md) - Platform quality and testing architecture
- [Technologies](@/technologies/_index.md) - Testing tools and coverage infrastructure

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)