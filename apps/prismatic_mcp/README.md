# Prismatic MCP Gateway — Model Context Protocol brána (`prismatic_mcp`)

## Manažerské shrnutí

Tato aplikace je production-grade implementace brány Model Context Protocol (MCP) umožňující sofistikovanou koordinaci více Claude Code instancí a AI agentů. Poskytuje distribuovanou koordinaci agentů, fault tolerance přes circuit breaker a connection pooling, health monitoring s detekcí degradace, intelligent caching s TTL-based invalidací, komplexní telemetrický stack a deterministický cooperation protocol pro multi-agent handoffy.

V praxi MCP Gateway exponuje schopnosti Prismatic Platform externím MCP klientům (Claude Desktop, IDE pluginy, vlastní agenti). 47 modulů, ~18 244 LOC, 28 testovacích souborů, připraveno pro produkci. Architektura má 6 vrstev: klientská vrstva (vysokoúrovňové API), worker pool (Poolboy 10 workerů + 5 overflow + circuit breaker), discovery (ETS registr, health checks, round-robin směrování), aplikační vrstva (cache, context, capability, blackboard), komunikační vrstva (PubSub, SSE stream, WebSocket transport), MCP protokolová vrstva (JSON-RPC 2.0 server, router, validace schématu).

Klíčové funkce: koordinace více instancí, blackboard nástroje (12+), epistemické nástroje (5), SEADF nástroje (8), reload nástroje (5), strategie směrování (`round_robin`, `least_connections`, `weighted`, `capability_based`, `health_aware`). Výkonové cíle: 100+ req/s, <200ms průměrná latence, 70-80% cache hit ratio, <100ms circuit breaker fail-fast. Cross-pillar návaznost na `prismatic_kernel`, `prismatic_core`, `prismatic_agents`, `prismatic_storage`.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-AI%20orchestration-blue.svg)]()

## Abstrakt

`prismatic_mcp` slouží jako robustní, škálovatelná a fault-tolerantní brána implementující Model Context Protocol (MCP) v rámci Prismatic Platform. Poskytuje komplexní schopnosti pro koordinaci více AI instancí (např. Anthropic Claude, OpenAI), nabízí distribuované řízení kontextu, dynamické objevování instancí, odolné směrování s integrovanými circuit breakery a cachingem a observabilitu v reálném čase. Tento modul je kritickou infrastrukturou pro umožnění kolaborativního, distribuovaného AI-Assisted Development (AIAD) a multi-agent systémů — zajišťuje konzistentní kontext, vysokou dostupnost a efektivní využití zdrojů napříč heterogenními AI prostředími. Jeho návrh usnadňuje hladkou komunikaci a synchronizovaný stav, čímž posiluje komplexní AI workflow a interakce.

---

## 1. Teoretické základy

### 1.1 Definice problému

Koordinace více instancí velkých jazykových modelů (LLM) a AI agentů v distribuovaném prostředí — zvláště pro komplexní vícekrokové interakce nebo kolaborativní řešení problémů — představuje významné výzvy. Udržení konzistentního kontextu, zajištění vysoké dostupnosti a optimalizace využití zdrojů napříč heterogenními AI službami jsou zásadní. `prismatic_mcp` to řeší integrací principů z distribuovaných systémů, fault tolerance a pokročilého řízení kontextu:

-   **Model Context Protocol (MCP) & řízení kontextu:** Modul je postaven kolem Model Context Protocol (MCP) — standardizovaného způsobu komunikace AI klientů s LLM instancemi a řízení jejich kontextu. Ve vícekrokových dialozích nebo multi-agent scénářích je konzistentní kontext klíčový pro koherenci a efektivní usuzování. MCP formalizuje výměnu kontextu, registraci nástrojů a perzistenci stavu LLM, což umožňuje komplexní interakce.
-   **Distribuované systémy & mikroslužbová architektura:** `prismatic_mcp` funguje jako klíčová komponenta v distribuované mikroslužbové architektuře. Řeší výzvy typické pro tyto systémy včetně dynamického service discovery, inteligentního load balancingu (round-robin směrování) a udržení konzistence napříč potenciálně mnoha geograficky rozprostřenými AI instancemi.
-   **Vzor Circuit Breaker & resilience engineering:** Implementuje vzor circuit breakeru pro zvýšení odolnosti distribuovaných AI interakcí. Tento vzor (např. přes integraci `Fuse`) zabraňuje kaskádovým selháním tím, že "vyhazuje pojistku", když služba opakovaně selhává — umožní jí zotavit se a zároveň brání klientským požadavkům v eskalaci problému. Tím zajišťuje plynulou degradaci a vyšší fault tolerance.
-   **Strategie cachování & optimalizace výkonu:** Využívá sofistikované strategie cachování (např. ETS-backed, TTL-based, invalidace per-instance) pro snížení latence, zatížení LLM instancí a optimalizaci využití zdrojů. Cachování seznamů nástrojů a popisů modelů významně zlepšuje responzivitu a efektivitu AIAD workflow.
-   **Pub/Sub messaging & event-driven architektura:** Využívá publish/subscribe messaging (Phoenix.PubSub) a Server-Sent Events (SSE) pro decoupled komunikaci v reálném čase. Tento event-driven přístup umožňuje efektivní broadcasting aktualizací o objevení instancí, notifikací o health checks a invalidacích cache napříč distribuovaným systémem a podporuje responzivní reaktivní chování.
-   **AIAD & kolaborativní AI:** MCP je zásadním enablerem pro kolaborativní AI-Assisted Development (AIAD) a multi-agent systémy. Poskytuje nezbytnou infrastrukturu pro to, aby více AI agentů či LLM instancí mohlo sdílet kontext, koordinovat úlohy a efektivně pracovat na společných cílech, čímž zrychluje vývojové cykly.

