# Social Test Support

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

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
```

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
```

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
```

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