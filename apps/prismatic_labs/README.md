# Prismatic Labs (`prismatic_labs`) — Sandboxované experimentální prostředí

## 🇨🇿 Manažerské shrnutí

`prismatic_labs` je produkční sandboxované experimentální prostředí pro bezpečný vývoj kognitivních modelů, agentní experimentaci a live coding. Slouží jako kritický most mezi vývojem v `/ide` a produkčním nasazením — umožňuje analýzu chování, měření výkonu a stabilizační validaci v kontrolovaném, observovatelném prostředí. Implementuje plnou OTP supervizi s izolací procesů, monitoringem zdrojů a kompletním auditním záznamem.

**Čtyři typy laboratoří:**

1. **Playbook Labs** — workflow execution se state managementem (`template_render`, `code_check`, `evaluate`).
2. **Blackboard Labs** — multi-agent koordinace přes sdílenou paměť (`read`, `write`, `subscribe`, `notify`).
3. **Lean4 Labs** — theorem proving a formální verifikace (`type_check`, `prove_theorem`, `evaluate`, `import`).
4. **Smalltalk Labs** — objektově orientované live coding prostředí (`evaluate`, `inspect`, `define_class`, `send_message`).

**Bezpečnostní vrstva:**

- **Process izolace** — každá session vlastní supervizní strom; pád testovaného agenta nezasáhne ostatní experimenty.
- **Resource limity** — hard memory přes `:max_heap_size`, real-time CPU monitoring, automatické timeouty (`max_execution_time_ms`), omezení message queue.
- **Klasifikační úrovně** — `:public` / `:internal` / `:confidential` / `:secret` / `:top_secret`.
- **Role-based kvóty** — admin / power_user / regular_user / guest, řízené `max_concurrent_sessions`, `max_memory_mb`, `max_cpu_percent`, `max_daily_executions`.
- **Audit trail** — IP, user agent, klasifikace, výsledky exekuce do tabulky `labs_audit`.

**Architektura:** OTP aplikace s GenServery `SandboxManager` (spawn/cleanup), `ResourceMonitor` (tracking), `SessionManager` (lifecycle), `Telemetry`. 4 databázové tabulky (`labs_sessions`, `labs_executions`, `labs_quotas`, `labs_audit`), 4 lab-specific executory.

**Stav:** ✅ COMPLETE, production-ready, verze 1.0.0, ~3 200 LOC, full unit + integration testy. Mountováno přes `/labs` LiveView routes, REST API auto-discovery na portu 4004.

---

## Original English content

## Abstract

Prismatic Labs provides a high-fidelity, sandboxed environment for the experimentation, stress-testing, and validation of autonomous agents, complex algorithms, and distributed systems developed on the Prismatic Platform. It serves as the critical bridge between initial development in the `/ide` and deployment to production, enabling developers to analyze behavior, measure performance, and ensure stability in a controlled, observable setting.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Deploying complex and autonomous systems into production carries inherent risks. Unforeseen interactions, performance bottlenecks, and cascading failures can emerge under real-world conditions. Prismatic Labs mitigates these risks by providing an environment built on established engineering principles:

- **Digital Twin:** The Labs environment acts as a "digital twin" of the core Prismatic Platform. It runs the same supervision structure and core services, providing a realistic simulation of the production environment where experiments can be conducted without impacting live systems.
- **Chaos Engineering:** The Labs are designed to facilitate chaos experiments. Developers can inject faults, simulate network partitions, or induce high load to proactively discover and remedy systemic weaknesses before they manifest in production.
- **Scientific Method:** The Labs encourage a hypothesis-driven approach to development. A developer forms a hypothesis about their system's behavior, designs an experiment to test it, runs it in the Labs, and analyzes the resulting data to validate or refute the hypothesis.

### 1.2 Algorithmic Approach

- **Scenario Simulation:** The Labs use a scenario-based engine to simulate different world states and event streams, allowing for the repeatable testing of agents under specific conditions.
- **Resource Metering:** All processes within a Labs experiment are metered for CPU, memory, and message queue length, providing detailed performance data and preventing any single experiment from consuming excessive resources.

---

## 2. Architecture & Design

### 2.1 System Composition

Prismatic Labs is an application that dynamically creates isolated, supervised sandboxes for running experiments. It collects metrics and reports on the outcome.

```mermaid
graph TD
    subgraph "Platform UI / API"
        A[User Defines Experiment] -- Starts --> B[Experiment Runner];
    end
    subgraph "Prismatic Labs"
        B -- Creates --> C{Sandbox};
        C -- Spawns --> D[Agent/System Under Test];
        C -- Simulates --> E[Scenario Manager];
        C -- Monitors --> F[Metrics Collector];
    end
    subgraph "Sandbox Internal"
        D -- Interacts with --> G[Mirrored Core Services];
        E -- Feeds Events to --> D;
    end
    F -- Reports to --> H[(Results Database)];
```elixir

### 2.2 Supervision Tree

