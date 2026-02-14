+++
title = "Prismatic Credo"
weight = 77
[extra]
icon = "check-circle"
color = "green"
description = "Enhanced Credo integration with custom checks and quality rule management"
category = "DevOps"
files = "70"
status = "Production"
+++

## Overview

Prismatic [Credo](@/glossary/credo.md) provides enhanced Credo integration with custom quality checks specific to the Prismatic Platform. It extends the standard Credo linter with platform-specific rules, enforces coding standards across all 90+ [umbrella application](@/glossary/umbrella-application.md)s, and manages the evolution of quality rules as the platform grows. Where stock Credo catches generic [Elixir](@/glossary/elixir.md) anti-patterns, Prismatic Credo enforces the architectural decisions and [OTP](@/glossary/otp.md) conventions that define the platform's [NO MERCY NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine.

The module currently ships 28 custom checks covering areas that standard Credo does not address: [supervision tree](@/glossary/supervision-tree.md) topology, storage adapter [protocol](@/glossary/protocol.md) compliance, NABLA axiom annotation requirements, and naming conventions specific to the [AIAD](@/glossary/aiad.md) agent framework. Each check includes a detailed explanation and suggested fix, making it actionable rather than merely informative.

Prismatic Credo also manages rule evolution over time. As the platform introduces new patterns -- such as the transition from manual process registration to the `PrismaticSupervisor` dynamic [registry](@/glossary/registry-otp.md) -- Credo rules are versioned and updated to enforce the new standard while providing a grace period for migration of existing code.

## Architecture

The module wraps Credo's plugin architecture with a `PrismaticCredo.CheckRegistry` [GenServer](@/glossary/genserver.md) that maintains the active set of checks, their priorities, and per-application overrides. Checks are organized into four categories: **Consistency** (naming, formatting), **Design** (OTP patterns, protocol compliance), **Readability** (documentation, module structure), and **Warning** (potential bugs, unsafe patterns). The registry loads check configuration from `.credo.exs` files at both the umbrella root and individual application levels, with application-level overrides taking precedence.

## Key Features

### Custom Checks
- Prismatic naming convention enforcement (no `Manager`, `Handler`, `Utils`, or `Helper` suffixes)
- OTP pattern compliance checking for proper GenServer, [Supervisor](@/glossary/supervisor.md), and Task usage
- Storage adapter protocol compliance verification against `PrismaticStorageCore` behaviours
- [NABLA](@/glossary/nabla-infinity.md) axiom annotation verification on [epistemic pipeline](@/glossary/epistemic-pipeline.md) modules

### Rule Management
- Priority-based check ordering with critical checks blocking commit
- Per-application rule customization via app-level `.credo.exs` overrides
- Rule evolution tracking with version-stamped check definitions
- Exception management with mandatory expiry dates preventing permanent waivers

### Reporting
- Platform-wide quality dashboard aggregating results across all umbrella apps
- Per-application quality breakdown with trend graphs over time
- Regression alerts when new violations appear in previously clean modules
- Integration with Quality Intelligence module for cross-domain quality correlation

## Usage

```bash
# Run full Credo analysis with platform-specific checks
mix credo --strict

# Run only Prismatic-specific custom checks
mix credo --checks-with-tag prismatic

# Generate JSON quality report for CI pipeline
mix credo --strict --format json > quality_report.json

# Check a single application
mix credo apps/prismatic_agents --strict
```

```elixir
# Programmatic access to check results
{:ok, results} = PrismaticCredo.analyze(:prismatic_perimeter)
# => %{issues: 0, checks_passed: 28, category_scores: %{consistency: 100, design: 100}}

# List all active custom checks
PrismaticCredo.CheckRegistry.list_checks()
# => [%Check{name: :no_manager_suffix, category: :consistency, priority: :high}, ...]
```

## Integration Points

Prismatic Credo is a mandatory gate in the platform's pre-commit hook pipeline. Every commit must pass `mix credo --strict` before being accepted. [Prismatic Tidewave](@/apps/prismatic-tidewave.md) uses Credo checks to validate AI-generated code. The [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) in [Prismatic Safety](@/apps/prismatic-safety.md) monitors Credo violation counts and triggers alerts if the platform-wide count rises above zero.

## Related Components

- [Prismatic Safety](@/apps/prismatic-safety.md) -- Quality Floor Guardian monitors Credo compliance
- [Prismatic Tidewave](@/apps/prismatic-tidewave.md) -- Generated code validated against Credo rules
- [Prismatic Labs](@/apps/prismatic-labs.md) -- Experimental checks prototyped before promotion
- [Prismatic Claude](@/apps/prismatic-claude.md) -- Session lifecycle hooks run Credo on changed files
