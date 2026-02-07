# Social Core

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Core utilities and abstractions for social media integration across the Prismatic Platform.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Social Agents](../social_agents/README.md)** - Social media agents

---

## Overview

`social_core` provides core utilities and abstractions for social media integration, including common data models, authentication handling, and rate limiting functionality.

## Key Features

- **Common Abstractions** - Shared types and protocols
- **Rate Limiting** - Unified rate limit handling
- **Authentication** - OAuth and API key management
- **Data Models** - Common social data structures
- **Utilities** - Shared helper functions

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_core, in_umbrella: true}
```

### Basic Usage

```elixir
# Authenticate with platform
{:ok, auth} = SocialCore.Auth.authenticate(:twitter, credentials)

# Check rate limits
{:ok, remaining} = SocialCore.RateLimiter.check(:twitter, :search)

# Normalize post data
normalized = SocialCore.Normalizer.normalize_post(platform, raw_post)
```

## Common Types

```elixir
# Social post
%SocialCore.Types.Post{
  id: "123",
  platform: :twitter,
  content: "Hello world",
  author: %SocialCore.Types.Author{},
  engagement: %{likes: 10, shares: 5}
}
```

## Configuration

```elixir
config :social_core,
  default_timeout: 30_000,
  retry_attempts: 3
```

## Testing

```bash
cd apps/social_core
mix test
```

## AIAD Integration

### Related Agents
- **[social-media-coordinator](.aiad/agents/)** - Social media coordination
- **[osint-social-specialist](.aiad/agents/)** - Social OSINT operations

### Related Commands
- **/investigate** - Investigation coordination

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Social Agents](../social_agents/README.md)** - Social media agents
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*