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

Prismatic Embodiment bridges the physical and digital worlds by providing IoT sensor integration, physical infrastructure monitoring, and real-world data collection capabilities. While the majority of the Prismatic Platform operates on digital data sources, many intelligence and security use cases require correlation with physical-world events -- building access logs, environmental sensor readings, network hardware locations, and physical perimeter monitoring. Embodiment provides the ingestion, normalization, and correlation layer that makes physical data a first-class citizen in the platform's intelligence pipeline.

The module supports standard IoT protocols including MQTT, CoAP, and AMQP, allowing it to collect data from a wide variety of commercial sensor hardware without custom driver development. Incoming sensor readings are normalized into a unified time-series format with device metadata, measurement type, and confidence annotations before being stored in [TimescaleDB](@/glossary/timescaledb.md) hypertables optimized for time-range queries.

Beyond simple data collection, Embodiment provides anomaly detection on sensor streams. By establishing baseline behavioral profiles for each sensor, the module can detect deviations -- unexpected temperature spikes in a server room, after-hours motion in a restricted area, or environmental conditions suggesting physical tampering with infrastructure. These anomalies are emitted as platform events that downstream modules like [Prismatic Influence](@/apps/prismatic-influence.md) and [Prismatic Override](@/apps/prismatic-override.md) can act upon.

## Architecture

Embodiment is structured around a **Device [Registry](@/glossary/registry-otp.md)** and a **Stream Processor**. The Device Registry is an [ETS](@/glossary/ets.md)-backed [GenServer](@/glossary/genserver.md) that maintains metadata for all connected sensors -- device ID, [protocol](@/glossary/protocol.md), location, measurement types, and health status. The Stream Processor is a [Broadway](@/glossary/broadway.md) pipeline that consumes messages from protocol-specific producers (MQTT, CoAP, AMQP), normalizes readings, applies anomaly detection, and writes results to both TimescaleDB for persistence and [PubSub](@/glossary/pubsub.md) for real-time distribution.

Each protocol adapter runs as a supervised child under the Embodiment [supervisor](@/glossary/supervisor.md), and new protocols can be added by implementing the `PrismaticEmbodiment.Protocol` [behaviour](@/glossary/behaviour.md) without modifying existing code.

## Key Features

### Sensor Integration
- IoT protocol support for MQTT 5.0, CoAP, and AMQP with automatic reconnection
- Sensor data normalization into unified `%Reading{}` structs with metadata
- Time-series ingestion pipeline using Broadway for [backpressure](@/glossary/backpressure.md)-aware processing
- Device health monitoring with automatic stale-device detection and alerting

### Physical Intelligence
- Geospatial correlation of digital events with physical sensor data using PostGIS
- Physical access point monitoring integrated with building management systems
- Environmental condition tracking for server rooms, offices, and restricted areas
- Asset location intelligence through BLE beacon and RFID reader integration

### Data Processing
- Real-time sensor data [stream processing](@/glossary/stream-processing.md) with configurable window functions
- Anomaly detection using rolling baseline comparison with adaptive thresholds
- Historical trend analysis with automatic downsampling for long-range queries
- Multi-sensor data fusion combining readings from co-located sensors for higher confidence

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

Embodiment feeds sensor data into the platform's event bus where [Prismatic Override](@/apps/prismatic-override.md) can trigger emergency responses based on physical anomalies. Location data enriches entity intelligence in [Prismatic Property Intelligence](@/apps/prismatic-property-intelligence.md). Sensor anomaly events contribute to the security posture assessed by [Prismatic Perimeter](@/apps/prismatic-perimeter.md) for physical [attack surface](@/glossary/attack-surface.md) considerations.

## Related Components

- [Prismatic Override](@/apps/prismatic-override.md) -- Emergency response triggered by physical anomalies
- [Prismatic Property Intelligence](@/apps/prismatic-property-intelligence.md) -- Location data enrichment for property analysis
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Noise filtering for high-volume sensor alerts
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Timeline construction from correlated physical and digital events