---

## 2. Architektura & návrh

`prismatic_mcp` funguje jako inteligentní fault-tolerantní proxy a orchestrator mezi AI klienty/agenty a různými LLM instancemi — zajišťuje robustní řízení kontextu a efektivní využití zdrojů.

### 2.1 Skladba systému

```mermaid
graph TD
    subgraph AI Clients / Agents
        A[AI Agent (prismatic_agents)] --> B{MCP Client (JSON-RPC)};
        C[IDE / Prismatic Web] --> B;
        D[PVM Executor (prismatic_ir_pvm)] --> B;
    end

    subgraph "Prismatic MCP Gateway (prismatic_mcp)"
        B -- Executes Tool/Query --> E[Client Layer (API, Cache, Telemetry)];
        E -- Routes Via --> F[Discovery Service (ETS, Health Checks)];
        F -- Selects --> G[Worker Pool Layer (Poolboy, Circuit Breaker)];
        G -- Communicates With --> H[LLM Instances (Claude Code, OpenAI)];
        H -- Uses --> I[Model Context Protocol (MCP)];
        E -- Manages --> J[Context Manager (Shared State, TTL)];
        E -- Emits --> K[Telemetry Layer];
        E -- Broadcasts --> L[PubSub Event Layer (SSE)];
    end

    subgraph External / Other Platform Services
        H -- External LLM Service --> M[Anthropic Claude API];
        H -- External LLM Service --> N[OpenAI GPT-4 API];
        H -- Local LLM Service --> O[Ollama/LM Studio];
        J -- Persists Context To --> P[Prismatic Blackboard];
        K -- Feeds --> Q[Prismatic Core (Monitoring)];
        L -- Subscribed By --> R[Prismatic Web (LiveDashboard)];
        J -- Audited By --> S[Prismatic Audit];
        E -- Guided By --> T[Prismatic AI Alignment Core];
        E -- Checked By --> U[App AI Safety];
        E -- Traced By --> V[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Klíčové vlastnosti

-   **MCP klient & JSON-RPC 2.0 server**: Plná implementace Model Context Protocolu, umožňuje robustní JSON-RPC 2.0 komunikaci s LLM instancemi včetně vykonávání nástrojů a výměny kontextu.
-   **Distribuované řízení kontextu**: Poskytuje Context Manager pro sdílené ukládání stavu napříč instancemi (ETS-backed, TTL-managed) a zajišťuje konzistentní kontext pro komplexní vícekrokové LLM interakce.
-   **Dynamické objevování instancí**: Discovery Service podporovaný ETS s round-robin směrováním a kontinuálními health checks zajišťuje dynamický výběr a směrování na dostupné LLM instance.
-   **Odolné směrování**: Integruje connection pooling (`Poolboy`) a per-worker circuit breakery (`Fuse`) pro fault tolerance, prevenci kaskádových selhání a plynulou degradaci během výpadků instancí.
-   **Strategie cachování**: Využívá ETS-backed cachování s konfigurovatelnými TTL pro seznamy nástrojů, popisy modelů a výsledky vykonávání nástrojů — výrazně snižuje latenci a počet volání LLM API.
-   **Observabilita v reálném čase**: Komplexní telemetrie napříč všemi vrstvami (klient, worker, discovery, cache) a Phoenix PubSub/SSE streaming pro monitoring v reálném čase, metriky a broadcasting událostí.
-   **Capability registry**: Dynamické objevování schopností a kontroly kompatibility verzí umožňují klientům dotazovat se na instance podle podporovaných funkcí a sémantických version constraints.

---

## 3. Integrace s platformou & použití

`prismatic_mcp` je základní páteří pro distribuované AI operace — umožňuje hladkou koordinaci a řízení kontextu napříč AI ekosystémem Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Všechny MCP služby (vykonávání nástrojů, řízení kontextu, objevování instancí, snapshoty telemetrie) jsou vystaveny přes `prismatic_api`, což umožňuje programatický přístup pro různé komponenty platformy a externí AI služby.
-   **[Prismatic Academy (`/academy`)]**: Akademie nabízí pokročilé moduly o distribuovaných AI systémech, kontextovém inženýrství LLM, fault tolerance a mikroslužbové architektuře — využívá `prismatic_mcp` pro praktické demonstrace a případové studie.
-   **[Prismatic IDE (`/ide`)]**: Vývojáři používají IDE pro interakci s MCP instancemi, ladění kontextových toků, vývoj nových nástrojů pro AI a monitoring výkonu v reálném čase přes integrované dashboardy.
-   **[Prismatic Labs (`/labs`)]**: Prostředí Labs je klíčové pro zátěžové testování odolnosti MCP v různých scénářích selhání, benchmarking výkonu pod vysokou zátěží a simulaci výpadků instancí pro validaci mechanismů fault tolerance.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_mcp` se opírá o `prismatic_core` ohledně základních utilit, což zajišťuje konzistentní logování, integraci telemetrie a dodržování platformních standardů.
-   **[Prismatic Agents (`prismatic_agents`)]**: Hlavní konzumenti MCP služeb. AI agenti využívají `prismatic_mcp` pro koordinované LLM interakce, vykonávání nástrojů a udržení sdíleného kontextu při kolaboraci více agentů.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Poskytuje podkladovou perzistentní vrstvu pro Context Manager v `prismatic_mcp` a umožňuje sdílené ukládání stavu a koordinaci pro distribuované AI kontexty.
-   **[Prismatic IR/PVM (`prismatic_ir_pvm`)]**: Integruje se s `prismatic_ir_pvm` pro generování LLM-based Intermediate Representation (IR) a vykonávání workflow — využívá MCP pro řízení kontextu těchto dynamických procesů.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Využívá `prismatic_mcp` pro pokročilé úlohy zpracování přirozeného jazyka (NLP) a porozumění přirozenému jazyku (NLU), které vyžadují interakci s LLM a řízení kontextu.
-   **[Prismatic Audit (`prismatic_audit`)]**: Veškerá aktivita MCP — vykonávání nástrojů, změny kontextu a aktualizace stavu instancí — je pečlivě zaznamenávána v `prismatic_audit`, což poskytuje kompletní auditní stopu pro transparentnost a soulad s předpisy.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Zajišťuje, že řízení kontextu a LLM interakce zprostředkované `prismatic_mcp` dodržují etické směrnice a lidské hodnoty — monitoruje potenciální zkreslení nebo nesouladné chování.
-   **[App AI Safety (`app_ai_safety`)]**: Monitoruje MCP pro bezpečnostně kritické LLM interakce nebo vykonávání nástrojů a spouští upozornění či zásahy, pokud jsou detekovány potenciální rizika pro provoz platformy nebo chování AI.
-   **[App AI Transparency (`app_ai_transparency`)]**: Poskytuje komplexní auditní stopy pro všechny kontextové toky a LLM rozhodnutí spravované MCP, což zajišťuje odpovědnost a sledovatelnost v procesech řízených AI.

