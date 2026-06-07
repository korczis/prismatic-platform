# Aplikace prismatic_blackboard — Sdílené znalostní úložiště (Prismatic Blackboard - Shared Knowledge Repository)

## 🇨🇿 Manažerské shrnutí

**prismatic_blackboard** implementuje klasický architektonický vzor Blackboard — centrální sdílené znalostní úložiště pro spolupráci multi-agentových systémů a koordinaci volně vázaných komponent v rámci Prismatic Platform. Tento vzor, původem z výzkumu řečového porozumění Hearsay-II, řeší komplexní, špatně strukturované problémy tím, že umožňuje různorodým, nezávislým "knowledge sources" (zdrojům znalostí) přispívat, číst a reagovat na dynamicky se vyvíjející informace. Modul kombinuje tři komponenty: blackboard (sdílená paměť backed by ETS), knowledge sources (nezávisle aktivované moduly — typicky Prismatic Agents) a control shell (orchestrace aktivace KS na základě stavu blackboardu). Podporuje publish/subscribe notifikace přes Phoenix.PubSub, TTL pro efemérní data a thread-safe paralelní přístup.

Z manažerského pohledu řeší prismatic_blackboard fundamentální problém koordinace v distribuovaných AI systémech. Tradiční tightly-coupled architektury vedou ke křehkým systémům, zatímco prosté message-passing produkuje neúnosný komunikační overhead. Blackboard architecture poskytuje elegantní řešení: agenti komunikují **nepřímo** přes sdílená data, což snižuje závislosti, podporuje modularitu a umožňuje horizontální škálování bez refaktoringu existujících komponent. Toto je klíčové pro kognitivní architektury, kde různé moduly (vnímání, paměť, uvažování, akce) musí spolupracovat v rámci globálního workspace.

Strategická hodnota spočívá v podpoře epistemic management — systematické správě znalostí, přesvědčení a justifikací napříč multi-agentovými systémy. prismatic_blackboard slouží jako persistence layer pro Model Context Protocol (MCP) konverzační kontext, koordinuje hypotézy mezi OSINT agenty, LLM agenty a lidskými operátory a poskytuje auditovatelný záznam evoluce sdílených znalostí prostřednictvím prismatic_audit. Pro komplexní investigace, kde různé typy expertizy musí být dynamicky kombinovány, je tento modul nezbytnou koordinační infrastrukturou.

## Original English content

# Prismatic Blackboard (`prismatic_blackboard`) - Shared Knowledge Repository (Blackboard Architecture)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-knowledge%20management-blue.svg)]()

## Abstract

`prismatic_blackboard` implements the classic Blackboard Architecture pattern, serving as a central, shared knowledge repository for multi-agent collaboration and loosely-coupled component coordination within the Prismatic Platform. It facilitates complex problem-solving by enabling diverse, independent knowledge sources to contribute, retrieve, and react to dynamically evolving information. With its event-driven notification system, concurrent access capabilities, and support for knowledge source activation, this module acts as the crucial coordination mechanism for multi-agent systems, hypothesis testing, and dynamic information exchange across disparate AI systems and human operators.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Solving complex, ill-structured problems that require diverse expertise and dynamic information exchange is a significant challenge in Artificial Intelligence. Traditional tightly-coupled architectures often lead to brittle systems, while simple message-passing can result in high communication overhead. The Blackboard Architecture pattern offers an elegant solution, which `prismatic_blackboard` leverages by integrating principles from:

