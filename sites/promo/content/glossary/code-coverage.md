+++
title = "Code Coverage"
weight = 11
[extra]
category = "quality"
description = "Measurement of which code lines and branches are exercised by the test suite, enforced at 100% for all new code."
related_terms = ["exunit", "quality-gates", "no-mercy", "qdp"]
+++

## Definition

Code Coverage is a metric measuring the percentage of source code lines, branches, and functions exercised during test execution. In Elixir, `mix test --cover` uses Erlang's `:cover` module to instrument compiled code and report which lines were executed. Coverage reports identify untested code paths, dead code, and areas requiring additional test cases.

Coverage is expressed as a percentage -- 100% line coverage means every line was executed at least once during testing.

## Context in Prismatic

The Prismatic Platform enforces 100% code coverage for all new code as part of the NO MERCY doctrine. Coverage is measured via `mix test --cover` and enforced through quality gates and CI/CD pipelines. The platform's 5,532 test files achieve comprehensive coverage across all 90 umbrella apps. Coverage reports are used by the Quality Floor Guardian to detect regressions and by session protocols to validate that every change is fully tested.

## Key Characteristics

- **Line Coverage**: Percentage of source lines executed during testing
- **Branch Coverage**: Percentage of conditional branches (if/case/cond) tested
- **100% Target**: NO MERCY doctrine requires complete coverage for new code
- **CI Enforcement**: Coverage reports generated and validated in GitLab CI pipeline

## Related Terms

- [ExUnit](@/glossary/exunit.md) - Test framework generating coverage data
- [Quality Gates](@/glossary/quality-gates.md) - Enforcement system requiring coverage thresholds
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine mandating 100% coverage
- [QDP](@/glossary/qdp.md) - Quality debt includes insufficient coverage

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
