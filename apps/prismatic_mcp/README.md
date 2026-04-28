# Prismatic MCP Gateway — Model Context Protocol brána (`prismatic_mcp`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace je production-grade implementace Model Context Protocol (MCP) brány umožňující sofistikovanou koordinaci více Claude Code instancí a AI agentů. Poskytuje distribuovanou koordinaci agentů, fault tolerance přes circuit breaker a connection pooling, health monitoring s degradation detection, intelligent caching s TTL-based invalidation, comprehensive telemetry stack, a deterministický cooperation protocol pro multi-agent handoffs.

V praxi MCP Gateway exponuje capabilities Prismatic Platform externím MCP klientům (Claude Desktop, IDE pluginy, custom agenti). 47 modulů, ~18 244 LOC, 28 testovacích souborů, production-ready. Architektura má 6 vrstev: client layer (high-level API), worker pool (Poolboy 10 workers + 5 overflow + circuit breaker), discovery (ETS registry, health checks, round-robin routing), application (cache, context, capability, blackboard), communication (PubSub, SSE stream, WebSocket transport), MCP protocol (JSON-RPC 2.0 server, router, schema validation).

Klíčové features: multi-instance coordination, blackboard tools (12+), epistemic tools (5), SEADF tools (8), reload tools (5), routing strategies (round_robin, least_connections, weighted, capability_based, health_aware). Performance targets: 100+ req/s, <200ms avg latency, 70-80% cache hit ratio, <100ms circuit breaker fail-fast. Cross-pillar s prismatic_kernel, prismatic_core, prismatic_agents, prismatic_storage.

## Original English content

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-AI%20orchestration-blue.svg)]()

## Abstract

`prismatic_mcp` serves as a robust, scalable, and fault-tolerant gateway implementing the Model Context Protocol (MCP) within the Prismatic Platform. It provides comprehensive capabilities for coordinating multiple AI instances (e.g., Anthropic Claude, OpenAI), offering distributed context management, dynamic instance discovery, resilient routing with integrated circuit breakers and caching, and real-time observability. This module is critical infrastructure for enabling collaborative, distributed AI-Assisted Development (AIAD) and multi-agent systems, ensuring consistent context, high availability, and efficient resource utilization across heterogeneous AI environments. Its design facilitates seamless communication and synchronized state, empowering complex AI workflows and interactions.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Coordinating multiple Large Language Model (LLM) instances and AI agents in a distributed environment, especially for complex, multi-turn interactions or collaborative problem-solving, presents significant challenges. Maintaining consistent context, ensuring high availability, and optimizing resource utilization across heterogeneous AI services are paramount. `prismatic_mcp` addresses these by integrating principles from distributed systems, fault tolerance, and advanced context management:

-   **Model Context Protocol (MCP) & Context Management:** The module is built around the Model Context Protocol (MCP), a standardized way for AI clients to communicate with and manage the context of LLM instances. In multi-turn dialogues or multi-agent scenarios, consistent context is crucial for coherence and effective reasoning. MCP formalizes context exchange, tool registration, and state persistence for LLMs, enabling complex interactions.
-   **Distributed Systems & Microservices Architecture:** `prismatic_mcp` functions as a key component in a distributed microservices architecture. It addresses challenges inherent in such systems, including dynamic service discovery, intelligent load balancing (round-robin routing), and maintaining consistency across potentially numerous, geographically dispersed AI instances.
-   **Circuit Breaker Pattern & Resilience Engineering:** Implements the circuit breaker pattern to enhance resilience in distributed AI interactions. This pattern (e.g., via `Fuse` integration) prevents cascading failures by "tripping" when a service experiences repeated failures, allowing it to recover while preventing client requests from exacerbating the problem. This ensures graceful degradation and improved fault tolerance.
-   **Caching Strategies & Performance Optimization:** Employs sophisticated caching strategies (e.g., ETS-backed, TTL-based, per-instance invalidation) to reduce latency, decrease load on LLM instances, and optimize resource utilization. Caching of tool lists and model descriptions significantly improves the responsiveness and efficiency of AIAD workflows.
-   **Pub/Sub Messaging & Event-Driven Architectures:** Leverages publish/subscribe messaging (Phoenix.PubSub) and Server-Sent Events (SSE) for real-time, decoupled communication. This event-driven approach enables dynamic instance discovery updates, health check notifications, and cache invalidations to be broadcast efficiently across the distributed system, fostering responsive, reactive behavior.
-   **AIAD & Collaborative AI:** MCP is a fundamental enabler for collaborative AI-Assisted Development (AIAD) and multi-agent systems. It provides the necessary infrastructure for multiple AI agents or LLM instances to share context, coordinate tasks, and work efficiently towards common goals, accelerating development cycles.

---

## 2. Architecture & Design

`prismatic_mcp` operates as an intelligent, fault-tolerant proxy and orchestrator between AI clients/agents and various LLM instances, ensuring robust context management and efficient resource utilization.

### 2.1 System Composition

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

### 2.2 Key Features

