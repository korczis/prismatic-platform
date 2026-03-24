# PrismaticAnalytics

Advanced Analytics & Business Intelligence Platform for the Prismatic ecosystem.

## Features

- **Real-time Analytics Processing** - Sub-second latency with stream analytics
- **Predictive Analytics** - ML models with >90% accuracy for user behavior
- **Business Intelligence** - Executive dashboards with interactive visualizations
- **Anomaly Detection** - Advanced pattern recognition for security and performance
- **Automated Reporting** - Intelligent report generation and delivery
- **Comprehensive Telemetry** - Detailed monitoring and metrics collection

## Quick Start

```elixir
# Start comprehensive analytics
{:ok, _} = PrismaticAnalytics.start()

# Track user behavior
:ok = PrismaticAnalytics.track_user_event("user_123", :tool_execution, %{
  tool: "czech-ares",
  duration_ms: 1500,
  success: true
})

# Get real-time insights
{:ok, insights} = PrismaticAnalytics.get_realtime_insights()

# Predict user behavior
{:ok, prediction} = PrismaticAnalytics.predict_user_behavior("user_123")

# Generate executive report
{:ok, report} = PrismaticAnalytics.generate_executive_report(:weekly)
```

## Architecture

- **Collector** - Ingests events from all platform components (127 OSINT tools, 115 apps)
- **Stream Processor** - Real-time analytics with Apache Kafka-style processing
- **ML Engine** - TensorFlow/Nx-based predictive models
- **BI Engine** - Interactive dashboards with Chart.js/VegaLite
- **Alert System** - Intelligent notifications with severity levels

## Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_analytics, "~> 1.0"}
  ]
end
```

## Documentation

- [Full Documentation](CLAUDE.md)
- [API Reference](https://hexdocs.pm/prismatic_analytics)

**[Back to Apps Overview](../README.md)**