### 3.1 Rychlý start

#### Základní operace klienta (z libovolné Prismatic aplikace)

```elixir
alias Prismatic.MCP.Client

# Execute a tool on any available instance (round-robin routing)
{:ok, result} = Client.execute_tool("echo", %{message: "Hello Prismatic"})

# List available tools (cached for 1 hour by default)
{:ok, tools} = Client.list_tools()

# Get server capabilities (cached for 2 hours by default)
{:ok, description} = Client.describe()
```

#### Objevování & správa instancí

```elixir
alias Prismatic.MCP.Discovery

# Register a new MCP instance (e.g., a new Claude Code server)
{:ok, instance_id} = Discovery.register_instance(%{
  id: "claude-instance-1",
  url: "http://localhost:5000/mcp",
  capabilities: ["tools", "context_management"],
  metadata: %{region: "us-west", environment: "production"}
})

# List all registered instances
instances = Discovery.list_instances()

# Get the next available instance based on round-robin and health status
{:ok, instance} = Discovery.next_instance()
```

---

## 4. Klíčové moduly

-   `PrismaticMcp.Client`: Vysokoúrovňové API pro interakci s MCP instancemi včetně vykonávání nástrojů a popisu serveru.
-   `PrismaticMcp.Discovery`: Spravuje registraci instancí, health checks a round-robin směrování na dostupné MCP instance.
-   `PrismaticMcp.Worker`: Implementuje logiku HTTP klienta s connection poolingem (`Poolboy`), circuit breakery (`Fuse`) a retry logikou.
-   `PrismaticMcp.Cache`: ETS-backed cachování pro seznamy nástrojů, popisy a výsledky vykonávání s TTL-based expirací.
-   `PrismaticMcp.ContextManager`: Poskytuje cross-instance sdílené ukládání stavu s namespacy a TTL managementem pro perzistentní kontext.
-   `PrismaticMcp.CapabilityRegistry`: Spravuje dynamické objevování schopností, sémantické verzování a kontrolu kompatibility instancí.
-   `PrismaticMcp.PubSub`: Integruje se s Phoenix.PubSub pro broadcasting událostí v reálném čase a streaming Server-Sent Events (SSE).
-   `PrismaticMcp.Telemetry`: Zachycuje a vykazuje komplexní metriky napříč všemi vrstvami pro observabilitu.

