+++
title = "Prismatic Override"
weight = 62
[extra]
icon = "key"
color = "red"
description = "Emergency override system for critical interventions and kill switches"
category = "Operations"
files = "80"
status = "Production"
+++

## Overview

Prismatic Override provides emergency intervention capabilities for critical situations. It implements kill switches, emergency shutdowns, and override mechanisms that allow operators to immediately halt or modify platform behavior when automated systems behave unexpectedly or during security incidents.

## Key Features

### Kill Switches
- Per-service emergency shutdown
- OSINT source collection halt
- API endpoint deactivation
- Background job suspension

### Emergency Overrides
- Configuration hot-patching
- Rate limit emergency adjustment
- Alert threshold override
- Feature flag emergency toggle

### Audit Trail
- All overrides logged with full context
- Automatic expiry for temporary overrides
- Review requirement for permanent changes
- Notification to platform administrators

## Usage

```elixir
# Emergency halt of OSINT collection
PrismaticOverride.kill_switch(:osint_collection, reason: "Rate limit violation detected")

# Temporary override
PrismaticOverride.override(:api_rate_limit,
  value: 10,
  expires: :timer.hours(1),
  reason: "DDoS mitigation")

# Check active overrides
{:ok, overrides} = PrismaticOverride.active()
```
