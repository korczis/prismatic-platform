# Prismatic Telemetry

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Unified telemetry infrastructure for the Prismatic Platform.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Tracking](../prismatic_tracking/README.md)** - Tracking system

---

## Overview

PrismaticTelemetry provides a unified telemetry interface for collecting metrics,
events, and performance data across all Prismatic Platform components.

## Features

- Event emission with metadata
- Counter metrics
- Timing measurements
- Gauge metrics
- Function execution measurement
- Centralized metrics collection

## Usage

```elixir
# Emit a custom event
PrismaticTelemetry.emit([:agent, :execution, :complete], %{duration: 150}, %{agent_id: "123"})

# Count events
PrismaticTelemetry.counter([:api, :request], 1, %{endpoint: "/health"})

# Time operations
PrismaticTelemetry.timing([:database, :query], 25, %{table: "users"})

# Gauge values
PrismaticTelemetry.gauge([:system, :memory], 1024, %{unit: "mb"})

# Measure function execution
result = PrismaticTelemetry.measure([:computation, :heavy], %{type: "analysis"}, fn ->
  # Your expensive computation here
  :heavy_computation_result
end)
```

## Installation

This package is part of the Prismatic Platform umbrella and is automatically
included in platform deployments.