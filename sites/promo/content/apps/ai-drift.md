+++
title = "AI Drift"
weight = 21
[extra]
category = "AI/ML"
files = 32
description = "AI decision drift monitoring and detection engine"
status = "Active"
+++

## Overview

AI Drift is an AI/ML component of the Prismatic Platform's umbrella architecture. It provides continuous monitoring and detection of AI decision drift, identifying when machine learning models begin producing outputs that deviate from their expected behavioral baselines. The engine leverages Elixir's concurrency model and OTP supervision trees to deliver robust, fault-tolerant drift detection pipelines that operate continuously without downtime.

The application contains 32 source files and integrates with the broader Prismatic ecosystem through OTP supervision trees and well-defined public APIs.

## Key Features

- **Drift Detection Pipelines**: Configurable monitoring pipelines that continuously evaluate model outputs against established baselines with statistical significance testing
- **Threshold Alerting**: Multi-level alert thresholds with configurable sensitivity for early warning of behavioral drift before critical impact
- **Historical Trend Analysis**: Time-series tracking of drift metrics with decay-weighted scoring and trend visualization support
- **OTP-Native Monitoring**: Process-per-model isolation with supervision trees ensuring fault-tolerant, always-on drift surveillance

## Architecture

AI Drift follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP supervisor managing drift monitor workers, analysis pipelines, and alert dispatchers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with property-based testing |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **Prismatic Core** | Shared types, protocols, and configuration management |
| **Prismatic Nabla** | Epistemic framework integration for confidence scoring of drift assessments |
| **Prismatic Telemetry** | Performance metrics and distributed tracing for drift detection latency |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - LiveView dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST API gateway
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