-   **Blackboard Architecture Pattern:** This classic AI architectural pattern (originating from the Hearsay-II speech understanding system) consists of three main components:
    -   **The Blackboard:** A global database or shared memory where problem-solving data is posted. `prismatic_blackboard` embodies this component.
    -   **Knowledge Sources (KSs):** Independent, self-activating modules that respond to changes on the blackboard, contribute their expertise, and post new partial solutions. In the Prismatic Platform, [Prismatic Agents](#prismatic-agents) typically act as Knowledge Sources.
    -   **Control Shell:** Orchestrates the activation of knowledge sources based on the state of the blackboard, prioritizing relevant KSs to advance the problem-solving process. In Prismatic, this often maps to higher-level orchestrators like the `prismatic` core application.
    This pattern is particularly effective for problems where a clear solution path is unknown, and different types of knowledge need to be dynamically brought to bear.
-   **Multi-Agent Systems (MAS) Coordination:** The Blackboard serves as a powerful coordination mechanism for MAS. Agents communicate indirectly through shared data on the blackboard rather than direct peer-to-peer messaging, promoting loose coupling, modularity, and scalability. This reduces dependencies and simplifies agent design.
-   **Epistemic Management:** As a central knowledge repository, `prismatic_blackboard` is crucial for epistemic management—the systematic handling of knowledge, belief, and justification. It helps maintain the coherence, consistency, and timely availability of shared knowledge, essential for the reliable reasoning of AI agents.
-   **Cognitive Architectures:** The blackboard pattern has conceptual parallels in cognitive architectures, where a global workspace facilitates the interaction between different cognitive modules (e.g., perception, memory, reasoning, action), enabling integrated problem-solving.
-   **Event-Driven Architectures:** The publish/subscribe mechanism for state changes on the blackboard aligns with event-driven principles. Knowledge sources react to specific events (e.g., a new piece of data is posted, a hypothesis is updated), enabling reactive behavior and dynamic problem-solving.

---

## 2. Architecture & Design

`prismatic_blackboard` implements the central Blackboard component of the Blackboard Architecture pattern, facilitating dynamic knowledge sharing and coordination.

### 2.1 System Composition (Blackboard Architecture Pattern)

```mermaid
graph TD
    subgraph Control Layer
        A[Control Shell (e.g., prismatic)] -- Activates/Prioritizes --> B{Prismatic Blackboard};
    end

    subgraph "Prismatic Blackboard (prismatic_blackboard)"
        B -- Writes/Reads --> C[Shared Knowledge Repository (ETS-backed)];
        B -- Notifies Changes Via --> D[Event-Driven Notification System (PubSub)];
    end

    subgraph Knowledge Layer
        E[Knowledge Source 1 (e.g., OSINT Agent)] -- Writes/Reads --> C;
        E -- Subscribes To --> D;
        F[Knowledge Source 2 (e.g., LLM Agent)] -- Writes/Reads --> C;
        F -- Subscribes To --> D;
        G[Knowledge Source N (e.g., Human Operator)] -- Writes/Reads --> C;
        G -- Subscribes To --> D;
    end

    subgraph Prismatic Platform Services
        C -- Relies On --> H[Prismatic Core (Utilities)];
        C -- Benefits From --> I[Prismatic Storage ETS (Implementation)];
        D -- Utilizes --> J[Phoenix.PubSub];
        G -- Represented Via --> K[Prismatic Web (UI)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style C fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```text

### 2.2 Key Features

-   **Shared State**: A central repository for multi-agent collaboration, allowing independent components to access and update common problem-solving data.
-   **Event-Driven**: Implements a publish/subscribe pattern for state changes, enabling knowledge sources to react asynchronously and efficiently to relevant updates on the blackboard.
-   **Knowledge Sources**: Designed to seamlessly integrate with independent components ([Prismatic Agents](#prismatic-agents)) that contribute their expertise by posting or modifying knowledge items.
-   **Control Shell Support**: Provides mechanisms to facilitate a higher-level control component (e.g., the `prismatic` application) that orchestrates knowledge source activation based on the current state of the blackboard.
-   **Concurrent Access**: Built on Elixir/OTP's concurrent primitives ([ETS](#ets-erlang-term-storage)), ensuring thread-safe read/write operations with high performance.
-   **TTL Support**: Allows for time-based data expiration, enabling management of transient knowledge and preventing blackboard bloat.
-   **Context Management**: Serves as a fundamental component for context management in complex dialogues and problem-solving sessions, particularly for LLM-driven interactions using [MCP (Model Context Protocol)](#mcp-model-context-protocol).

---

## 3. Platform Integration & Usage

`prismatic_blackboard` is a foundational component for facilitating sophisticated multi-agent collaboration and dynamic knowledge coordination across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: High-level knowledge items and state changes on the blackboard can be exposed or queried via the `prismatic_api`, enabling external systems to participate in collaborative problem-solving.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers modules on multi-agent systems, blackboard architectures, knowledge representation, and collaborative AI problem-solving, with practical exercises using `prismatic_blackboard`.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to instrument new knowledge sources, visualize the dynamic state of the blackboard, and debug complex multi-agent workflows.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating complex problem-solving scenarios, stress-testing the blackboard's performance under high contention, and evaluating the efficacy of different control strategies.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_blackboard` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents within the `prismatic_agents` framework are the primary knowledge sources, posting partial solutions, hypotheses, and data to the blackboard, and reacting to updates from other agents or the control shell.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Utilizes the blackboard for robust context management in multi-turn natural language conversations, particularly for LLM-driven interactions, storing conversation history and shared facts.
-   **[Prismatic Nabla (`prismatic_nabla`)]**: As the epistemic engine, `prismatic_nabla` can leverage the blackboard as a dynamic source of information for its reasoning processes and contribute derived knowledge back to it.
-   **[Prismatic Audit (`prismatic_audit`)]**: All significant changes to knowledge items on the blackboard are subject to auditing by `prismatic_audit`, providing a verifiable and immutable record of knowledge evolution.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Metacognitive analysis of blackboard content and agent interactions can help identify inconsistencies or biases in shared knowledge, crucial for maintaining AI alignment.
-   **[App AI Metacognitive (`app_ai_metacognitive`)]**: Metacognitive agents can analyze the evolution of knowledge on the blackboard, detecting reasoning patterns, biases, and uncertainties in the collective problem-solving process.
-   **[Prismatic Bifurcation (`prismatic_bifurcation`)]**: The blackboard can serve as a repository for time-series data or state variables from dynamic systems, enabling `prismatic_bifurcation` to detect critical transitions.
-   **[MCP (Model Context Protocol)](#mcp-model-context-protocol)**: The blackboard is the underlying persistence layer for managing conversation context as defined by the MCP.

### 3.1 Quick Start

```elixir
# Start blackboard
{:ok, pid} = PrismaticBlackboard.start_link(name: :investigation)

# Write to blackboard
:ok = PrismaticBlackboard.write(:investigation, :findings, %{
  source: "web_crawler",
  data: %{urls: ["http://example.com"]},
  ttl: :timer.seconds(3600) # Optional TTL for ephemeral knowledge
})

# Read from blackboard
{:ok, findings} = PrismaticBlackboard.read(:investigation, :findings)

# Subscribe to changes (via Phoenix.PubSub)
:ok = PrismaticBlackboard.subscribe(:investigation, :findings)
# In a GenServer or LiveView, handle_info({:blackboard_update, :findings, new_value})

# Query multiple keys
{:ok, state} = PrismaticBlackboard.query(:investigation, [:findings, :entities])
```

---

## 4. Key Modules

-   `PrismaticBlackboard.Supervisor`: The top-level supervisor for the blackboard system.
-   `PrismaticBlackboard.Blackboard`: The core GenServer implementing the shared knowledge repository.
-   `PrismaticBlackboard.KnowledgeSourceBehavior`: Defines the interface for independent knowledge sources.
-   `PrismaticBlackboard.ControlShellBehavior`: Defines the interface for orchestration logic.
-   `PrismaticBlackboard.QueryEngine`: Provides advanced querying capabilities for blackboard content.
-   `PrismaticBlackboard.PubSubAdapter`: Manages event-driven notifications for state changes.
-   `PrismaticBlackboard.ETSStore`: Internal ETS-based storage for high-performance concurrent access.

---

## 5. References

-   [Blackboard Systems - Wikipedia](https://en.wikipedia.org/wiki/Blackboard_system)
-   [Hearsay-II: A Blackboard-Style System - ACM Digital Library](https://dl.acm.org/doi/10.1145/360252.360256) (historical example)
-   [Multi-Agent Systems - Wooldridge, M.](https://www.wiley.com/en-us/An+Introduction+to+MultiAgent+Systems%2C+2nd+Edition-p-9780470519462) (conceptual link)
-   [Epistemic Management in AI - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/epistemology-ai/) (conceptual link)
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

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_3nl`](../prismatic_3nl/README.md)
- [`prismatic_algorithms`](../prismatic_algorithms/README.md)
- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_prisc`](../prismatic_prisc/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `CircuitBreaker`
- `PrismaticBlackboard`
- `PrismaticBlackboard.Application`
- `PrismaticBlackboard.Coordination`
- `PrismaticBlackboard.Distributed`
- `PrismaticBlackboard.HealthCheck`
- `PrismaticBlackboard.HealthCheck.Server`
- `PrismaticBlackboard.Memory`
- `PrismaticBlackboard.Persistence`
- `PrismaticBlackboard.ProductionErrorHandling`
- `PrismaticBlackboard.Query`
- `PrismaticBlackboard.Query.Builder`
- `PrismaticBlackboard.Query.Executor`
- `PrismaticBlackboard.Query.Language`
- `PrismaticBlackboard.Query.Optimizer`
- `PrismaticBlackboard.Query.Supervisor`
- `PrismaticBlackboard.Storage`
- `PrismaticBlackboard.Storage.Supervisor`
- `PrismaticBlackboard.Telemetry`
- `PrismaticBlackboard.Telemetry.Supervisor`
- `State`
<!-- /RDME:MODULE-INDEX -->