-   **MCP Client & JSON-RPC 2.0 Server**: Full implementation of the Model Context Protocol, enabling robust JSON-RPC 2.0 communication with LLM instances, including tool execution and context exchange.
-   **Distributed Context Management**: Provides a Context Manager for shared state storage across instances (ETS-backed, TTL-managed), ensuring consistent context for complex, multi-turn LLM interactions.
-   **Dynamic Instance Discovery**: An ETS-backed Discovery Service with round-robin routing and continuous health checks, ensuring dynamic selection and routing to available LLM instances.
-   **Resilient Routing**: Integrates connection pooling (`Poolboy`) and per-worker circuit breakers (`Fuse`) to provide fault tolerance, prevent cascading failures, and ensure graceful degradation during instance outages.
-   **Caching Strategy**: Employs ETS-backed caching with configurable TTLs for tool lists, model descriptions, and tool execution results, significantly reducing latency and LLM API calls.
-   **Real-time Observability**: Comprehensive telemetry across all layers (client, worker, discovery, cache) and Phoenix PubSub/SSE streaming for real-time monitoring, metrics, and event broadcasting.
-   **Capability Registry**: Dynamic capability discovery and version compatibility checks, allowing clients to query instances based on supported features and semantic version constraints.

---

## 3. Platform Integration & Usage

`prismatic_mcp` is a foundational backbone for distributed AI operations, enabling seamless coordination and context management across the Prismatic Platform's AI ecosystem.

-   **[Prismatic API (`/api`)]**: All MCP services (tool execution, context management, instance discovery, telemetry snapshots) are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external AI services.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on distributed AI systems, LLM context engineering, fault tolerance, and microservices architecture, utilizing `prismatic_mcp` for practical demonstrations and case studies.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to interact with MCP instances, debug context flows, develop new tools for AI, and monitor real-time performance through integrated dashboards.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for stress-testing MCP resilience under various failure scenarios, benchmarking performance under high load, and simulating instance outages to validate fault tolerance mechanisms.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_mcp` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: The primary consumers of MCP services. AI agents leverage `prismatic_mcp` for coordinated LLM interactions, tool execution, and maintaining shared context in multi-agent collaboration.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Provides the underlying persistence layer for `prismatic_mcp`'s Context Manager, enabling shared state storage and coordination for distributed AI contexts.
-   **[Prismatic IR/PVM (`prismatic_ir_pvm`)]**: Integrates with `prismatic_ir_pvm` for LLM-based Intermediate Representation (IR) generation and workflow execution, leveraging MCP for managing the context of these dynamic processes.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Utilizes `prismatic_mcp` for advanced natural language processing (NLP) and natural language understanding (NLU) tasks that require LLM interaction and context management.
-   **[Prismatic Audit (`prismatic_audit`)]**: All MCP activities, including tool executions, context changes, and instance status updates, are meticulously logged by `prismatic_audit`, providing a comprehensive audit trail for transparency and compliance.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that context management and LLM interactions facilitated by `prismatic_mcp` adhere to ethical guidelines and human values, monitoring for potential biases or misaligned behaviors.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors MCP for safety-critical LLM interactions or tool executions, triggering alerts or interventions if potential risks to platform operations or AI behavior are detected.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all MCP-managed context flows and LLM decisions, ensuring accountability and traceability in AI-driven processes.

### 3.1 Quick Start

#### Basic Client Operations (from any Prismatic application)

```elixir
alias Prismatic.MCP.Client

# Execute a tool on any available instance (round-robin routing)
{:ok, result} = Client.execute_tool("echo", %{message: "Hello Prismatic"})

# List available tools (cached for 1 hour by default)
{:ok, tools} = Client.list_tools()

# Get server capabilities (cached for 2 hours by default)
{:ok, description} = Client.describe()
```

#### Instance Discovery & Management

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

## 4. Key Modules

-   `PrismaticMcp.Client`: High-level API for interacting with MCP instances, including tool execution and server description.
-   `PrismaticMcp.Discovery`: Manages instance registration, health checks, and round-robin routing to available MCP instances.
-   `PrismaticMcp.Worker`: Implements the HTTP client logic with connection pooling (`Poolboy`), circuit breakers (`Fuse`), and retry logic.
-   `PrismaticMcp.Cache`: ETS-backed caching for tool lists, descriptions, and execution results with TTL-based expiration.
-   `PrismaticMcp.ContextManager`: Provides cross-instance shared state storage with namespaces and TTL management for persistent context.
-   `PrismaticMcp.CapabilityRegistry`: Manages dynamic capability discovery, semantic versioning, and compatibility checking for instances.
-   `PrismaticMcp.PubSub`: Integrates with Phoenix.PubSub for real-time event broadcasting and Server-Sent Events (SSE) streaming.
-   `PrismaticMcp.Telemetry`: Captures and reports comprehensive metrics across all layers for observability.

---

## 5. Roadmap (Planned Features for Future Phases)

-   **Phase 6: Router + Orchestrator**:
    -   Leader election for dynamic instance management.
    -   Advanced worker coordination and load balancing strategies.
-   **Phase 7: UI LiveViews**:
    -   Dedicated LiveView dashboards for instance management and real-time coordination monitoring.
    -   Tools for manual intervention and troubleshooting.
-   **Phase 8: Advanced Testing & Documentation**:
    -   Comprehensive synchronization tests for multi-instance deployments.
    -   Detailed integration test suite and deployment documentation.

---

## 6. References

-   [Model Context Protocol (MCP) - Anthropic (conceptual)](https://www.anthropic.com/model-context-protocol) (placeholder, link may vary)
-   [Distributed Systems - Martin Fowler](https://martinfowler.com/articles/distributed-systems-architecture.html) (conceptual link)
-   [Circuit Breaker Pattern - Martin Fowler](https://martinfowler.com/bliki/CircuitBreaker.html)
-   [Caching Strategies - Google Developers](https://developers.google.com/web/fundamentals/performance/optimizing-content-efficiency/http-caching) (conceptual link)
-   **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
