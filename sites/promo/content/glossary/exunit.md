+++
title = "ExUnit"
weight = 11
[extra]
category = "quality"
description = "Elixir's built-in test framework providing assertions, async test execution, doctests, and comprehensive test organization."
related_terms = ["property-based-testing", "code-coverage", "qdp", "no-mercy", "mix"]
+++

## Definition

ExUnit is Elixir's built-in unit testing framework, included in the standard library. It provides test case organization, rich assertions, setup/teardown callbacks, async test execution, doctests (tests embedded in documentation), and tag-based test filtering. ExUnit runs via `mix test` and supports code coverage reporting, failure formatting, and integration with CI/CD systems.

ExUnit tests follow the Arrange-Act-Assert pattern and support both synchronous and asynchronous execution modes.

## Context in Prismatic

The Prismatic Platform has 5,532 test files running through ExUnit. The NO MERCY doctrine mandates 100% test coverage for all new code, with mandatory regression tests for every bug fix. ExUnit is configured with `--warnings-as-errors` to catch test-time warnings. The platform uses ExUnit's async mode extensively for parallel test execution, and contract tests validate adapter compliance through shared test modules (`PrismaticStorage.AdapterContractTest`).

## Key Characteristics

- **Async Execution**: Tests in independent modules run concurrently
- **Doctests**: Executable code examples embedded in `@doc` annotations
- **Setup Callbacks**: `setup` and `setup_all` for test fixture management
- **Tag Filtering**: `@tag` attributes enable selective test execution

## Related Terms

- [Property-Based Testing](@/glossary/property-based-testing.md) - Complementary testing approach
- [Code Coverage](@/glossary/code-coverage.md) - Coverage measurement via `mix test --cover`
- [QDP](@/glossary/qdp.md) - Quality metric requiring comprehensive tests
- [NO MERCY](@/glossary/no-mercy.md) - Doctrine demanding 100% test coverage

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
