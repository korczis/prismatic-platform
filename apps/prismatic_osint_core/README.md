# Aplikace prismatic_osint_core — Jádro OSINT frameworku (Prismatic OSINT Core)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-Foundation-green.svg)]()

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_osint_core` představuje fundamentální vrstvu OSINT (Open-Source Intelligence) ekosystému Prismatic Platform — definuje core behaviours, protokoly, schémata a infrastrukturu pro standardizovaný, rozšiřitelný a fault-tolerant intelligence gathering. Klíčovou inovací je **Self-Registering Tool System** — 128+ OSINT adaptérů se automaticky registruje do ETS registry přes `use PrismaticOsintCore.Tool` macro + `register_tool/1` + `@after_compile` hook, což eliminuje hardcoded tool lists a umožňuje plug-and-play architekturu intelligence frameworku.

Architektonicky modul kombinuje pět klíčových komponent: **Tool Behaviour + Macro** (compile-time self-registration via metaprogramming), **ToolRegistry** (ETS-based GenServer s 3 indexy — primary storage, search index, category index pro sub-millisecond lookup), **ToolRunStore** (dual-layer storage — ETS hot path + PostgreSQL persistence pro audit trail), **ToolExecutor** (async execution přes Task.Supervisor + PubSub streaming s `:started`/`:running`/`:progress`/`:completed`/`:failed` events) a **Finding Schema** (type-safe data structures s risk assessment). Infrastruktura obsahuje production-grade RateLimiter (token bucket s ETS storage, per-source limity), standardizovaný Tesla HTTP client stack s Hackney connection poolingem, telemetry integration a (planned) CircuitBreaker pro fault tolerance.

Typické use-cases: registrace nového OSINT adaptéru jediným `register_tool/1` voláním (automatické UI generation v ToolboxLive + REST endpoint exposure přes PrismaticAPI), spuštění OSINT search s real-time progress streamingem do LiveView UI, agregace findings z více zdrojů přes Finding schema, rate-limited paralelní fetch z externí API se signal-to-noise filtrováním. Modul je foundation pro `prismatic_osint_sources` (128 adaptérů), `prismatic_osint_social_media`, `prismatic_osint_czech_legal`, `prismatic_dd` (DD investigations), `prismatic_api` (auto-exposed REST `/api/v1/osint/*`), `prismatic_web` (ToolboxLive + ToolDetailLive UI).

## Abstract

`prismatic_osint_core` serves as the foundational module for the Prismatic OSINT (Open-Source Intelligence) ecosystem, establishing core behaviors, protocols, and infrastructure for standardized, extensible, and fault-tolerant intelligence gathering and analysis. It provides the essential framework for processing vast amounts of noisy, unstructured open-source data, enabling other platform components to extract actionable intelligence efficiently and reliably.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Open-Source Intelligence (OSINT) involves the collection and analysis of information from publicly available sources. This process is inherently challenging due to the immense volume, heterogeneity, and often low signal-to-noise ratio of available data. `prismatic_osint_core` addresses these challenges by applying principles from:

-   **Information Theory & Signal-to-Noise Ratio (SNR):** OSINT operations constantly battle high noise levels. The core components define structured approaches to identify, extract, and prioritize relevant "signals" from the background "noise" of publicly available information, improving the efficacy of intelligence findings.
-   **Data Fusion & Correlation:** The `Finding` schema and provider/source behaviors are designed to facilitate data fusion, allowing for the combination of disparate pieces of information from multiple sources to form a more complete and confident intelligence picture.
-   **Reliability Engineering (Rate Limiting, Circuit Breakers):** Interacting with external OSINT sources often involves rate limits and potential service instability. The embedded `RateLimiter` and planned `CircuitBreaker` components are critical for maintaining system stability, preventing resource exhaustion, and ensuring graceful degradation in the face of external system failures, aligning with robust reliability engineering practices.
-   **Contract-Based Design:** The `Provider` and `Source` `behaviours` enforce strict contracts for OSINT integration, while the `Finding` schema ensures a standardized, type-safe representation of intelligence output. This contract-based approach is crucial for data quality, interoperability, and the extensibility of the OSINT ecosystem.

---

## 2. Architecture & Design

`prismatic_osint_core` acts as the central nervous system for all OSINT activities within the Prismatic Platform, connecting various data sources with processing and analysis clients.

### 2.1 System Composition

```mermaid
graph TD
    subgraph OSINT Sources (External)
        A[Social Media Feeds]
        B[Public Registries]
        C[News Aggregators]
        D[Web Crawlers]
    end

    subgraph "Prismatic OSINT Core"
        A -- Calls --> E{OSINT Provider Behavior};
        B -- Calls --> E;
        C -- Calls --> E;
        D -- Calls --> E;

        E -- Produces --> F[Source Result Schema];
        F -- Transforms to --> G[Finding Schema];

        E -- Infrastructure --> H[RateLimiter];
        E -- Infrastructure --> I[CircuitBreaker];
        E -- Infrastructure --> J[Telemetry];

        K[OSINT Client Behavior] -- Consumes --> G;
    end

    subgraph Prismatic Platform Clients
        L[Prismatic API] --> K;
        M[Prismatic Agents] --> K;
        N[Prismatic Web] --> K;
    end

    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Provider Behaviour** - Interface for OSINT investigation providers.
-   **Source Behaviour** - Interface for 27K+ intelligence sources.
-   **Finding Schema** - Type-safe data structures with risk assessment.
-   **RateLimiter** - Production-grade token bucket algorithm with ETS storage.
-   **Telemetry Integration** - Standardized metrics and monitoring.
-   **CircuitBreaker** - Fault tolerance for external service interactions (planned).

---

## 3. Platform Integration & Usage

`prismatic_osint_core` provides the fundamental building blocks for all Open-Source Intelligence activities within the Prismatic Platform. Other applications consume its behaviors, schemas, and infrastructure to build specialized OSINT capabilities.

-   **[Prismatic API (`/api`)]**: The Prismatic API (`prismatic_api`) exposes aggregated OSINT findings and allows for the initiation of OSINT investigations, leveraging the underlying `prismatic_osint_core` behaviors.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers comprehensive training modules on OSINT methodologies, ethical considerations, and practical guides on developing and integrating new OSINT providers using the `prismatic_osint_core` framework.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to implement new `PrismaticOsintCore.Provider` and `PrismaticOsintCore.Source` behaviors, define custom `Finding` schemas, and build specialized OSINT tools that seamlessly integrate with the platform.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for rigorously testing OSINT providers against various external sources, validating rate limiting configurations, and analyzing the performance and resilience of intelligence gathering workflows.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_osint_core` relies heavily on `prismatic_core` for fundamental utilities, such as UUID generation, structured logging, and common data types, ensuring platform-wide consistency.
-   **Specialized OSINT Applications (`prismatic_osint_*`)**: Other applications like `prismatic_osint_sources`, `prismatic_osint_social_media`, and `prismatic_osint_czech_legal` are built directly on top of this core, implementing its behaviors and utilizing its infrastructure.

### 3.1 Quick Start

#### Installation

```elixir
# In mix.exs
{:prismatic_osint_core, in_umbrella: true}
```text

#### Basic Usage

```elixir
alias PrismaticOsintCore.Schemas.Finding
alias PrismaticOsintCore.Infrastructure.RateLimiter

# Create a finding with auto-generated ID
finding = Finding.new(
  title: "Company Active in Czech Registry",
  category: :legal,
  risk_level: :low,
  confidence: 0.98,
  source_type: :registry,
  metadata: %{ico: "24138819", country: "CZ"}
)

# Check rate limit before API call
case RateLimiter.check_rate_limit("czech_ares") do
  :ok -> make_api_call()
  {:error, :rate_limited} -> handle_rate_limit()
end
```

#### Reading the tool catalogue from another app

`ToolRegistry` runs only when `:prismatic_osint_core, :auto_start` is enabled, so it is
dormant in dev and test. Its read functions are plain `GenServer.call`s that exit when it
is not running. A caller that must survive a dormant registry (a LiveView, a GenServer
`init/1`) reads through `PrismaticOsintCore.ToolRegistry.Guard`, which returns the
registry's `{:ok, value}` or `{:error, reason}` (`:tool_registry_not_running`,
`{:tool_registry_exited, reason}`, `{:unexpected_reply, reply}`). Show or report an error
as "tool catalogue unavailable", never as an empty list or a zero count (GitLab #2114).

```elixir
alias PrismaticOsintCore.ToolRegistry.Guard

case Guard.list_tools() do
  {:ok, tools} -> render_tools(tools)
  {:error, reason} -> render_unavailable(Guard.describe(reason))
end
```

## 4. Configuration

```elixir
# Rate limiter configuration
config :prismatic_osint_core, :rate_limits,
  czech_ares: %{max_tokens: 10, refill_rate: 2, refill_interval: 1000},
  linkedin: %{max_tokens: 5, refill_rate: 1, refill_interval: 1000},
  default: %{max_tokens: 10, refill_rate: 2, refill_interval: 1000}
```text

## 5. Testing

```bash
cd apps/prismatic_osint_core
mix test

# With coverage
mix test --cover

# Specific test file
mix test test/prismatic_osint_core_test.exs
```

## 6. Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| `ecto` | 3.11+ | Schemas and changesets |
| `jason` | 1.4+ | JSON encoding/decoding |
| `telemetry` | 1.2+ | Metrics and monitoring |
| `phoenix_pubsub` | 2.1+ | Event broadcasting |

---

## 7. References

-   [Open-source intelligence - Wikipedia](https://en.wikipedia.org/wiki/Open-source_intelligence)
-   [Information Theory - Wikipedia](https://en.wikipedia.org/wiki/Information_theory)
-   [Rate Limiting - Wikipedia](https://en.wikipedia.org/wiki/Rate_limiting)
-   **[Back to Apps Overview](../README.md)**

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

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_crawler_core`](../prismatic_crawler_core/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_meta_registry`](../prismatic_meta_registry/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)
- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — OSINT Ecosystem

- `prismatic_osint_core` _(this app)_
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Consumer`
- `Mix.Tasks.CircuitBreaker.Status`
- `Mix.Tasks.Prismatic.Osint.Bootstrap`
- `Mix.Tasks.Prismatic.Osint.Mvp`
- `Mix.Tasks.Quality.Osint`
- `Mix.Tasks.Quality.OsintGates`
- `Mix.Tasks.Test.Osint`
- `PrismaticOSINT`
- `PrismaticOsintCore`
- `PrismaticOsintCore.Application`
- `PrismaticOsintCore.Behaviours.Provider`
- `PrismaticOsintCore.Behaviours.Source`
- `PrismaticOsintCore.Benchmark.Core`
- `PrismaticOsintCore.Bootstrap.Catalog`
- `PrismaticOsintCore.Bootstrap.Downloader`
- `PrismaticOsintCore.Bootstrap.Engine`
- `PrismaticOsintCore.Bootstrap.InstallerBehaviour`
- `PrismaticOsintCore.Bootstrap.Installers.GithubRelease`
- `PrismaticOsintCore.Bootstrap.Installers.Pip`
- `PrismaticOsintCore.Bootstrap.Installers.System`
- `PrismaticOsintCore.Bootstrap.Platform`
- `PrismaticOsintCore.Bootstrap.Types`
- `PrismaticOsintCore.CircuitBreakerSupervisor`
- `PrismaticOsintCore.DistributedAgentCoordinator`
- `PrismaticOsintCore.EntityExtractor`
- `PrismaticOsintCore.Hypothesis`
- `PrismaticOsintCore.Hypothesis.Conflict`
- `PrismaticOsintCore.Hypothesis.DSL`
- `PrismaticOsintCore.Hypothesis.Evidence`
- `PrismaticOsintCore.Hypothesis.GateResult`
- `PrismaticOsintCore.Hypothesis.Types`
- `PrismaticOsintCore.Infrastructure.CircuitBreaker`
- `PrismaticOsintCore.Infrastructure.CircuitBreakerMixin`
- `PrismaticOsintCore.Infrastructure.ProductionReadiness`
- `PrismaticOsintCore.Infrastructure.QuotaManager`
- `PrismaticOsintCore.Infrastructure.RateLimiter`
- `PrismaticOsintCore.Infrastructure.SecurityAudit`
- `PrismaticOsintCore.Intelligence.AnalysisPatterns`
- `PrismaticOsintCore.Intelligence.CorrelationEngine`
- `PrismaticOsintCore.Investigation.Orchestrator`
- `PrismaticOsintCore.Investigation.Supervisor`
- `PrismaticOsintCore.InvestigationOrchestrator`
- `PrismaticOsintCore.Lifecycle.Engine`
- `PrismaticOsintCore.Mycelial.EvolutionEngine`
- `PrismaticOsintCore.Mycelial.Hub`
- `PrismaticOsintCore.Mycelial.NetworkCoordinator`
- `PrismaticOsintCore.Mycelial.VisitorCoordinator`
- `PrismaticOsintCore.RateLimiter`
- `PrismaticOsintCore.RateLimiter.Broadway`
- `PrismaticOsintCore.RateLimiter.CircuitBreaker`
- `PrismaticOsintCore.RateLimiter.GenStageCoordinator`
- `PrismaticOsintCore.RateLimiter.TestMode`
- `PrismaticOsintCore.RealTimeExecutorIntegration`
- `PrismaticOsintCore.RealTimeSync`
- `PrismaticOsintCore.Runner`
- `PrismaticOsintCore.Schemas.Finding`
- `PrismaticOsintCore.Schemas.ToolRun`
- `PrismaticOsintCore.Telemetry`
- `PrismaticOsintCore.Tool`
- `PrismaticOsintCore.ToolExecutor`
- `PrismaticOsintCore.ToolRegistry`
- `PrismaticOsintCore.ToolRunStore`
- `PrismaticOsintCore.Tools.Resolver`
- `PrismaticOsintCore.Trinity.Gate`
- `PrismaticOsintCore.Trinity.LayerBehaviour`
- `Producer`
- `RateLimitStatus`
- `RateLimitedProducer`
- `State`
- `TestProcessor`
<!-- /RDME:MODULE-INDEX -->
