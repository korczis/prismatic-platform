+++
title = "Prismatic IR PVM Web"
weight = 46
[extra]
category = "Web"
files = 17
description = "LiveView interface for IR/PVM investigation dashboards"
status = "Active"
+++

## Overview

Prismatic IR [PVM](@/glossary/pvm.md) Web is a web component of the Prismatic Platform's umbrella architecture. It provides the [LiveView](@/glossary/liveview.md) interface for the Investigation and Risk Process Virtual Machine, delivering interactive dashboards for case management, evidence review, and risk assessment visualization. Built with [Phoenix LiveView](@/glossary/phoenix-liveview.md) for real-time server-rendered updates, it provides interactive dashboards with [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md) components following the platform's UI standards.

The application contains 17 source files and integrates with the broader Prismatic ecosystem through [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **Case Dashboard**: Interactive case management interface with filtering, sorting, and status tracking across investigation portfolios
- **Evidence Viewer**: Rich evidence review interface with document preview, annotation, and evidence chain visualization
- **Risk Visualization**: Dynamic risk heat maps and trend charts displaying assessment results with drill-down capability
- **Workflow Console**: Visual workflow status tracking with milestone indicators and SLA countdown displays

## Architecture

Prismatic IR PVM Web follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing LiveView channels, [PubSub](@/glossary/pubsub.md) dispatchers, and session managers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **Prismatic IR PVM** | Core investigation engine providing case and evidence data |
| **[Prismatic Web](@/glossary/prismatic-web.md)** | Shared LiveView components and layout templates |
| **Prismatic Auth** | Authentication and role-based access control for investigation views |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - LiveView dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
