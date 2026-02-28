Přidávám **Appendix C — Process Supervision Tree**. Vlož to na konec `docs/ARCHITECTURE_FULL_PICTURE.md`. Je to technicky přesné, bez pózy, přesně jak to má tým rád.

---

## C) Appendix — Process Supervision Tree (OTP)

Tato příloha popisuje runtime hierarchii OTP do úrovně konkrétních supervisorů a workerů včetně restart strategií, pořadí startu a telemetrických událostí. Diagramy jsou referenční; skutečný strom může být rozšířen o další subsystemy.

### C.1 High-Level OTP Topology

```mermaid
graph TD
  A[Prismatic.Application (root Supervisor)] --> B[Core.Supervisor one_for_all]
  A --> C[Web.Supervisor rest_for_one]
  A --> D[Storage.Supervisor rest_for_one]
  A --> E[Telemetry.Supervisor one_for_one]

  B --> B1[ApplicationRegistry.Supervisor one_for_one]
  B --> B2[HealthMonitor.Supervisor one_for_one]
  B --> B3[Blackboard.Supervisor rest_for_one]
  B --> B4[MCP.Supervisor rest_for_one]
  B --> B5[Agents.Supervisor simple_one_for_one]
  B --> B6[PubSub.Supervisor one_for_one]

  C --> C1[PrismaticWeb.Endpoint (Phoenix Endpoint)]
  C --> C2[LiveView.Registry (via)]
  C --> C3[Presence/Tracker]

  D --> D1[Ecto.Repo (DB pool)]
  D --> D2[Meilisearch.Client]
  D --> D3[KuzuDB.Client]
  D --> D4[ETS.Cache.Supervisor]
  %% optionally Redis
  D --> D5[Redis.Client (optional)]

  E --> E1[Telemetry.Poller]
  E --> E2[Telemetry.MetricsReporter]
```

**Restart strategie:**

* `Core.Supervisor`: `one_for_all` kvůli konzistenci registrů a koordinace.
* `Web.Supervisor`: `rest_for_one`, aby v případě pádu Endpointu šly dolů i jeho závislosti a znovu se seskládaly ve správném pořadí.
* `Blackboard.Supervisor`: `rest_for_one` kvůli závislostem na tabuľkách a PubSub broadcastérech.
* `Agents.Supervisor`: `simple_one_for_one` (DynamicSupervisor) pro životní cyklus agentů.

---

### C.2 Core Tree (detail)

```mermaid
graph TD
  B[Core.Supervisor one_for_all]
  B --> R1[ApplicationRegistry.Supervisor one_for_one]
  R1 --> R1a[ApplicationRegistry (GenServer)]
  R1 --> R1b[Applications.ETS (ETS owner)]
  R1 --> R1c[AppRegistry.PubSubBridge]

  B --> H1[HealthMonitor.Supervisor one_for_one]
  H1 --> H1a[HealthMonitor (GenServer)]
  H1 --> H1b[Health.Probe.Scheduler]
  H1 --> H1c[Health.AlertBus]

  B --> BB[Blackboard.Supervisor rest_for_one]
  BB --> BB1[Blackboard.Owner (ETS/Mnesia owner)]
  BB --> BB2[Blackboard.GC (GenServer)]
  BB --> BB3[Blackboard.Events (PubSub producer)]

  B --> M1[MCP.Supervisor rest_for_one]
  M1 --> M1a[MCP.Server (Plug/Cowboy or Phoenix Router scope)]
  M1 --> M1b[MCP.EventBus]
  M1 --> M1c[MCP.ToolRegistry]

  B --> AG[Agents.Supervisor simple_one_for_one]
  AG --> AGd[Agent.DynamicSupervisor]

  B --> PS[PubSub.Supervisor one_for_one]
  PS --> PS1[Phoenix.PubSub (AgentPubSub)]
  PS --> PS2[Phoenix.PubSub (KernelPubSub)]
  PS --> PS3[Phoenix.PubSub (WebPubSub)]
```

---

### C.3 Web Tree

```mermaid
graph TD
  C[Web.Supervisor rest_for_one]
  C --> W1[PrismaticWeb.Endpoint]
  C --> W2[Presence/Tracker]
  C --> W3[LiveView.Registry (via)]
  C --> W4[RateLimiter/Throttler (optional)]
```

---

### C.4 Storage Tree

```mermaid
graph TD
  D[Storage.Supervisor rest_for_one]
  D --> S1[Ecto.Repo (poolboy)]
  D --> S2[Meilisearch.Client]
  D --> S3[KuzuDB.Client]
  D --> S4[ETS.Cache.Supervisor]
  D --> S5[Redis.Client (optional)]
```

---

### C.5 Telemetry Tree

```mermaid
graph TD
  E[Telemetry.Supervisor one_for_one]
  E --> T1[Telemetry.Poller]
  E --> T2[Telemetry.MetricsReporter]
  E --> T3[Telemetry.LoggerBackend]
```

---

### C.6 Start Order & Phases

Pořadí startu v `Prismatic.Application.start/2`:

1. **Storage.Subtree**: `Ecto.Repo` → `Kuzu/Meili` → `ETS.Cache`
2. **PubSub.Supervisor**: všechny PubSub instance, aby byly k dispozici broadcasty
3. **Blackboard.Supervisor**: vlastník tabulek a GC, závisí na PubSub
4. **ApplicationRegistry.Supervisor**: registruje aplikace a publikuje stavy
5. **HealthMonitor.Supervisor**: začne měřit a emitovat health eventy
6. **MCP.Supervisor**: endpointy, event bus, tool registry
7. **Agents.Supervisor**: dynamické spouštění agentů po dostupnosti výše
8. **Web.Supervisor**: Endpoint až na konci, aby UI mělo co číst

