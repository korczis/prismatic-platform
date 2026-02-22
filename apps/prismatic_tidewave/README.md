# Prismatic Tidewave
## Abstract

[PROMPT: Describe this application.]



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Tidewave debugging and development framework integration for enhanced Phoenix application development.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Web](../prismatic_web/README.md)** - Phoenix web application

---

## Overview

`prismatic_tidewave` integrates with the Tidewave debugging framework to provide enhanced development and debugging capabilities for Phoenix applications within the Prismatic Platform.

## Key Features

- **Debug Integration** - Enhanced Phoenix debugging
- **Hot Reload** - Code hot reloading support
- **State Inspection** - Runtime state debugging
- **Request Tracing** - HTTP request tracking
- **Development Tools** - Development utilities

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_tidewave, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# Enable debug mode
PrismaticTidewave.enable_debug()

# Trace a request
PrismaticTidewave.trace_request(conn)

# Inspect state
PrismaticTidewave.inspect_state(pid)
```text

## Features

- LiveView debugging
- Phoenix channel inspection
- Ecto query analysis
- Memory profiling

## Configuration

```elixir
config :prismatic_tidewave,
  enabled: Mix.env() == :dev,
  port: 4001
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
cd apps/prismatic_tidewave
mix test
```

## AIAD Integration

### Related Agents
- **[debug-specialist](.aiad/agents/)** - Debugging expertise
- **[phoenix-coordinator](.aiad/agents/)** - Phoenix development

### Related Commands
- **/fix** - Bug fixing command
- **/debug-investigation** - Debug investigation

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Web](../prismatic_web/README.md)** - Phoenix application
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
