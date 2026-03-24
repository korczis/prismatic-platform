# Prismatic Live Intelligence (`prismatic_live_intelligence`)

## Abstract

Prismatic Live Intelligence is a real-time intelligence streaming and correlation engine within the Prismatic Platform. It processes live intelligence streams from OSINT, market, and threat sources using Broadway/GenStage pipelines, performs event correlation for pattern detection, conducts threat assessments, and manages adaptive workflows that respond to emerging intelligence. The system provides continuous situational awareness through streaming data processing.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence analysis often operates on stale data. Live Intelligence addresses this by processing real-time streams from multiple sources, correlating events as they occur, and triggering adaptive response workflows. This enables detection of emerging threats, market shifts, and patterns that would be missed by batch processing.

### 1.2 Algorithmic Approach

- **Stream Processing**: Broadway/GenStage pipelines for backpressure-aware data ingestion
- **Event Correlation**: Temporal and semantic correlation across multi-source event streams
- **Threat Assessment**: Real-time threat scoring based on correlated intelligence signals
- **Adaptive Workflows**: Dynamically adjusting processing pipelines based on threat level

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Live Intelligence Facade] --> B[Intelligence Streams]
    A --> C[Event Correlator]
    A --> D[Threat Assessment]
    A --> E[Adaptive Workflow]
    B --> F[OSINT Stream]
    B --> G[Market Stream]
    B --> H[Producer]
    C --> I[Pattern Detector]
    D --> J[Risk Scorer]
```

### 2.2 Supervision Tree

The application uses a supervision tree with Broadway producers for each stream type, the Event Correlator as a core GenServer, and the Adaptive Workflow engine managing dynamic pipeline configuration.

### 2.3 Data Flow

1. Stream Producers ingest data from OSINT, market, and custom sources
2. Broadway pipelines process and normalize incoming events
3. Event Correlator matches events across streams using temporal and semantic rules
4. Threat Assessment scores correlated events for risk level
5. Adaptive Workflow adjusts processing parameters based on current threat level
6. Correlated intelligence is published via PubSub for downstream consumers

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticLiveIntelligence`: Main facade module
- `PrismaticLiveIntelligence.Application`: OTP application supervisor
- `PrismaticLiveIntelligence.IntelligenceStream.Producer`: GenStage producer for stream ingestion
- `PrismaticLiveIntelligence.IntelligenceStream.OsintStream`: OSINT-specific stream handler
- `PrismaticLiveIntelligence.IntelligenceStream.MarketStream`: Market data stream handler
- `PrismaticLiveIntelligence.EventCorrelator`: Cross-stream event correlation engine
- `PrismaticLiveIntelligence.ThreatAssessment`: Real-time threat scoring
- `PrismaticLiveIntelligence.AdaptiveWorkflow`: Dynamic pipeline configuration

### 3.2 State Management

- **Stream State**: Broadway pipeline state with backpressure management
- **Correlation State**: Sliding time windows of correlated events in GenServer
- **Threat State**: Current threat level and assessment history

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec start_stream(source :: atom(), opts :: keyword()) :: {:ok, stream_id()} | {:error, reason()}
@spec get_threat_level() :: {:ok, threat_assessment()} | {:error, reason()}
@spec correlate_events(events :: [event()]) :: {:ok, correlations()} | {:error, reason()}
```

### 4.2 Events & Messages

- `[:live_intelligence, :stream, :event_received]`
- `[:live_intelligence, :correlation, :detected]`
- `[:live_intelligence, :threat, :level_changed]`

---

## 5. Platform Integration

- **[Prismatic Core](../prismatic_core/README.md)**: Core utilities and patterns
- **[Prismatic Patterns](../prismatic_patterns/README.md)**: Reusable OTP patterns
- **[Prismatic Storage](../prismatic_storage/README.md)**: Event persistence
- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: OSINT data sources
- **[Prismatic DD](../prismatic_dd/README.md)**: Due Diligence entity streams
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/live_intelligence/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_live_intelligence, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :prismatic_live_intelligence,
  stream_buffer_size: 10_000,
  correlation_window: :timer.minutes(5),
  threat_threshold: 0.7
```

---

## 7. References

- [Complex Event Processing](https://en.wikipedia.org/wiki/Complex_event_processing)
- [Broadway - Concurrent Data Processing](https://hexdocs.pm/broadway/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
