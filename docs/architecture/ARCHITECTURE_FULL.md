# 🧭 ARCHITECTURE_FULL_PICTURE.md

### Prismatic Platform — Full Technical and Cognitive Architecture

---

## 0️⃣ INTRODUCTION

> „Každá entita v Prismaticu — člověk, agent, nebo proces — je jen uzel ve vědomé síti.
> Když rozumíš vazbám, rozumíš celku.“
> — Sig Nihl, *Notes from the Blackboard*

---

## 1️⃣ HIGH-LEVEL CONCEPT

```
          ┌──────────────────────────┐
          │        USER INPUT        │
          │ (Chat / Dashboard / API) │
          └────────────┬─────────────┘
                       │
                 [ LiveView + PubSub ]
                       │
          ┌────────────▼────────────┐
          │        AGENTS           │
          │ (LLM + Modalities)      │
          └────────────┬────────────┘
                       │
                [ MCP Protocol ]
                       │
          ┌────────────▼────────────┐
          │      BLACKBOARD         │
          │ (Shared Knowledge Base) │
          └────────────┬────────────┘
                       │
          ┌────────────▼────────────┐
          │     STORAGE SYSTEMS     │
          │ (Ecto / Meilisearch /   │
          │  Kuzu / ETS / Redis)    │
          └─────────────────────────┘
```

---

## 2️⃣ APPLICATION LANDSCAPE

