+++
title = "AI Drift Web"
weight = 22
[extra]
category = "Web"
files = 24
description = "LiveView dashboard for AI drift monitoring and visualization"
status = "Active"
+++

## Overview

AI Drift Web is a web component of the Prismatic Platform's umbrella architecture. It provides a real-time [LiveView](@/glossary/liveview.md) dashboard for monitoring AI decision drift across all tracked models, displaying drift scores, trend charts, and alert histories. Built with [Phoenix LiveView](@/glossary/phoenix-liveview.md) for real-time server-rendered updates, it provides interactive dashboards with [TailwindCSS](@/glossary/tailwindcss.md) and [Flowbite](@/glossary/flowbite.md) components following the platform's UI standards.

The application contains 24 source files and integrates with the broader Prismatic ecosystem through [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **LiveView Dashboards**: Real-time server-rendered UI with [WebSocket](@/glossary/websocket.md)-based updates showing drift scores, model health, and alert status without page reloads
- **Drift Visualization**: Time-series charts displaying drift magnitude over time with configurable windows and baseline comparison overlays
- **Alert Management**: Interactive alert console for acknowledging, investigating, and resolving drift alerts with full audit history
- **Model Comparison**: Side-by-side model performance comparison with drift differential analysis and statistical summaries

## Architecture

AI Drift Web follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing LiveView channels, [PubSub](@/glossary/pubsub.md) dispatchers, and session managers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic Web](@/glossary/prismatic-web.md)** | Shared LiveView components and layout templates |
| **AI Drift** | Core drift detection engine providing real-time drift data |
| **Prismatic Auth** | Authentication and role-based access control for dashboard views |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - LiveView dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
