+++
title = "QDP"
weight = 11
[extra]
category = "quality"
description = "Quality Debt Points - metric tracking code quality issues where each violation counts as debt. Current platform total: 0 QDP (complete elimination)."
acronym = "QDP"
related_terms = ["cascade", "cascade-pattern", "clean-run", "autoheal", "autoevolve", "code-coverage", "typespec", "dialyzer", "qdp"]
+++

## Definition

QDP (Quality Debt Points) is the Prismatic Platform's quantitative metric for tracking code quality debt. Each quality violation -- a missing [typespec](@/glossary/typespec.md), an unsafe map access, a `length() > 0` anti-pattern, a missing `@impl` annotation, a compilation warning, a [Credo](@/glossary/clean-run.md) violation -- counts as one or more QDP depending on severity. The metric provides a single numeric score representing the total accumulated quality debt in the codebase, making quality debt visible, measurable, and actionable.

QDP is modeled after financial technical debt: each violation represents a "loan" taken from code quality that must eventually be "repaid." Unlike financial debt, quality debt compounds silently -- a missing typespec today means a type error tomorrow, a missing `@impl` annotation means a callback regression next week, an unsafe map access means a production crash next month. QDP quantifies this accumulated risk as a single number, enabling data-driven quality management and trend analysis.

The Prismatic Platform's current QDP count is **0**, representing complete elimination of all tracked quality debt categories across all 89 umbrella applications and approximately 2.8 million lines of code. This achievement was accomplished through the systematic application of [CASCADE](@/glossary/cascade-pattern.md) patterns, which eliminated 905 QDP in a structured, measurable campaign. The zero-QDP state is now enforced through pre-commit hooks, CI/CD gates, and the Quality Floor Guardian -- making it impossible to introduce new quality debt without explicit acknowledgment.

## QDP Scoring Methodology

Each quality domain contributes QDP according to violation severity and impact:

| Severity | QDP per Violation | Examples |
|----------|------------------|---------|
| **Critical (P0)** | 5 QDP | Unsafe map access in production path, memory leak pattern |
| **High (P1)** | 3 QDP | Missing typespec on public function, compilation warning |
| **Medium (P2)** | 2 QDP | Missing @impl annotation, Credo complexity violation |
| **Low (P3)** | 1 QDP | Style violation, minor Credo issue, TODO without context |

## Quality Domains (All at 0 Violations)

The 13 quality domains tracked by QDP cover the complete spectrum of code quality:

| Domain | What It Tracks | Detection Method | QDP Impact |
|--------|----------------|-----------------|-----------|
| **[Dialyzer](@/glossary/dialyzer.md)** | Type system violations | Static analysis (Dialyzer) | Critical/High |
| **Credo** | Code style and complexity | Credo analyzer (`--strict`) | Medium/Low |
| **Compilation** | Compiler warnings | `--warnings-as-errors` | High |
| **DateTime Precision** | Incorrect time handling | Pattern detection | Medium |
| **Guard Functions** | Missing or incorrect guards | AST analysis | Medium |
| **@impl Coverage** | Missing implementation annotations | Module analysis (709 checked) | Medium |
| **Memory Safety** | Potential memory leaks | Pattern detection | Critical |
| **Performance** | O(n) where O(1) is possible | Pattern detection (90-250x speedup potential) | High |
| **Regression Prevention** | Missing regression tests | Test coverage analysis | High |
| **Timing Patterns** | `Process.sleep` anti-patterns | AST pattern matching | Medium |
| **TODO Management** | Outstanding TODOs/FIXMEs | Comment scanning | Low |
| **[Typespec](@/glossary/typespec.md) Coverage** | Missing @spec annotations | Module introspection | High |
| **Unsafe Map Access** | `map.key` instead of `Map.get` | AST pattern matching | Critical |

## The 905 QDP Elimination Campaign

The elimination of 905 QDP represents one of the platform's signature quality achievements. The campaign used CASCADE patterns -- systematic, category-by-category elimination with verification at each stage:

| CASCADE Pattern | QDP Eliminated | Description |
|----------------|---------------|-------------|
| **Type Mismatch** | ~200 QDP | Resolved Dialyzer warnings across all apps |
| **Dead Code** | ~150 QDP | Removed unreachable code and unused functions |
| **Empty Check** | ~180 QDP | Replaced `length() > 0` with proper empty checks |
| **Timer Replacement** | ~75 QDP | Replaced `Process.sleep` with proper timer patterns |
| **Nuclear Cache** | ~100 QDP | Fixed stale cache patterns in _build directory |
| **Other Patterns** | ~200 QDP | Typespec additions, @impl annotations, guard fixes |

```
QDP Timeline:
905 QDP ----[CASCADE Phase 1]----> 600 QDP
600 QDP ----[CASCADE Phase 2]----> 300 QDP
300 QDP ----[CASCADE Phase 3]----> 100 QDP
100 QDP ----[CASCADE Phase 4]---->  25 QDP
 25 QDP ----[Final Sprint]------->   0 QDP (COMPLETE ELIMINATION)
```

