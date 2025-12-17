# PrismaticTelemetry

Telemetry infrastructure for the Prismatic Platform.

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