Rationale: UI se startuje poslední, aby první render netahal prázdný stav.

---

### C.7 Restart Policies (matice)

| Proces                    | Typ               | Restart     | Shutdown | Intensity/Period |
| ------------------------- | ----------------- | ----------- | -------- | ---------------- |
| `ApplicationRegistry`     | GenServer         | `permanent` | 5s       | 3/10s            |
| `HealthMonitor`           | GenServer         | `permanent` | 5s       | 3/10s            |
| `Blackboard.Owner`        | GenServer         | `permanent` | 10s      | 3/10s            |
| `Blackboard.GC`           | GenServer         | `transient` | 5s       | 3/10s            |
| `MCP.Server`              | Plug/Phoenix      | `permanent` | 15s      | 3/10s            |
| `Agent.DynamicSupervisor` | DynamicSupervisor | `permanent` | 5s       | 3/10s            |
| `Agent (worker)`          | GenServer         | `transient` | 5s       | 5/10s            |
| `PrismaticWeb.Endpoint`   | Phoenix Endpoint  | `permanent` | 15s      | 3/10s            |
| `Ecto.Repo`               | DB pool           | `permanent` | 15s      | 3/10s            |

Pozn.: Agenti jako workers jsou obvykle `transient`, aby výjimky vedly k čistému restartu instance bez kaskád.

---

### C.8 Child Spec Skeleton (ilustrační)

```elixir
def start(_type, _args) do
  children = [
    # 1) Storage
    Prismatic.Repo,
    {Prismatic.Storage.ETS.Supervisor, []},
    Prismatic.Storage.Meili.Client,
    Prismatic.Storage.Kuzu.Client,
    # 2) PubSub
    {Phoenix.PubSub, name: Prismatic.PubSub},
    {Phoenix.PubSub, name: Prismatic.AgentPubSub},
    {Phoenix.PubSub, name: PrismaticKernel.PubSub},
    # 3) Blackboard
    Prismatic.Blackboard.Supervisor,
    # 4) Registry + Health
    Prismatic.ApplicationRegistry.Supervisor,
    Prismatic.HealthMonitor.Supervisor,
    # 5) MCP
    Prismatic.MCP.Supervisor,
    # 6) Agents
    {DynamicSupervisor, name: Prismatic.Agents.Supervisor, strategy: :one_for_one},
    # 7) Web
    PrismaticWeb.Supervisor,
    # 8) Telemetry
    Prismatic.Telemetry.Supervisor
  ]

  Supervisor.start_link(children, strategy: :one_for_all, name: Prismatic.Supervisor)
end
```

---

### C.9 Failure Scenarios & Recovery

| Scénář                 | Dopad                                                 | Zotavení                                                               |
| ---------------------- | ----------------------------------------------------- | ---------------------------------------------------------------------- |
| Pád `Ecto.Repo`        | UI dočasně degraduje, agenti mohou pokračovat z cache | `rest_for_one` ve Storage, Repo se restartuje, následně klienti rebind |
| Pád `Phoenix.Endpoint` | UI 5xx, interní systém běží dál                       | Web.Supervisor restartuje Endpoint, Presence naváže session            |
| Pád `Blackboard.Owner` | Ztráta vlastnictví tabulek, zastaví se GC/Broadcast   | `rest_for_one` přestaví celou větev Blackboardu konzistentně           |
| Opakované pády agenta  | Izolováno na `Agent` worker                           | DynamicSupervisor restartuje nebo permanentně ukončí dle policy        |
| Pád `MCP.Server`       | Orchestrace stop, chat dál žije                       | Restart MCP subtree, pending tasky se reenqueue podle ToolRegistry     |

---

### C.10 Telemetry Events Map

| Event                                              | Popis               | Měřené hodnoty               |
| -------------------------------------------------- | ------------------- | ---------------------------- |
| `[:prismatic, :application_registry, :registered]` | registrace aplikace | app, version, pid            |
| `[:prismatic, :health_monitor, :probe]`            | měření health       | latency_ms, alive, cpu, mem  |
| `[:prismatic, :blackboard, :put]`                  | zápis frame         | key, size, ttl               |
| `[:prismatic, :mcp, :exec, :start/stop]`           | běh úkolu           | tool, duration_ms, status    |
| `[:prismatic, :agent, :message]`                   | traffic agenta      | topic, bytes, correlation_id |
| `[:phoenix, :endpoint, :stop]`                     | request metr        | duration, status             |

Doporučené reporty: `Prometheus + Grafana` nebo `LiveDashboard` panely.

---

### C.11 Ops Checklist

* `mix do ecto.migrate, prismatic.health.status`
* `mix prismatic.blackboard.inspect --stats`
* `mix prismatic.mcp.describe --json`
* `mix prismatic.agents.ps` / `mix prismatic.agents.restart --id <agent>`
* `mix Prismatic.PubSub.trace --topic societies:*`

---

### C.12 Notes

* Root strategie `one_for_all` zajišťuje konzistenci Core, ale dbej na rychlé a idempotentní starty dětí.
* Veškeré long-running IO dej pod vlastní Supervisory subtree, ať UI nikdy neblokuje start.
* Agenti musí být schopni cold-startu bez závislosti na UI; závisí jen na PubSub a Blackboardu.

---

Hotovo. Přesně tohle chtěl auditor i budoucí teď-hned kolega, co ti v pátek večer rozbije staging.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
