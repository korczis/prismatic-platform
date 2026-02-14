+++
title = "Prismatic Czech Courts"
weight = 38
[extra]
category = "OSINT"
files = 10
description = "Czech court decision and insolvency register data extraction"
status = "Active"
+++

## Overview

Prismatic Czech Courts is an [OSINT](@/glossary/osint.md) component of the Prismatic Platform's umbrella architecture. It extracts and structures data from Czech judicial sources including court decisions, insolvency proceedings, and enforcement records for intelligence analysis and compliance screening. It connects to public data sources and registries, extracting structured intelligence through configurable provider adapters with [rate limiting](@/glossary/rate-limiting.md), caching, and error recovery built in.

The application contains 10 source files and integrates with the broader Prismatic ecosystem through [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **Court Decision Extraction**: Automated extraction of court rulings with case classification and party identification
- **Insolvency Monitoring**: [Real-time monitoring](@/capabilities/real-time-monitoring.md) of the Czech Insolvency Register (ISIR) for new filings and status changes
- **Enforcement Records**: Extraction of enforcement proceedings data for due diligence and risk assessment
- **Legal Entity Linking**: Cross-referencing court records with business [registry](@/glossary/registry-otp.md) data for comprehensive entity profiles

## Architecture

Prismatic Czech Courts follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing court crawlers, ISIR monitors, and entity linkers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **Prismatic OSINT Core** | Core OSINT framework protocols and provider abstractions |
| **Prismatic OSINT Czech Legal** | Czech legal registry integration for cross-source correlation |
| **[Prismatic Storage](@/glossary/prismatic-storage.md)** | Persistent storage for court records and monitoring state |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
