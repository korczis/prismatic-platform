+++
title = "Mock"
weight = 50
[extra]
description = "A mock is a test double that simulates the behavior of a real dependency by providing pre-programmed responses and recording interactions, enabling isolated unit testing but often masking integration issues -- the Prismatic Platform forbids mocks in production code"
category = "quality"
related_terms = ["property-test", "mutation-testing", "quality-floor", "behaviour"]
tags = ["glossary", "mock", "testing", "test-double", "isolation", "forbidden-pattern", "quality"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "11 min"
difficulty = "intermediate"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "The Prismatic Platform enforces a zero-mocks-in-production-code policy, preferring behaviour-based dependency injection and real implementations over simulated test doubles"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["mock", "test double", "mocking", "Mox", "test isolation", "fake", "stub", "forbidden pattern", "dependency injection"]
image = "/images/sections/glossary.png"
image_alt = "Mock - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture", "quality-floor"]
+++

## Definition

A mock is a test double -- an object or module that replaces a real dependency during testing with a controlled substitute that returns pre-programmed responses and optionally records how it was called. Mocks enable isolated unit testing by decoupling the code under test from its dependencies: a test for a service that calls an external API can use a mock API client that returns predictable responses without network access. This isolation makes tests faster, more deterministic, and independent of external system availability.

However, mocks carry significant risks. They can diverge from real implementation behavior, creating tests that pass against mocks but fail against real dependencies ("mock drift"). They couple tests to implementation details (verifying that specific methods were called in specific order) rather than behavior (verifying that the output is correct). Over-reliance on mocks can produce test suites with high coverage but low confidence -- tests that verify interactions with fakes rather than correctness of behavior.

## Technical Deep Dive

In the Elixir ecosystem, Mox is the standard mocking library. It requires that mocked dependencies are defined as behaviours -- modules that declare callback specifications but no default implementation. This "mock only what you own" principle (via Jose Valim) ensures that mock boundaries align with architectural boundaries. A test module defines `Mox.defmock(MockHTTPClient, for: HTTPClient.Behaviour)`, then configures expectations: `expect(MockHTTPClient, :get, fn url -> {:ok, %{status: 200}} end)`.

Alternative test double strategies include: **fakes** (simplified implementations that work but take shortcuts, e.g., an in-memory database), **stubs** (objects that return fixed responses without recording calls), and **spies** (wrappers around real implementations that record calls while delegating to the real code). Each serves different testing needs, and the choice should be driven by what the test needs to verify.

The fundamental critique of mocking (articulated in "Mocks Aren't Stubs" by Martin Fowler and in the testing literature) is that mocks verify interactions (how code communicates with dependencies) while assertions verify outcomes (what code produces). Interaction testing is brittle: refactoring that changes how a result is computed (but not what result is produced) breaks mock-based tests unnecessarily.

## Usage in Prismatic Platform

The Prismatic Platform's Forbidden Patterns Enforcement explicitly blocks `Mox.defmock` in production code (`lib/` directories). The pre-commit pipeline (Phase 8) scans for mock-related patterns and rejects commits that introduce them outside test directories. This policy reflects the platform's NO MERCY doctrine: production code must use real implementations, not simulated substitutes.

Instead of mocks, the platform uses three approved patterns. First, **behaviour-based injection**: modules depend on behaviour specifications, and the real implementation is configured via application environment or function parameters. Second, **real lightweight implementations**: for external APIs, the platform provides sandbox modules that hit real test endpoints rather than simulated responses. Third, **property-based testing**: StreamData generators exercise code with hundreds of random inputs, providing stronger guarantees than mock-based scenario tests.

In test code (`test/` directories), Mox usage is permitted for testing modules that interact with external systems where real integration would be impractical (third-party OSINT APIs with rate limits, payment processors). But even in tests, the platform prefers contract tests that verify the mock's behaviour specification matches the real implementation's actual behavior.

## Code Examples

```elixir
# APPROVED PATTERN: Behaviour-based dependency injection (no mocks needed)
defmodule PrismaticOsintCore.HTTPClient.Behaviour do
  @callback get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @callback post(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticOsintCore.HTTPClient.Tesla do
  @behaviour PrismaticOsintCore.HTTPClient.Behaviour

  @impl true
  def get(url, opts \\ []) do
    Tesla.get(url, opts)
  end

  @impl true
  def post(url, body, opts \\ []) do
    Tesla.post(url, body, opts)
  end
end

# In application config - swap implementations without mocks
# config/config.exs:  config :prismatic_osint_core, http_client: HTTPClient.Tesla
# config/test.exs:    config :prismatic_osint_core, http_client: HTTPClient.Sandbox

# FORBIDDEN PATTERN in lib/ (caught by pre-commit Phase 8):
# Mox.defmock(MockHTTPClient, for: HTTPClient.Behaviour)

# PERMITTED in test/ only:
defmodule PrismaticOsintCoreTest.AdapterTest do
  use ExUnit.Case
  import Mox

  setup :verify_on_exit!

  test "adapter handles API error responses" do
    expect(MockHTTPClient, :get, fn _url, _opts ->
      {:ok, %{status: 500, body: "Internal Server Error"}}
    end)

    assert {:error, :api_error} = SomeAdapter.search(%{query: "test"})
  end
end
```

## Best Practices

Use behaviour-based dependency injection as the primary mechanism for swappable dependencies -- this enables testing without mocks while maintaining clean architecture. When mocks are necessary in tests, mock only at architectural boundaries (HTTP clients, database adapters), never at internal module boundaries. Verify mock expectations with `verify_on_exit!` to ensure expected calls actually occur. Write contract tests that verify mock specifications match real implementation behavior. Prefer property-based tests over mock-based scenario tests for pure functions. Never mock time -- use a `Clock` behaviour with a real implementation and a controllable test implementation.

## Related Terms

- **Property Test** -- testing approach preferred over mocking
- **Mutation Testing** -- test quality assessment that reveals mock-masking issues
- **Quality Floor** -- quality standard that forbids production mocks

## See Also

- [Architecture](/architecture/) -- dependency injection architecture
- [Capabilities](/capabilities/) -- testing capabilities and strategies

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
