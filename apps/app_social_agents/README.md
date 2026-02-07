# Social Agents

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Specialized agents for social media monitoring, analysis, and automation across multiple platforms.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Social Core](../social_core/README.md)** - Core social utilities

---

## Overview

`social_agents` provides specialized agents for social media operations, including platform-specific monitoring, content analysis, sentiment tracking, and automation capabilities.

## Supported Platforms

- Twitter/X
- LinkedIn
- Facebook
- Instagram
- Reddit
- TikTok

## Key Features

- **Platform Agents** - Specialized agents per social network
- **Content Analysis** - Analyze posts and engagement
- **Sentiment Analysis** - Track sentiment trends
- **Influencer Tracking** - Monitor key accounts
- **Automation** - Scheduled social actions

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_agents, in_umbrella: true}
```

### Basic Usage

```elixir
# Start monitoring agent
{:ok, agent} = SocialAgents.start_agent(:twitter, %{
  keywords: ["elixir", "phoenix"],
  callback: &handle_tweet/1
})

# Analyze profile
{:ok, profile} = SocialAgents.analyze_profile(:linkedin, "john-doe")

# Track sentiment
{:ok, sentiment} = SocialAgents.track_sentiment(:twitter, "brand_name")
```

## Configuration

```elixir
config :social_agents,
  twitter_api_key: System.get_env("TWITTER_API_KEY"),
  linkedin_api_key: System.get_env("LINKEDIN_API_KEY"),
  rate_limit: {100, :minute}
```

## Testing

```bash
cd apps/social_agents
mix test
```

## AIAD Integration

### Related Agents
- **[twitter-specialist](.aiad/agents/)** - Twitter/X operations
- **[linkedin-specialist](.aiad/agents/)** - LinkedIn operations
- **[facebook-specialist](.aiad/agents/)** - Facebook operations
- **[social-sentiment-analyzer](.aiad/agents/)** - Sentiment analysis

### Related Commands
- **/investigate** - Investigation coordination
- **/osint-engines** - OSINT engine management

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