---

## 5. Roadmap (plánované funkce pro budoucí fáze)

-   **Fáze 6: Router + Orchestrator**:
    -   Volba lídra (leader election) pro dynamickou správu instancí.
    -   Pokročilé strategie koordinace workerů a load balancingu.
-   **Fáze 7: UI LiveViews**:
    -   Dedikované LiveView dashboardy pro správu instancí a monitoring koordinace v reálném čase.
    -   Nástroje pro manuální zásahy a troubleshooting.
-   **Fáze 8: Pokročilé testování & dokumentace**:
    -   Komplexní synchronizační testy pro multi-instance nasazení.
    -   Detailní integrační testovací sada a deployment dokumentace.

---

## 6. Reference

-   [Model Context Protocol (MCP) — Anthropic (konceptuální)](https://www.anthropic.com/model-context-protocol) (placeholder, odkaz se může lišit)
-   [Distributed Systems — Martin Fowler](https://martinfowler.com/articles/distributed-systems-architecture.html) (konceptuální odkaz)
-   [Circuit Breaker Pattern — Martin Fowler](https://martinfowler.com/bliki/CircuitBreaker.html)
-   [Caching Strategies — Google Developers](https://developers.google.com/web/fundamentals/performance/optimizing-content-efficiency/http-caching) (konceptuální odkaz)
-   **[Zpět na přehled aplikací](../README.md)**

---

## Spojte se a přispějte

**Vytvořil [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source pod licencí [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Kontakt](mailto:korczis@gmail.com)
- [Vývojářský portál](/developers/) | [Architektura](/architecture/) | [Seznamte se s autorem](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_kernel`](../prismatic_kernel/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)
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

- `DaemonMetrics`
- `Mix.Tasks.Mcp.CleanupOrphans`
- `Mix.Tasks.Mcp.Daemon`
- `Mix.Tasks.Mcp.Serve`
- `Mix.Tasks.Mcp.Stdio`
- `Mix.Tasks.Mcp.Tools`
- `Mix.Tasks.Prismatic.Mcp.Doctor`
- `Mix.Tasks.Prismatic.Mcp.GenerateConfig`
- `Mix.Tasks.Prismatic.Mcp.Install`
- `Prismatic.MCP.AIADDiscovery`
- `Prismatic.MCP.ActTools`
- `Prismatic.MCP.Application`
- `Prismatic.MCP.AuditLog`
- `Prismatic.MCP.AutoBootOrchestrator`
- `Prismatic.MCP.Background.CoordinationEngine`
- `Prismatic.MCP.Background.RealtimeSync`
- `Prismatic.MCP.Background.StateStore`
- `Prismatic.MCP.Background.TaskQueue`
- `Prismatic.MCP.Blackboard`
- `Prismatic.MCP.Cache`
- `Prismatic.MCP.Capability`
- `Prismatic.MCP.Claude46Capabilities`
- `Prismatic.MCP.Claude46IntegrationGuide`
- `Prismatic.MCP.ClaudeClient`
- `Prismatic.MCP.Client`
- `Prismatic.MCP.Client.Worker`
- `Prismatic.MCP.CoercionEngine`
- `Prismatic.MCP.CollaborationStream`
- `Prismatic.MCP.ConfigGenerator`
- `Prismatic.MCP.ContentGuard`
- `Prismatic.MCP.Context`
- `Prismatic.MCP.Daemon`
- `Prismatic.MCP.DeploymentCoordinator`
- `Prismatic.MCP.Discovery`
- `Prismatic.MCP.ErrorTaxonomy`
- `Prismatic.MCP.Executor`
- `Prismatic.MCP.ExternalServerManager`
- `Prismatic.MCP.Foundation`
- `Prismatic.MCP.FuseStub`
- `Prismatic.MCP.HealthAggregator`
- `Prismatic.MCP.HealthChecker`
- `Prismatic.MCP.Integration.ThreeNLBridge`
- `Prismatic.MCP.MemoryTools`
- `Prismatic.MCP.ObserveTools`
- `Prismatic.MCP.OperateTools`
- `Prismatic.MCP.Orchestrator`
- `Prismatic.MCP.OrphanReaper`
- `Prismatic.MCP.ParameterProcessor`
- `Prismatic.MCP.ParentWatchdog`
- `Prismatic.MCP.PathGuard`
- `Prismatic.MCP.PerformanceMonitoring`
- `Prismatic.MCP.PubSub`
- `Prismatic.MCP.PvmInstruction`
- `Prismatic.MCP.QualityGateSystem`
- `Prismatic.MCP.ReasonTools`
- `Prismatic.MCP.ResultEnvelope`
- `Prismatic.MCP.Router`
- `Prismatic.MCP.Schema`
- `Prismatic.MCP.SchemaRegistry`
- `Prismatic.MCP.SearchTools`
- `Prismatic.MCP.SecurityPolicy`
- `Prismatic.MCP.SecurityValidationEngine`
- `Prismatic.MCP.SemanticRouter`
- `Prismatic.MCP.Server`
- `Prismatic.MCP.ServerHealthMonitor`
- `Prismatic.MCP.ServerManager`
- `Prismatic.MCP.ServerSupervisor`
- `Prismatic.MCP.Service.Generator`
- `Prismatic.MCP.ServiceBridge`
- `Prismatic.MCP.StdioTransport`
- `Prismatic.MCP.Stream`
- `Prismatic.MCP.StreamController`
- `Prismatic.MCP.StreamSupervisor`
- `Prismatic.MCP.Taxonomy`
- `Prismatic.MCP.Telemetry`
- `Prismatic.MCP.ToolRegistry`
- `Prismatic.MCP.ToolSpec`
- `Prismatic.MCP.Tools.Agents`
- `Prismatic.MCP.Tools.Blackboard`
- `Prismatic.MCP.Tools.Browser`
- `Prismatic.MCP.Tools.Browser.Driver`
- `Prismatic.MCP.Tools.Browser.Drivers.PrismaticBrowser`
- `Prismatic.MCP.Tools.ClaudeServices`
- `Prismatic.MCP.Tools.Epistemic`
- `Prismatic.MCP.Tools.HealthCheck`
- `Prismatic.MCP.Tools.IRPipeline`
- `Prismatic.MCP.Tools.OsintBridge`
- `Prismatic.MCP.Tools.PVMExecution`
- `Prismatic.MCP.Tools.Pack`
- `Prismatic.MCP.Tools.PlatformIntrospection`
- `Prismatic.MCP.Tools.Reload`
- `Prismatic.MCP.Tools.SEADF`
- `Prismatic.MCP.Tools.SessionContext`
- `Prismatic.MCP.Tools.SessionHygiene`
- `Prismatic.MCP.Tools.ThreeNL`
- `Prismatic.MCP.Topics.MyceliumTopics`
- `Prismatic.MCP.Transport`
- `Prismatic.MCP.VerifyTools`
- `Prismatic.MCP.WebSockAdapterStub`
- `PrismaticMcp`
- `PrismaticMcp.Client`
- `PrismaticMcp.Client.CommandRegistry`
- `PrismaticMcp.Client.Discovery`
- `PrismaticMcp.Client.EventStream`
- `PrismaticMcp.Client.Handshake`
- `PrismaticMcp.Client.ToolExecutor`
- `PrismaticMcp.Cooperation`
- `PrismaticMcp.Cooperation.Envelope`
- `PrismaticMcp.Cooperation.MCPTools`
- `PrismaticMcp.Cooperation.Session`
- `PrismaticMcp.Cooperation.Templates`
- `PrismaticMcp.Cooperation.ToolContract`
- `PrismaticMcp.Cooperation.Tools`
- `PrismaticMcp.Cooperation.TurnManager`
- `PrismaticMcp.Cooperation.Validator`
- `PrismaticMcp.Examples.MCPIntegrationExample`
- `State`
<!-- /RDME:MODULE-INDEX -->
