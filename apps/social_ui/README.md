# Social UI
## Abstract

[PROMPT: Describe this application.]



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**UI components for social media dashboards, analytics displays, and monitoring interfaces.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Web](../prismatic_web/README.md)** - Main web application

---

## Overview

`social_ui` provides specialized LiveView components and UI elements for displaying social media data, analytics, and monitoring interfaces within the Prismatic Platform web interface.

## Key Features

- **Dashboard Components** - Social analytics widgets
- **Feed Views** - Social feed displays
- **Analytics Charts** - Engagement visualizations
- **Profile Cards** - Social profile displays
- **Timeline Views** - Activity timelines

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_ui, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# In LiveView
def render(assigns) do
  ~H"""
  <SocialUI.Dashboard>
    <SocialUI.FeedComponent feed={@feed} />
    <SocialUI.AnalyticsChart data={@analytics} />
  </SocialUI.Dashboard>
  """
end
```text

## Components

- Feed viewer with infinite scroll
- Engagement metrics display
- Sentiment indicators
- Platform icons and badges
- Timeline visualization

## Configuration

```elixir
config :social_ui,
  theme: :light,
  default_page_size: 25
```elixir


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/social_ui
mix test
```

## AIAD Integration

### Related Agents
- **[ui-specialist](.aiad/agents/)** - UI development expertise
- **[social-dashboard-coordinator](.aiad/agents/)** - Social dashboard management

### Related Commands
- **/svihadlo** - Rapid UI feature implementation
- **/ui-enhance** - UX improvement

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Web](../prismatic_web/README.md)** - Main web application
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
