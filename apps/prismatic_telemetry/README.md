# Aplikace prismatic_telemetry — Observabilita a metriky (Prismatic Telemetry)

## 🇨🇿 Manažerské shrnutí

`prismatic_telemetry` je **jednotná observační vrstva** Prismatic Platformy — sjednocuje sběr metrik, událostí a výkonnostních dat napříč všemi 92 aplikacemi umbrelly do jedné koherentní infrastruktury. Postaveno nad standardní Erlang/OTP knihovnou `:telemetry`, modul exportuje **455+ metrik** v Prometheus formátu (endpoint `http://localhost:9568/metrics`), poskytuje nativní integraci s Phoenix LiveDashboard a obsahuje pokročilé schopnosti pro produkční provoz: detekci anomálií (Z-score s adaptivním baseline), prediktivní analýzu výkonu a inteligentní korelaci alertů.

Pro provozovatele je klíčový **enterprise monitoring** s vynucováním SLA: stránka musí načíst pod 250 ms, server render pod 100 ms, LiveView mount pod 150 ms, health check pod 10 ms — překročení vyvolává automatickou eskalaci podle závažnosti (kritické do 2 minut, vysoké do 5, střední do 15, nízké do 30). Health checks běží paralelně s 15s timeoutem a rozlišují kritické vs. nekritické komponenty. Modul podporuje **udržovací mód** (potlačení alertů během plánované údržby) a **auto-remediaci** běžných problémů (restart spojení, vynucení garbage collection).

Pro Grafana dashboardy existují předpřipravené Prometheus exporty s histogramy optimalizovanými na výkon; alertovací kanály jsou rozšiřitelné (konzole, strukturované logy, Slack, webhooks, e-mail) a směrovatelné podle závažnosti. Anomaly detector se učí baseline na 1000 datových bodech a dokáže odhalit změny trendu lineární regresí. Strukturované logování (`PrismaticTelemetry.info/2,3`) sjednocuje formát napříč všemi 92 aplikacemi — jeden grep, jedna pravda.

---

## Original English content

# Prismatic Telemetry
## Abstract

Telemetry and observability platform collecting metrics, logs, and traces for system monitoring and performance analysis.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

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


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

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

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Used By

Apps that depend on this one:

- [`app_ide`](../app_ide/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Prismatic.Memory.Snapshot`
- `PrismaticTelemetry`
- `PrismaticTelemetry.AlertChannel`
- `PrismaticTelemetry.AlertManager`
- `PrismaticTelemetry.AnomalyDetector`
- `PrismaticTelemetry.Application`
- `PrismaticTelemetry.AutoResponse`
- `PrismaticTelemetry.CrashLoopDetector`
- `PrismaticTelemetry.DashboardLive`
- `PrismaticTelemetry.EnhancedAlerting`
- `PrismaticTelemetry.EnterpriseMonitoring`
- `PrismaticTelemetry.ErrorTracker`
- `PrismaticTelemetry.EtsSizePoller`
- `PrismaticTelemetry.EventAggregator`
- `PrismaticTelemetry.LogDedupFilter`
- `PrismaticTelemetry.Measurement`
- `PrismaticTelemetry.Measurement.PeriodicReporter`
- `PrismaticTelemetry.Memory`
- `PrismaticTelemetry.Metrics`
- `PrismaticTelemetry.MetricsSupervisor`
- `PrismaticTelemetry.MonitoringDashboardLive`
- `PrismaticTelemetry.ObservabilityDashboardLive`
- `PrismaticTelemetry.ObservabilityOrchestrator`
- `PrismaticTelemetry.PerformanceAnalyzer`
- `PrismaticTelemetry.PerformancePredictor`
- `PrismaticTelemetry.PlatformHealthAggregator`
- `PrismaticTelemetry.PrometheusReporter`
- `PrismaticTelemetry.QualityGatesMonitor`
- `PrismaticTelemetry.SecurityMonitor`
- `PrismaticTelemetry.StructuredLogger`
<!-- /RDME:MODULE-INDEX -->
