+++
title = "Prismatic Embodiment"
weight = 65
[extra]
icon = "cube"
color = "indigo"
description = "Physical-digital bridge for IoT integration and sensor data processing"
category = "Intelligence"
files = "90"
status = "Development"
+++

## Overview

Prismatic Embodiment bridges the physical and digital worlds by providing IoT sensor integration, physical infrastructure monitoring, and real-world data collection capabilities. While the majority of the Prismatic Platform operates on digital data sources, many intelligence and security use cases require correlation with physical-world events -- building access logs, environmental sensor readings, network hardware locations, and physical perimeter monitoring. Embodiment provides the ingestion, normalization, and correlation layer that makes physical data a first-class citizen in the platform's intelligence pipeline. In the context of [EASM](@/glossary/easm.md), physical infrastructure monitoring is essential because digital [attack surface](@/glossary/attack-surface.md) exposure often originates from physical access vectors.

The module supports standard IoT protocols including MQTT, CoAP, and AMQP, allowing it to collect data from a wide variety of commercial sensor hardware without custom driver development. Incoming sensor readings are normalized into a unified time-series format with device metadata, measurement type, and [confidence scoring](@/glossary/confidence-scoring.md) annotations before being stored in [TimescaleDB](@/glossary/timescaledb.md) hypertables optimized for time-range queries. The [Elixir](@/glossary/elixir.md) [BEAM](@/glossary/beam.md) runtime's lightweight process model is particularly well-suited for this domain -- each sensor connection runs as an isolated [process](@/glossary/process-isolation.md), meaning a failure in one sensor's data stream cannot cascade to affect others.

Beyond simple data collection, Embodiment provides anomaly detection on sensor streams. By establishing baseline behavioral profiles for each sensor, the module can detect deviations -- unexpected temperature spikes in a server room, after-hours motion in a restricted area, or environmental conditions suggesting physical tampering with infrastructure. These anomalies are emitted as platform events that downstream modules like [Prismatic Influence](@/apps/prismatic-influence.md) and [Prismatic Override](@/apps/prismatic-override.md) can act upon, following the platform's [event sourcing](@/glossary/event-sourcing.md) pattern for full traceability.

## Architecture

```
IoT Devices → Protocol Adapters → Broadway Pipeline → Storage + PubSub
     ↓              ↓                     ↓                 ↓
  MQTT/CoAP    Normalization         Window Functions    TimescaleDB
  AMQP/BLE     Validation           Anomaly Detection    ETS Cache
  RFID/GPIO    Enrichment           Baseline Compare     PubSub Events
  Custom       Device Registry      Multi-Sensor Fuse    Dashboard Feed
```

Embodiment is structured around a **Device [Registry](@/glossary/registry-otp.md)** and a **Stream Processor**. The Device Registry is an [ETS](@/glossary/ets.md)-backed [GenServer](@/glossary/genserver.md) that maintains metadata for all connected sensors -- device ID, [protocol](@/glossary/protocol.md), location, measurement types, and health status. The Stream Processor is a [Broadway](@/glossary/broadway.md) pipeline that consumes messages from protocol-specific producers (MQTT, CoAP, AMQP), normalizes readings, applies anomaly detection, and writes results to both TimescaleDB for persistence and [PubSub](@/glossary/pubsub.md) for real-time distribution.

Each protocol adapter runs as a supervised child under the Embodiment [supervisor](@/glossary/supervisor.md), and new protocols can be added by implementing the `PrismaticEmbodiment.Protocol` [behaviour](@/glossary/behaviour.md) without modifying existing code -- a clean application of the [adapter pattern](@/glossary/adapter-pattern.md).

## Key Features

### Sensor Integration
- IoT protocol support for MQTT 5.0, CoAP, and AMQP with automatic reconnection and [circuit breaker](@/glossary/circuit-breaker.md)
- Sensor data normalization into unified `%Reading{}` structs with metadata
- Time-series ingestion pipeline using Broadway for [backpressure](@/glossary/backpressure.md)-aware processing
- Device health monitoring with automatic stale-device detection and alerting via [Telemetry](@/glossary/telemetry.md)

### Physical Intelligence
- Geospatial correlation of digital events with physical sensor data using PostGIS
- Physical access point monitoring integrated with building management systems
- Environmental condition tracking for server rooms, offices, and restricted areas
- Asset location intelligence through BLE beacon and RFID reader integration

### Anomaly Detection
- Real-time sensor data [stream processing](@/glossary/stream-processing.md) with configurable window functions
- Anomaly detection using rolling baseline comparison with adaptive thresholds
- Historical trend analysis with automatic downsampling for long-range queries
- Multi-sensor data fusion combining readings from co-located sensors for higher confidence

### Data Management
- [Data pipeline](@/glossary/data-pipeline.md) with configurable retention policies per sensor type
- Compressed archival for historical sensor data via [Prismatic Compression](@/apps/prismatic-compression.md)
- [Structured logging](@/glossary/structured-logging.md) of all device lifecycle events for [audit trail](@/glossary/audit-trail.md)
- [GDPR](@/glossary/gdpr.md)-compliant handling of location data tied to individuals

## Usage

```elixir
# Register a new sensor device
{:ok, device} = PrismaticEmbodiment.register_device(%{
  id: "temp_sensor_dc1_rack3",
  protocol: :mqtt,
  location: %{building: "DC1", floor: 2, rack: "R3"},
  measurements: [:temperature, :humidity]
})

# Subscribe to real-time sensor data with filtering
PrismaticEmbodiment.subscribe(:temperature, location: "DC1", fn reading ->
  if reading.value > 35.0, do: trigger_cooling_alert(reading)
end)

# Query historical sensor data with downsampling
{:ok, data} = PrismaticEmbodiment.query("temp_sensor_dc1_rack3",
  from: ~U[2026-01-01 00:00:00Z],
  to: ~U[2026-01-31 23:59:59Z],
  resolution: :hour)

# Get anomaly report for a location
{:ok, anomalies} = PrismaticEmbodiment.anomalies(location: "DC1", period: :last_24h)
```

## Integration Points

- **[Prismatic Override](@/apps/prismatic-override.md)** -- Emergency responses triggered by physical anomalies via pre-configured [incident response](@/glossary/incident-response.md) scenarios
- **[Prismatic Property Intelligence](@/apps/prismatic-property-intelligence.md)** -- Location data enrichment for property analysis and asset mapping
- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Physical sensor anomalies contribute to [attack surface](@/glossary/attack-surface.md) security posture assessment
- **[Prismatic Compression](@/apps/prismatic-compression.md)** -- High-volume sensor data benefits from streaming compression for archival

## Related Components

- [Prismatic Override](@/apps/prismatic-override.md) -- Emergency response triggered by physical anomalies
- [Prismatic Property Intelligence](@/apps/prismatic-property-intelligence.md) -- Location data enrichment for property analysis
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Noise filtering for high-volume sensor alerts
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Timeline construction from correlated physical and digital events

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages sensor anomaly alert routing and escalation policies
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Reviews IoT protocol adapter implementations for pattern compliance
- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures Broadway pipeline and [OTP](@/glossary/otp.md) supervision design follows best practices

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Sensor data feeds into platform-wide real-time monitoring dashboards
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Device health and pipeline metrics instrumented through Telemetry
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Physical-digital data fusion for comprehensive situational awareness
