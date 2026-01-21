# Prismatic Hawkeye Web

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Hawkeye Visitor Intelligence Web Application**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[Hawkeye Domain](../prismatic_hawkeye/README.md)** - Domain logic
- **[HAWKEYE Scope](/HAWKEYE_SCOPE.md)** - Governance rules

---

## Overview

`prismatic_hawkeye_web` is the dedicated OTP web application for Hawkeye's user interface and HTTP endpoints. This application is deliberately isolated from `prismatic_web` to enable independent deployment, scaling, and product-focused web architecture.

## Purpose

This application provides:
- Landing page and authentication interface
- Real-time visitor analytics dashboards
- Session replay and visitor tracking UI
- Privacy-compliant visitor intelligence interface
- Billing and subscription management web UI
- Dedicated HTTP endpoint with separate session namespace

## Architecture

**Status**: Skeleton/Placeholder (v0.1.0)

This is a minimal OTP web application skeleton created as the foundation for Hawkeye web isolation. It establishes clear architectural boundaries without affecting existing functionality.

### Current Components (All Placeholders)

- `PrismaticHawkeyeWeb` - Main web module with Phoenix helpers
- `PrismaticHawkeyeWeb.Application` - Supervision tree (empty children)
- `PrismaticHawkeyeWeb.Endpoint` - Placeholder endpoint (no port binding yet)
- `PrismaticHawkeyeWeb.Router` - Placeholder router (no routes migrated yet)
- `PrismaticHawkeyeWeb.CoreComponents` - Placeholder UI components
- `PrismaticHawkeyeWeb.Layouts` - Placeholder HTML layouts


## NO Runtime Impact

**IMPORTANT**: This app currently serves NO HTTP requests and binds to NO ports. It exists solely to establish the OTP application boundary. All existing Hawkeye functionality continues through `prismatic_web`.

## Dependencies

Minimal Phoenix dependencies consistent with umbrella:
- `phoenix` ~> 1.8.1
- `phoenix_live_view` ~> 1.1.0
- `phoenix_html` ~> 4.1
- `jason` ~> 1.2
- `prismatic_hawkeye` (domain app dependency)


## Usage

This app starts automatically as part of the umbrella application but performs no HTTP operations. No manual interaction required.

## Testing

Basic test suite validates placeholder modules:

```bash
cd apps/prismatic_hawkeye_web && mix test
```

Tests verify:
- Module compilation
- Placeholder function responses
- Basic application structure


## Related Apps

- `prismatic_hawkeye` - Domain logic (created previously)
- `prismatic_web` - Main web application (currently serves Hawkeye routes)
- `prismatic` - Main application (contains Hawkeye business logic)

## AIAD Integration

### Related Agents
- **[visitor-intelligence-specialist](.aiad/agents/)** - Visitor analytics expertise
- **[hawkeye-web-coordinator](.aiad/agents/)** - Web layer coordination

### Related Commands
- **/svihadlo** - Rapid UI feature implementation
- **/ui-enhance** - UX improvements

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **GDPR Compliance** - Privacy-first visitor intelligence
- **TailwindCSS-First** - Flowbite design system

## Links

- **[Hawkeye Domain](../prismatic_hawkeye/README.md)** - Domain logic
- **[HAWKEYE Scope](/HAWKEYE_SCOPE.md)** - Governance rules
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade Visitor Intelligence*

## Labels

hawkeye, web, architecture, safe