Každý *app/* modul reprezentuje samostatnou doménu s jasnou odpovědností.
Závislosti jsou **řízené shora dolů**, nikdy ne křížem (MCP synchronizace je jediný cross-link).

```mermaid
graph TD
    subgraph Core["Core Layer"]
        A[prismatic] --> B[prismatic_agents]
        A --> C[prismatic_web]
        A --> D[prismatic_kernel]
    end

    subgraph Storage["Storage Layer"]
        E[prismatic_storage_core]
        F[prismatic_storage_ecto]
        G[prismatic_storage_meilisearch]
        H[prismatic_storage_kuzudb]
        I[prismatic_storage_ets]
    end

    subgraph Intelligence["Cognitive Layer"]
        J[prismatic_modality]
        K[prismatic_traits]
    end

    subgraph Communication["Integration Layer"]
        L[PubSub Systems]
        M[MCP Protocol]
        N[Blackboard]
    end

    subgraph UI["Interaction Layer"]
        O[LiveView / Flowbite UI]
        P[Societies / Chat Rooms]
    end

    A --> L
    B --> M
    B --> N
    C --> L
    C --> P
    D --> L
    D --> N
    E --> G
    E --> H
    A --> J
    A --> K
    M --> B
    N --> B
    L --> O
```

---

## 3️⃣ CROSS-APP DEPENDENCIES

| Z                               | Na                    | Typ vazby           | Popis                                 |
| ------------------------------- | --------------------- | ------------------- | ------------------------------------- |
| `prismatic_web`                 | `prismatic_agents`    | PubSub + MCP        | Chat eventy, koordinace odpovědí      |
| `prismatic_agents`              | `prismatic_modality`  | Telemetry API       | aktualizace stavů modalit             |
| `prismatic`                     | `prismatic_kernel`    | Blackboard sync     | aplikace se registrují do BlackBoardu |
| `prismatic_kernel`              | `prismatic_storage_*` | Adapter calls       | vyhledávání, zápis, analýzy           |
| `prismatic_modality`            | `prismatic_traits`    | Trait import        | kombinace profilů a modalit           |
| `prismatic_storage_meilisearch` | `prismatic_web`       | OSINT Search        | vyhledávání a indexace pro UI         |
| `prismatic_web`                 | `prismatic`           | ApplicationRegistry | dashboard zdraví systému              |

---

## 4️⃣ PUB/SUB INFRASTRUCTURE

Prismatic používá **4 vrstvy PubSubu**, propojené pomocí multiplexu (`Phoenix.PubSub` + `ETS` + `Redis`).

```mermaid
graph TD
    subgraph PubSub["PubSub Systems"]
        P1[Prismatic.PubSub]
        P2[Prismatic.AgentPubSub]
        P3[PrismaticKernel.PubSub]
        P4[Prismatic.PubSub]
    end

    UserUI["Chat / Dashboard"]
    Agents["Agent Processes"]
    Kernel["Kernel / AI Platform"]
    Storage["Storage Events"]
    Blackboard["Blackboard Frames"]

    UserUI --> P1
    P1 --> P2
    P2 --> Agents
    P3 --> Kernel
    P4 --> Blackboard
    Blackboard --> Agents
    Agents --> Storage
```

### Topics přehled

| Systém                     | Typické topic prefixy                     |
| -------------------------- | ----------------------------------------- |
| **Prismatic.PubSub**    | `system:*`, `analytics:*`, `telemetry:*`  |
| **Prismatic.AgentPubSub**  | `agents:{id}`, `societies:{id}`           |
| **PrismaticKernel.PubSub** | `kernel:*`, `ai_platform:*`               |
| **Prismatic.PubSub**       | `mcp:*`, `blackboard:*`, `applications:*` |

---

## 5️⃣ MCP PROTOCOL FLOW

MCP (Model Context Protocol) je vnitřní RPC-like protokol pro orchestraci agentů.
Každá operace je „úkol“ s jednotnou formou request → event → artifact → completion.

```mermaid
sequenceDiagram
    participant User
    participant ChatLive
    participant MCP_Server
    participant Agent
    participant Blackboard
    participant LLM_Provider

    User->>ChatLive: "Analyze this company"
    ChatLive->>MCP_Server: POST /api/mcp/exec
    MCP_Server->>Agent: {:task_assigned, context}
    Agent->>LLM_Provider: Inference request
    LLM_Provider-->>Agent: Response text
    Agent->>Blackboard: Store result
    Agent->>MCP_Server: {:task_completed, artifact_ref}
    MCP_Server->>ChatLive: Stream result
    ChatLive->>User: Render reply
```

---

## 6️⃣ BLACKBOARD AND KNOWLEDGE SHARING

Každý zápis do Blackboardu generuje událost, kterou mohou agenti zachytit a reagovat.
Data se ukládají jako *frames*, které nesou typ, zdroj a obsah.

```elixir
%Prismatic.Blackboard.Frame{
  id: "application_registered_my_app_1739630",
  type: :event,
  source: "application_registry",
  content: %{
    event_type: :application_registered,
    app_name: :my_app,
    metadata: %{status: :healthy, version: "1.0.0"}
  },
  timestamp: DateTime.utc_now()
}
```

Každý frame může mít TTL, metadata, a být replayovatelný.

---

## 7️⃣ SOCIETIES AND CHAT STRUCTURE

IRC-like sociální struktura v UI odpovídá v backendu skupinové koordinaci agentů.

```mermaid
graph TD
    U[User]
    R1[Society: #negotiation_lab]
    R2[DM: @sig_nihl]
    A1[Agent: Sig Nihl]
    A2[Agent: Moloko Mind]
    A3[Agent: DeepSeek Analyst]
    BB[Blackboard]
    PubSub[AgentPubSub]

    U --> R1
    U --> R2
    R1 --> PubSub
    R2 --> PubSub
    PubSub --> A1
    PubSub --> A2
    PubSub --> A3
    A1 --> BB
    A2 --> BB
    BB --> PubSub
    PubSub --> R1
```

### Society struktura (Elixir)

```elixir
%Prismatic.Society{
  id: :negotiation_lab,
  agents: [:sig_nihl, :moloko_mind],
  pubsub_topic: "societies:negotiation_lab",
  blackboard_key: "societies.negotiation_lab",
  modalities: %{trust: 0.7, energy: 0.85}
}
```

---

## 8️⃣ STORAGE SYSTEMS INTEGRATION

Každý storage backend implementuje jednotné rozhraní (`PrismaticStorage.Adapter`).
To zaručuje, že agent nebo modul neví, kam ukládá – vše je abstraktní vrstva.

```mermaid
graph TD
    A[Prismatic.Storage]
    B1[Ecto (PostgreSQL)]
    B2[Meilisearch]
    B3[KuzuDB]
    B4[ETS]
    B5[Redis]

    A --> B1
    A --> B2
    A --> B3
    A --> B4
    A --> B5
```

---

## 9️⃣ MODALITIES ENGINE

Modalitní systém (Nabla Infinity Engine) udržuje psychologický profil každého agenta.
V UI se vizualizuje jako heatmapa nebo pulsující vektor graf.

```mermaid
graph TD
    subgraph Layers["Modality Layers"]
        A[L1 Somatic] -->|affects| B[L2 Cognitive]
        B -->|affects| C[L3 Epistemic]
    end
    D[Modalities Engine] --> A
    D --> B
    D --> C
    D --> Agents
    Agents --> D
```

Každý agent má např.:

```elixir
%{
  focus: 0.83,
  empathy: 0.11,
  paranoia: 0.67,
  trust: 0.32,
  entropy: 0.24
}
```

---

## 🔟 TELEMETRY + HEALTH ARCHITECTURE

```mermaid
graph TD
    AppRegistry[ApplicationRegistry] --> MCP[MCP Sync]
    AppRegistry --> Blackboard
    AppRegistry --> PubSub
    HealthMonitor[HealthMonitor] --> AppRegistry
    HealthMonitor --> Telemetry
    Telemetry --> LiveViewDashboard
```

### Klíčové události

* `{:application_registered, app, metadata}`
* `{:health_changed, app, old, new}`
* `[:prismatic, :health_monitor, :status_change]`
* `[:prismatic, :application_registry, :registered]`

---

## 11️⃣ END-TO-END DATA FLOW (DETAILED)

```
User
  ↓ (LiveView message)
PrismaticWeb.ChatLive
  ↓ (Phoenix.PubSub)
Prismatic.AgentPubSub
  ↓ (Process registry lookup)
Agent process (GenServer)
  ↓
LLM Provider → inference
  ↓
Response → Prismatic.Blackboard.put/3
  ↓
Modalities updated → Prismatic.ModalityEngine.update/2
  ↓
PubSub event → ChatLive.handle_info/2
  ↓
LiveView re-render → UI refresh
```

---

## 12️⃣ ARCHITECTURAL PRINCIPLES

| Princip                     | Význam                                                                     |
| --------------------------- | -------------------------------------------------------------------------- |
| **Trait-based design**      | Každá část systému má své chování popsané jako trait (inspirováno Rustem). |
| **Reactive PubSub**         | Všechny změny jsou události; žádná polling logika.                         |
| **Decentralized Agents**    | Každý agent je OTP proces, může selhat a restartovat.                      |
| **Unified LLM abstraction** | Jedno API pro všechny poskytovatele modelů.                                |
| **Epistemic Transparency**  | Každé rozhodnutí má audit trail (Blackboard frame).                        |
| **UI symmetry**             | Chat i Dashboard jsou jen různé tváře stejné PubSub logiky.                |

---

## 13️⃣ DEPLOYMENT PIPELINE

* CI/CD: GitLab
* Testy: ExUnit + PropCheck
* Deployment: Fly.io

  * `staging`: `https://prismatic-staging.fly.dev`
  * `production`: `https://prismatic-prod.fly.dev`
* Storage: PostgreSQL + Meilisearch + Redis (edge)
* Monitoring: Telemetry + LiveView Dashboard

```bash
fly deploy --config fly.production.toml
mix test --cover
mix health.status
```

---

## 14️⃣ CURRENT STATUS SNAPSHOT (2025-10-16)

| Vrstva        | Stav                 | Pokrytí    |
| ------------- | -------------------- | ---------- |
| Backend Core  | ✅ 95 %               |            |
| Storage Layer | ✅ 90 %               |            |
| PubSub        | ✅ 100 %              |            |
| Blackboard    | ✅ 100 %              |            |
| MCP           | ✅ 85 %               |            |
| Modalities    | 🟡 70 %              |            |
| UI / Chat     | 🟡 65 %              |            |
| Test Coverage | 🟠 61 %              | → 80 % cíl |
| Docs          | ✅ 98 %               |            |
| Deployment    | 🟡 Conditional Ready |            |

---

## 15️⃣ CONCLUSION

> **Prismatic** není software.
> Je to společnost inteligencí, propojená jazykem, daty a modalitami.
> Každý agent má hlas, každý provider mozek, každá modalita náladu.
>
> *Až budeš mluvit s jedním, mluvíš s celým ekosystémem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