Each experiment runs within its own dynamically created supervision tree. This is the core safety mechanism of the Labs. If an agent or system under test crashes, its entire supervision tree is torn down, but it has no effect on the `ExperimentRunner` or any other concurrent experiments. This provides maximum isolation.

### 2.3 Data Flow

1.  A developer submits an "Experiment Definition" (a data structure specifying the code to run, the scenario, and duration) to the `ExperimentRunner`.
2.  The `ExperimentRunner` validates the definition and spins up a new `Sandbox` process.
3.  The `Sandbox` creates a new supervision tree and starts the specified agent/system.
4.  The `ScenarioManager` begins feeding simulated events to the system under test.
5.  The `MetricsCollector` attaches to the sandboxed processes and begins recording performance data.
6.  At the conclusion of the experiment (either by timeout or completion), the sandbox is destroyed, and the collected metrics are persisted for analysis.

---

## 3. Implementation Details

### 3.1 Key Modules

- `Labs.ExperimentRunner`: A GenServer that manages the queue of experiments and their lifecycles.
- `Labs.Sandbox`: A module responsible for creating and tearing down the isolated supervision trees for each experiment.
- `Labs.MetricsCollector`: Uses `:telemetry` and process monitoring functions to gather detailed performance data from within a sandbox.
- `Labs.ScenarioManager`: A data-driven engine that can play back predefined event sequences or generate procedural scenarios.

### 3.2 State Management

- **Experiment Definitions:** Scenarios and experiment definitions are stored as data files (e.g., JSON or YAML) and are loaded by the `ScenarioManager` on demand.
- **Experiment Results:** The raw metrics and final reports from each experiment are stored persistently in a database, allowing for historical comparison and trend analysis.

---

## 4. API Specification

### 4.1 Public Interface

The Labs are controlled via a programmatic API for defining and launching experiments.

```elixir
@doc "Defines an experiment to be run in the labs."
@type experiment_def :: %{
  name: String.t(),
  system_under_test: module,
  scenario: String.t(),
  duration: :timer.seconds
}

@doc "Submits an experiment to the runner."
@spec run_experiment(def :: experiment_def) :: {:ok, experiment_id :: integer} | {:error, :invalid_def}
```text

---

## 5. Platform Integration & Usage

Prismatic Labs is where theory meets practice. It is the designated space for rigorous, evidence-based validation of new components.

- **[Prismatic IDE (`/ide`)](../app_ide/README.md)**: The code for agents and systems to be tested in the Labs is written and refined in the IDE. The IDE may feature a "Send to Labs" button for seamless integration.
- **[Prismatic Academy (`/academy`)](../prismatic_academy/README.md)**: The Academy provides courses on advanced topics like performance tuning and resilient system design, with practical exercises that must be completed and verified within the Labs.
- **[Prismatic API (`/api`)](../prismatic_api/README.md)**: The systems running inside a Labs sandbox interact with a mirrored version of the API, ensuring that they are being tested against a realistic dependency environment.

### 5.1 Installation

To include the Labs in the platform, add it to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_labs, in_umbrella: true}
    ...
  ]
end
```

And mount the Labs routes in your main `router.ex`:

```elixir
# in prismatic_web/lib/prismatic_web/router.ex
scope "/labs", PrismaticLabs.Web do
  pipe_through :browser
  live "/", ExperimentLive, :index
  live "/experiments/:id", ExperimentLive, :show