## Enforcement Infrastructure

QDP is enforced at multiple levels, making quality regression effectively impossible:

| Enforcement Layer | Mechanism | Trigger |
|------------------|-----------|---------|
| **Pre-commit hooks** | `.githooks/pre-commit-quality-protection` | Every `git commit` |
| **CI/CD pipeline** | `mix quality.gates` in GitLab CI | Every merge request |
| **Quality Floor Guardian** | `prismatic_safety/quality_floor_guardian.ex` | Continuous monitoring |
| **Session protocols** | QDP quota per Claude session | Every development session |
| **[Autoheal](@/glossary/autoheal.md)** | `mix autoheal.cycle` | Automatic on regression |
| **[Autoevolve](@/glossary/autoevolve.md)** | `mix autoevolve.mega` | Session end protocol |

### Quality Gate Check Flow

```elixir
# mix quality.gates executes this check sequence
defmodule QualityGates do
  def check do
    results = [
      {:compilation, check_compilation()},
      {:dialyzer, check_dialyzer()},
      {:credo, check_credo()},
      {:typespecs, check_typespecs()},
      {:impl_coverage, check_impl_coverage()},
      {:memory_safety, check_memory_safety()},
      {:unsafe_map_access, check_unsafe_map_access()},
      {:timing_patterns, check_timing_patterns()},
      {:todo_management, check_todo_management()},
      {:datetime_precision, check_datetime_precision()},
      {:guard_functions, check_guard_functions()},
      {:performance, check_performance()},
      {:regression_prevention, check_regression_prevention()}
    ]

    qdp = Enum.reduce(results, 0, fn {_domain, count}, acc -> acc + count end)

    if qdp > 0 do
      {:error, "QDP: #{qdp} violations detected", results}
    else
      {:ok, "QDP: 0 - all quality gates passed"}
    end
  end
end
```

## QDP and the NO MERCY Doctrine

QDP enforcement is a core expression of the [NO MERCY, NO DOUBTS](@/glossary/clean-run.md) doctrine:

| Doctrine Principle | QDP Expression |
|-------------------|---------------|
| **Zero Tolerance** | QDP must be 0; any non-zero QDP blocks commits |
| **Complete Execution** | All 13 domains checked; no partial quality assessment |
| **Quality First** | Quality gates run before any merge is allowed |
| **No Excuses** | QDP violations must be fixed immediately, not deferred |
| **100% Test Coverage** | Missing tests count as QDP |
| **Zero Stubs** | Placeholder code counts as QDP |
| **Production-Ready** | Every commit must maintain 0 QDP |

## Quality DNA Integration

QDP state is persisted across sessions through the Quality DNA system:

```json
{
  "quality_score": 100,
  "qdp_total": 0,
  "domains": {
    "dialyzer": {"violations": 0, "trend": "stable"},
    "credo": {"violations": 0, "trend": "stable"},
    "compilation": {"violations": 0, "trend": "stable"},
    "typespecs": {"violations": 0, "trend": "stable"}
  },
  "last_updated": "2026-02-14T10:30:00Z",
  "session_count": 42
}
```

## Comparison with Industry Approaches

| Approach | Scope | Enforcement | Granularity |
|----------|-------|-------------|-------------|
| **QDP (Prismatic)** | 13 quality domains, all code | Pre-commit + CI + Guardian | Per-violation scoring |
| **SonarQube** | Code smells, bugs, vulnerabilities | CI integration | Issue severity |
| **Code Climate** | Maintainability, test coverage | GitHub integration | GPA-style scoring |
| **Coveralls** | Test coverage only | CI integration | Coverage percentage |
| **Technical Debt Ratio** | Estimated time to fix all issues | Advisory only | Time-based estimate |

QDP differs from these approaches in its enforcement model: it is not advisory. It is a hard gate that blocks code from reaching the repository when violations exist. This is the practical expression of the NO MERCY doctrine.

## Related Terms

- [CASCADE](@/glossary/cascade.md) - Systematic methodology that eliminated 905 QDP
- [Clean Run](@/glossary/clean-run.md) - Zero-warning compilation as a QDP enforcement mechanism
- [Autoheal](@/glossary/autoheal.md) - Automatic healing triggered by QDP regression
- [Autoevolve](@/glossary/autoevolve.md) - Platform evolution driven by QDP trend analysis
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool detecting type-level QDP violations
- [Typespec](@/glossary/typespec.md) - Type specifications whose absence contributes to QDP
- [Code Coverage](@/glossary/code-coverage.md) - Test coverage metrics contributing to QDP assessment
- [Property-Based Testing](@/glossary/property-based-testing.md) - Testing approach that reduces QDP through exhaustive verification
- [Metrics](@/glossary/metrics.md) - QDP as a quantitative metric in the observability stack
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification system ensuring quality claim integrity

## See Also

- [Architecture](@/architecture/_index.md) - Platform quality architecture and enforcement
- [Capabilities](@/capabilities/_index.md) - Quality management capabilities
- [Technologies](@/technologies/_index.md) - Static analysis and quality tooling

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)