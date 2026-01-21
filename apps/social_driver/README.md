# Social Driver

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Browser-based automation for social media platforms requiring authenticated access.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Browser](../prismatic_browser/README.md)** - Browser automation framework

---

## Overview

`social_driver` provides browser-based automation for social media platforms that lack official APIs or require authenticated user sessions for data extraction and interaction.

## Key Features

- **Browser Automation** - Headless browser control
- **Login Management** - Session and credential handling
- **Data Extraction** - Scrape social content
- **Action Automation** - Like, follow, post automation
- **Anti-Detection** - Avoid platform detection

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_driver, in_umbrella: true}
```

### Basic Usage

```elixir
# Start browser session
{:ok, session} = SocialDriver.start_session(:instagram)

# Login
:ok = SocialDriver.login(session, credentials)

# Extract profile data
{:ok, profile} = SocialDriver.extract_profile(session, "username")

# Perform action
:ok = SocialDriver.follow(session, "username")

# Close session
:ok = SocialDriver.close_session(session)
```

## Anti-Detection Features

- Human-like delays
- Mouse movement simulation
- Random scroll patterns
- Fingerprint randomization

## Configuration

```elixir
config :social_driver,
  browser: :chromium,
  headless: true,
  human_delay: {500, 2000}
```

## Testing

```bash
cd apps/social_driver
mix test
```

## AIAD Integration

### Related Agents
- **[browser-automation-specialist](.aiad/agents/)** - Browser automation expertise
- **[social-scraper-agent](.aiad/agents/)** - Social media scraping

### Related Commands
- **/investigate** - Investigation coordination

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Browser](../prismatic_browser/README.md)** - Browser framework
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*