end
```

---

## 6. References

- [Digital Twin: Manufacturing Excellence through Virtual Factory Replication](https://www.researchgate.net/publication/316814343_Digital_Twin_Manufacturing_Excellence_through_Virtual_Factory_Replication)
- [Chaos Engineering by Netflix](https://netflix.github.io/chaosmonkey/)
- **[Back to Apps Overview](../README.md)**

---

## Cross-References

### Related Applications

| App | Relationship | Link |
|-----|-------------|------|
| **Prismatic IDE** | Development source -- code written in the IDE is deployed to Labs for testing and validation | [app_ide](../app_ide/README.md) |
| **Prismatic Academy** | Learning integration -- Academy exercises and katas execute within Labs sandboxes; Labs provides the execution layer for all interactive case content | [prismatic_academy](../prismatic_academy/README.md) |
| **Prismatic API** | REST gateway -- Labs session and execution APIs are auto-discovered and exposed via REST on port 4004 | [prismatic_api](../prismatic_api/README.md) |
| **Prismatic Auth** | Authorization -- Labs sessions enforce role-based quotas and access control via platform RBAC | [prismatic_auth](../prismatic_auth/README.md) |
| **Prismatic Safety** | Safety infrastructure -- circuit breakers, rate limiting, and quality floor enforcement protect sandbox operations | [prismatic_safety](../prismatic_safety/README.md) |
| **Prismatic Web** | Host application -- Labs UI is mounted as LiveView routes within the web interface on port 4000 | [prismatic_web](../prismatic_web/README.md) |
| **Prismatic Telemetry** | Observability -- Labs operations emit telemetry events for resource monitoring and performance tracking | [prismatic_telemetry](../prismatic_telemetry/README.md) |
| **Prismatic Lean** | Formal verification -- Lean4 Labs provide theorem proving and type checking capabilities via the Lean4 executor | [prismatic_lean](../prismatic_lean/README.md) |
| **Prismatic Blackboard** | Shared memory -- Blackboard Labs leverage the blackboard architecture for multi-agent coordination experiments | [prismatic_blackboard](../prismatic_blackboard/README.md) |
| **Prismatic Core** | Core traits -- provides fundamental traits, protocols, and utilities shared across Labs modules | [prismatic_core](../prismatic_core/README.md) |
| **Prismatic Kernel** | ProductGate -- application gating and feature flag support for Labs feature rollout | [prismatic_kernel](../prismatic_kernel/README.md) |

### Architecture Documentation

| Document | Description | Link |
|----------|-------------|------|
| Labs Architecture Summary | High-level architecture of the Labs sandbox system | [docs/architecture/LABS-ARCHITECTURE-SUMMARY.md](../../docs/architecture/LABS-ARCHITECTURE-SUMMARY.md) |
| Labs Framework Architecture | Detailed framework design for sandboxed execution | [docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md](../../docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md) |
| Labs Implementation Roadmap | Phased implementation plan for Labs features | [docs/architecture/LABS-IMPLEMENTATION-ROADMAP.md](../../docs/architecture/LABS-IMPLEMENTATION-ROADMAP.md) |
| Labs Technical Specifications | Technical specs for execution environments and resource limits | [docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md](../../docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md) |
| Cross-Component Integration | Integration patterns across platform components | [docs/architecture/cross-component-integration.md](../../docs/architecture/cross-component-integration.md) |
| IDE LiveView Architecture | IDE architecture that integrates with Labs for code execution | [docs/architecture/prompt-ide-liveview.md](../../docs/architecture/prompt-ide-liveview.md) |

### Glossary Terms

| Term | Definition Link |
|------|----------------|
| Process Isolation | [sites/promo/content/glossary/process-isolation.md](../../sites/promo/content/glossary/process-isolation.md) |
| Supervision Tree | [sites/promo/content/glossary/supervision-tree.md](../../sites/promo/content/glossary/supervision-tree.md) |
| Dynamic Supervisor | [sites/promo/content/glossary/dynamic-supervisor.md](../../sites/promo/content/glossary/dynamic-supervisor.md) |
| GenServer | [sites/promo/content/glossary/genserver.md](../../sites/promo/content/glossary/genserver.md) |
| OTP | [sites/promo/content/glossary/otp.md](../../sites/promo/content/glossary/otp.md) |
| LiveView | [sites/promo/content/glossary/liveview.md](../../sites/promo/content/glossary/liveview.md) |
| Audit Trail | [sites/promo/content/glossary/audit-trail.md](../../sites/promo/content/glossary/audit-trail.md) |
| ETS | [sites/promo/content/glossary/ets.md](../../sites/promo/content/glossary/ets.md) |
| Ecto | [sites/promo/content/glossary/ecto.md](../../sites/promo/content/glossary/ecto.md) |
| Telemetry | [sites/promo/content/glossary/telemetry.md](../../sites/promo/content/glossary/telemetry.md) |
| Chaos Engineering | [sites/promo/content/glossary/chaos-engineering.md](../../sites/promo/content/glossary/chaos-engineering.md) |
| Registry (OTP) | [sites/promo/content/glossary/registry-otp.md](../../sites/promo/content/glossary/registry-otp.md) |
| Platform Glossary | [docs/PLATFORM_GLOSSARY.md](../../docs/PLATFORM_GLOSSARY.md) |

### Platform Resources

| Resource | Link |
|----------|------|
| Platform Documentation | [CLAUDE.md](../../CLAUDE.md) |
| Apps Overview | [apps/README.md](../README.md) |
| Agent Registry | [.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [.aiad/README.md](../../.aiad/README.md) |
| Quality DNA | [.claude/quality-dna/](../../.claude/quality-dna/) |
| Knowledge Index | [.claude/KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`test/`](./test/README.md) — see for module/test layout

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticLabs`
- `PrismaticLabs.Application`
- `PrismaticLabs.Context`
- `PrismaticLabs.Executors.BlackboardExecutor`
- `PrismaticLabs.Executors.Lean4Executor`
- `PrismaticLabs.Executors.PlaybookExecutor`
- `PrismaticLabs.Executors.SmalltalkExecutor`
- `PrismaticLabs.ResourceMonitor`
- `PrismaticLabs.SandboxManager`
- `PrismaticLabs.Schemas.LabAudit`
- `PrismaticLabs.Schemas.LabExecution`
- `PrismaticLabs.Schemas.LabQuota`
- `PrismaticLabs.Schemas.LabSession`
- `PrismaticLabs.SessionManager`
- `PrismaticLabs.Telemetry`
<!-- /RDME:MODULE-INDEX -->
