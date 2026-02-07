# Social FB

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Facebook and Meta platform integration for social intelligence and monitoring.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Social Core](../social_core/README.md)** - Core social utilities

---

## Overview

`social_fb` provides comprehensive Facebook and Meta platform integration, enabling page monitoring, group analysis, ad intelligence, and marketplace tracking for OSINT investigations.

## Key Features

- **Page Monitoring** - Track Facebook pages
- **Group Analysis** - Monitor group activity
- **Ad Intelligence** - Analyze ad campaigns
- **Event Tracking** - Monitor events
- **Marketplace Monitoring** - Track listings

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_fb, in_umbrella: true}
```

### Basic Usage

```elixir
# Monitor page
{:ok, posts} = SocialFb.get_page_posts("page_id")

# Search ad library
{:ok, ads} = SocialFb.search_ads(%{
  search_terms: "competitor",
  country: "US"
})

# Monitor group
{:ok, activity} = SocialFb.monitor_group("group_id")

# Get page insights
{:ok, insights} = SocialFb.get_insights("page_id")
```

## API Access

- Graph API (authenticated)
- Ad Library API (public)
- Browser automation (fallback)

## Configuration

```elixir
config :social_fb,
  app_id: System.get_env("FB_APP_ID"),
  app_secret: System.get_env("FB_APP_SECRET"),
  access_token: System.get_env("FB_ACCESS_TOKEN")
```

## Testing

```bash
cd apps/social_fb
mix test
```

## AIAD Integration

### Related Agents
- **[facebook-specialist](.aiad/agents/)** - Facebook operations expertise
- **[social-media-osint-specialist](.aiad/agents/)** - Social media OSINT

### Related Commands
- **/investigate** - Investigation coordination
- **/email-osint** - Email-to-profile investigations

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