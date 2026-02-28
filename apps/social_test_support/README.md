# Social Test Support
## Abstract

[PROMPT: Describe this application.]



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Testing utilities, mocks, and fixtures for testing social media integrations.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Social Core](../social_core/README.md)** - Core social utilities

---

## Overview

`social_test_support` provides comprehensive testing infrastructure for social media integrations, including mock servers, test data fixtures, VCR recording capabilities, and common test utilities.

## Key Features

- **Mock Servers** - Fake API endpoints
- **Fixtures** - Sample social data
- **Test Helpers** - Common test utilities
- **VCR Recording** - Record and replay API calls

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_test_support, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# In test setup
use SocialTestSupport

setup do
  # Start mock server
  {:ok, mock} = SocialTestSupport.start_mock(:twitter)

  # Load fixtures
  tweets = SocialTestSupport.Fixtures.load(:tweets)

  {:ok, mock: mock, tweets: tweets}
end

test "fetches tweets", %{mock: mock} do
  # Configure mock response
  SocialTestSupport.Mocks.expect(mock, :search, fn _query ->
    {:ok, [%{id: "1", text: "Test tweet"}]}
  end)

  # Test your code
  {:ok, results} = MyModule.search_tweets("test")
  assert length(results) == 1
end
```text

## Fixtures Available

- Sample tweets
- LinkedIn profiles
- Facebook posts
- Instagram media
- User accounts

## Configuration

```elixir
config :social_test_support,
  fixtures_path: "test/fixtures",
  vcr_enabled: true
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/social_test_support
mix test
```

## AIAD Integration

### Related Agents
- **[test-specialist](.aiad/agents/)** - Testing expertise
- **[mock-data-coordinator](.aiad/agents/)** - Test data management

### Related Commands
- **/test** - Test execution command

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Social Core](../social_core/README.md)** - Core utilities
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
