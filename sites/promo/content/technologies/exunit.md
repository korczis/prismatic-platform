+++
title = "ExUnit"
weight = 62
[extra]
category = "testing"
description = "Built-in test framework for Elixir with async support, doctests, and comprehensive assertion library"
url = "https://hexdocs.pm/ex_unit/"
version = "Built-in"
icon = "exunit"
color = "green"
+++

## Overview

ExUnit is [Elixir](@/glossary/elixir.md)'s built-in testing framework and the foundation of the Prismatic Platform's comprehensive test suite spanning 5,532 test files. ExUnit provides async test execution, rich assertions, setup/teardown callbacks, test tagging, and doctest support -- all the tools needed for the platform's 100% test coverage mandate.

The Prismatic Platform uses ExUnit for unit tests, integration tests, property-based tests, and contract tests across all 90 applications. The platform's test suite runs in parallel by default, leveraging the [BEAM](@/glossary/beam.md)'s concurrency to execute thousands of tests in seconds. Database tests use [Ecto](@/glossary/ecto.md)'s SQL Sandbox for isolation, enabling concurrent database tests without data leaks.

ExUnit's describe blocks, tags, and setup callbacks enable structured test organization that mirrors the platform's module hierarchy, making it straightforward to find and maintain tests alongside their corresponding implementation code.

## Key Features

- **Async Testing**: Concurrent test execution across CPU cores
- **Rich Assertions**: [Pattern matching](@/glossary/pattern-matching.md), exception, and delta assertions
- **Setup/Teardown**: Module and test-level setup callbacks
- **Doctests**: Test examples embedded in documentation
- **Tags**: Test categorization and selective execution
- **Capture IO**: Standard output and log capture for assertion

## Platform Integration

ExUnit tests cover all platform modules with strict coverage requirements.

```elixir
defmodule PrismaticPerimeter.SecurityRatingTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeter.SecurityRating

  describe "compute_rating/1" do
    test "returns A grade for scores above 850" do
      assessment = %{
        ssl_score: 95,
        header_score: 90,
        vulnerability_score: 98,
        compliance_score: 92
      }

      assert {:ok, %{grade: :A, score: score}} = SecurityRating.compute_rating(assessment)
      assert score >= 850
    end

    test "returns F grade for critical vulnerabilities" do
      assessment = %{critical_vulns: 3, ssl_score: 0}

      assert {:ok, %{grade: :F, score: score}} = SecurityRating.compute_rating(assessment)
      assert score < 400
    end
  end
end
```

## Configuration

```elixir
# test/test_helper.exs
ExUnit.start(capture_log: true, exclude: [:slow, :integration])

# mix.exs test configuration
def project do
  [
    test_coverage: [tool: ExCoveralls],
    preferred_cli_env: [
      coveralls: :test,
      "coveralls.html": :test
    ]
  ]
end
```

## Related Technologies

- [Dialyzer](@/technologies/dialyzer.md) - Static analysis complement
- [Credo](@/technologies/credo.md) - Code quality complement
- [Mix](@/technologies/mix.md) - Test runner and build tool

## Related Apps

- All 90 Prismatic Platform applications use ExUnit testing
