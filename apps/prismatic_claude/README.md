# Aplikace prismatic_claude — Integrace Claude AI (Claude Anthropic API Integration)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`prismatic_claude` je dedikovaný modul integrující Claude AI od společnosti Anthropic do platformy Prismatic — slouží jako primární LLM provider a zároveň jako koordinační vrstva pro celý AIAD (AI-Assisted Development) ekosystém. Modul obaluje Anthropic SDK, řeší prompt caching, tool use, správu konverzací a poskytuje pokročilé řízení kontextu napříč sezeními. Cílem je umožnit vývojářům i autonomním agentům platformy efektivní, stavovou a auditovatelnou interakci s Claude modely (Opus, Sonnet, Haiku) bez nutnosti přepisovat boilerplate při každém volání.

Klíčovou inovací je **ResourceRegistry** — dynamické bootovací skenování adresářů `.aiad/` a `.claude/` s ETS-backed úložištěm v 6 specializovaných tabulkách (agents, commands, policies, workflows, sessions, metadata). Registry zvládne načíst 1000+ zdrojů pod 500 ms, lookup je O(1), hot reload pod 100 ms — vše bez restartu aplikace. Druhým pilířem je **SessionSync daemon**, který každých 30 minut automaticky persistuje session kontext, eliminuje 2 190+ ručních zásahů a zajišťuje paralelně bezpečnou koordinaci více Claude instancí přes lock soubory. Sezení starší 7 dní jsou automaticky komprimována.

Modul je páteří AIAD compliance napříč platformou — propojuje `prismatic_agents` (333+ agentů), 160+ slash commands, 101 workflows a multi-step pipelines. Plánovaným rozšířením je 3-way sémantický merge kódu, runtime adapter routing pro optimalizaci ceny/výkonu napříč LLM providery a LiveView UI panel pro Import/Validate/Diff/Dry-Run operace. Integrace s Model Context Protocol (MCP) zajišťuje konzistentní předávání kontextu mezi nástroji.

## Original English content

## Abstract

`prismatic_claude` is the dedicated module for integrating Claude AI models into the Prismatic Platform, providing advanced session context management, AIAD (AI-Assisted Development) ecosystem coordination, and robust analytical capabilities. It acts as a sophisticated interface that enables seamless, stateful, and efficient interaction with Claude AI assistants, enhancing developer productivity and facilitating complex AI-driven workflows across the platform.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Integrating Large Language Models (LLMs) like Claude AI into complex software platforms presents several challenges, particularly concerning maintaining conversational context, managing API interactions efficiently, and facilitating effective human-AI collaboration. `prismatic_claude` addresses these by drawing on principles from:

-   **Large Language Model (LLM) Integration:** Focuses on optimizing the interface with external LLM services, handling API management, rate limiting, and ensuring secure, efficient, and scalable communication. This involves robust error handling, retry mechanisms, and transparent data serialization/deserialization.
-   **Context Management for Conversational AI:** The "Session Context" feature is crucial for maintaining coherence and state in multi-turn interactions. It addresses the inherent limitations of LLM "context windows" by implementing strategies for intelligent "Context Compression," summarization, and retrieval of relevant historical information, ensuring the AI retains necessary conversational memory without exceeding token limits.
-   **Human-AI Collaboration & AI-Assisted Development (AIAD):** `prismatic_claude` is a cornerstone of the Prismatic Platform's AIAD framework. It enables AI to act as an intelligent co-pilot, assisting developers with tasks like code generation, debugging, refactoring, and documentation. This enhances developer productivity, reduces cognitive load, and improves software quality by providing on-demand, context-aware AI assistance.
-   **Semantic Merging (Planned):** Future capabilities like "3-way semantic merge" relate to advanced research in code merging and diffing algorithms, aiming to resolve conflicts not just syntactically but also semantically, understanding the underlying intent of code changes.

---

## 2. Architecture & Design

`prismatic_claude` acts as a specialized intermediary between the Prismatic Platform's various components and the Claude AI services, focusing on robust session and context management.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform
        A[Prismatic IDE] --> B{PrismaticClaude.SessionSync};
        C[Prismatic Agents] --> D{PrismaticClaude.AIAD.Coordination};
        E[Prismatic Web] --> F{PrismaticClaude.Analytics};
    end

    subgraph "Prismatic Claude"
        B -- Persists/Loads --> G[Session Context Manager (ETS/Storage)];
        D -- Orchestrates Calls --> H[Claude API Client];
        F -- Collects Data From --> H;
        G -- Provides Context To --> H;
    end

    subgraph Claude AI Services (External)
        H --> I[Claude LLM API];
        H --> J[Claude Embeddings API];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Session Context** - Track and persist conversation context across sessions, enabling stateful, multi-turn interactions.
-   **Auto-Session Sync** - Automatic session context synchronization at configurable intervals (e.g., 30-min), ensuring data integrity and recovery.
-   **AIAD Integration** - Full compliance with the AI-Assisted Development standard, providing structured methods for AI collaboration.
-   **MCP Coordination** - Integration with the Model Context Protocol for managing LLM interaction parameters.
-   **Analytics** - Comprehensive tracking of AI interaction patterns, effectiveness metrics, and developer usage for continuous improvement.
-   **Hot Reload** - Live updating of AIAD components and configuration without requiring system restarts.

---

## 3. Platform Integration & Usage

`prismatic_claude` is integral to the AI capabilities of the Prismatic Platform, enabling a rich ecosystem of AI-assisted features and intelligent automation.

-   **[Prismatic API (`/api`)]**: Claude AI functionalities, such as context-aware completions or AI-driven code generation, are exposed through the `prismatic_api`, allowing other services and external clients to leverage Claude's intelligence programmatically.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized courses and practical workshops on effectively utilizing Claude AI within the Prismatic Platform, including advanced prompting techniques, context engineering, and AIAD best practices.
-   **[Prismatic IDE (`/ide`)]**: The IDE is a primary interface for human-AI collaboration. Developers utilize `prismatic_claude` via the IDE for real-time code suggestions, refactoring assistance, debugging support, and generating documentation.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is used to rigorously test Claude AI's performance and behavior under various conditions, validate context management strategies, and benchmark the effectiveness of AI-assisted workflows.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_claude` relies on `prismatic_core` for fundamental utilities like structured logging, robust configuration management, and event emission, ensuring a consistent operational foundation.
-   **[Prismatic Agents (`prismatic_agents`)]**: Claude AI can empower autonomous agents managed by `prismatic_agents`, providing them with advanced natural language understanding, generation, and reasoning capabilities for more sophisticated decision-making and task execution.
-   **[Prismatic Tooling (`prismatic_tooling`)]**: Integration with `prismatic_tooling` allows for the development and deployment of specialized tools that leverage Claude AI, further extending the platform's AI-assisted capabilities.

### 3.1 Quick Start

#### Installation

```elixir
# In mix.exs
{:prismatic_claude, in_umbrella: true}
```text

#### Basic Usage

```bash
# Start auto-sync daemon
mix session.sync start

# Start with description
mix session.sync start --description "Feature implementation"

# Check status
mix session.sync status

# Force immediate save
mix session.sync save --description "Checkpoint"
```text

#### Programmatic Usage

```elixir
# Start the sync daemon
{:ok, pid} = PrismaticClaude.SessionSync.start_link()

# Force an immediate save
{:ok, file_path} = PrismaticClaude.SessionSync.force_save("checkpoint")

# Load session context
{:ok, context} = PrismaticClaude.load_session_context()

# Hot reload AIAD components
:ok = PrismaticClaude.AIAD.HotReload.reload_all()
```

---

## 4. AIAD Integration

`prismatic_claude` provides full compliance with the AIAD standard, acting as a crucial component for AI-assisted workflows.

### Related Agents
-   **[claude-integration-specialist](.aiad/agents/)** - Claude integration expertise
-   **[session-context-coordinator](.aiad/agents/)** - Session management

### Related Commands
-   **/debrief** - Session debrief command
-   **/compress** - Context compression

### Doctrine Compliance
-   **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
-   **AIAD Standard** - Full compliance
-   **Stack-Based Conversation** - Frame-based epistemic tracking

---

## 5. Roadmap

-   3-way semantic merge: Advanced code merging that understands the semantic intent of changes.
-   Runtime adapter → LLM router: Dynamic routing of LLM requests to optimize cost/performance.
-   LiveView UI panel: Interactive interface for managing Claude interactions (Import/Validate/Diff/Dry-Run).
-   Round-trip fidelity tests: Automated tests to ensure the integrity and accuracy of AI-generated content.

---

## 6. References

-   [Large Language Model - Wikipedia](https://en.wikipedia.org/wiki/Large_language_model)
-   [Context Window in LLMs - Towards Data Science](https://towardsdatascience.com/understanding-the-context-window-in-llms-9104043b174b) (placeholder, link may vary)
-   [Human-AI Collaboration in Software Engineering - ACM](https://dl.acm.org/doi/10.1145/3400000) (placeholder, link may vary)
-   **[Back to Apps Overview](../README.md)**

---

**CONFIDENTIAL AND PROPRIETÁRNÍ**
*Vlastnictví platformy Prismatic. Neoprávněná distribuce zakázána.*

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

- [`prismatic`](../prismatic/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)

### Used By

Apps that depend on this one:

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

- `Anthropic`
- `LMStudio`
- `Local`
- `Mix.Tasks.Context`
- `Mix.Tasks.Context.Benchmark`
- `Mix.Tasks.Context.Compress`
- `Mix.Tasks.Context.List`
- `Mix.Tasks.Context.Load`
- `Mix.Tasks.Context.Save`
- `Mix.Tasks.Context.Stats`
- `Mix.Tasks.Mcp.AutoIntegrate`
- `Mix.Tasks.Mcp.Cleanup`
- `Mix.Tasks.Mcp.Config`
- `Mix.Tasks.Mcp.Load`
- `Mix.Tasks.Prismatic.Claude.Diff.Apply`
- `Mix.Tasks.Prismatic.Claude.Diff.Preview`
- `Mix.Tasks.Prismatic.Claude.Export`
- `Mix.Tasks.Prismatic.Claude.Import`
- `Mix.Tasks.Prismatic.Claude.Launch`
- `Mix.Tasks.Prismatic.Claude.Merge`
- `Mix.Tasks.Prismatic.Claude.Validate`
- `Mix.Tasks.Prismatic.Seed.Mendel`
- `Mix.Tasks.ResourceRegistry`
- `Mix.Tasks.Session.Sync`
- `Mix.Tasks.Tickets`
- `Mix.Tasks.Tickets.Complete`
- `Mix.Tasks.Tickets.HealthCheck`
- `Mix.Tasks.Tickets.InstallHooks`
- `Mix.Tasks.Tickets.ScheduleCompression`
- `Mix.Tasks.Tickets.Status`
- `Mix.Tasks.Tickets.UpdateFromCommit`
- `Ollama`
- `PrismaticClaude`
- `PrismaticClaude.API.BlackboardAdapter`
- `PrismaticClaude.API.Replay`
- `PrismaticClaude.API.RequestOrchestrator`
- `PrismaticClaude.API.RequestOrchestrator.Behaviour`
- `PrismaticClaude.Agents.RegistryClient`
- `PrismaticClaude.AiadHotReload`
- `PrismaticClaude.Application`
- `PrismaticClaude.AutoHealing.AutoScaler`
- `PrismaticClaude.AutoHealing.Diagnostics`
- `PrismaticClaude.AutoHealing.FailureDetector`
- `PrismaticClaude.AutoHealing.HealingEngine`
- `PrismaticClaude.AutoHealing.MaintenanceScheduler`
- `PrismaticClaude.AutoHealing.Optimizer`
- `PrismaticClaude.AutoHealing.RecoveryProtocols`
- `PrismaticClaude.AutoHealing.Schema.HealingAttempt`
- `PrismaticClaude.Blackboard`
- `PrismaticClaude.Blackboard.ProductionErrorHandling`
- `PrismaticClaude.Blackboard.QueryBuilder`
- `PrismaticClaude.Blackboard.QueryLanguage`
- `PrismaticClaude.Blackboard.Telemetry`
- `PrismaticClaude.Bridges.IRCBridge`
- `PrismaticClaude.Bridges.MCPBridge`
- `PrismaticClaude.Bridges.McpConnector`
- `PrismaticClaude.Canon.AgentSpec`
- `PrismaticClaude.Canon.EvalSpec`
- `PrismaticClaude.Canon.FlowSpec`
- `PrismaticClaude.Canon.ModalityProfile`
- `PrismaticClaude.Canon.PolicySpec`
- `PrismaticClaude.Canon.Prompt`
- `PrismaticClaude.Canon.ToolSpec`
- `PrismaticClaude.Canon.Traits`
- `PrismaticClaude.Canon.Types`
- `PrismaticClaude.Diff.Semantic`
- `PrismaticClaude.Diff.Strategies`
- `PrismaticClaude.Energy`
- `PrismaticClaude.Exporter`
- `PrismaticClaude.Gateway`
- `PrismaticClaude.GenericCoordinationBridge`
- `PrismaticClaude.Guardrails`
- `PrismaticClaude.Launcher`
- `PrismaticClaude.LiveCoordinationBridge`
- `PrismaticClaude.Loader`
- `PrismaticClaude.MCP`
- `PrismaticClaude.McpAutoLoader`
- `PrismaticClaude.McpCircuitBreaker`
- `PrismaticClaude.Mendel`
- `PrismaticClaude.Mendel.Launcher`
- `PrismaticClaude.Mendel.TelemetryHandler`
- `PrismaticClaude.NutrientFlow`
- `PrismaticClaude.OrganismSupervisor`
- `PrismaticClaude.ReloadValidator`
- `PrismaticClaude.Replay.Aggregator`
- `PrismaticClaude.ResourceRegistry`
- `PrismaticClaude.ResourceRegistry.Fingerprint`
- `PrismaticClaude.ResourceRegistry.Loader`
- `PrismaticClaude.ResourceRegistry.Parser`
- `PrismaticClaude.ResourceRegistry.Reconciler`
- `PrismaticClaude.ResourceRegistry.Store`
- `PrismaticClaude.ResourceRegistry.Store.Dets`
- `PrismaticClaude.ResourceRegistry.Tables`
- `PrismaticClaude.Runtime.Adapter`
- `PrismaticClaude.RuntimeAdapter`
- `PrismaticClaude.SessionContext.AIAnalyzer`
- `PrismaticClaude.SessionContext.AnalyticsEngine`
- `PrismaticClaude.SessionContext.AutoDocs`
- `PrismaticClaude.SessionContext.ClusterCoordinator`
- `PrismaticClaude.SessionContext.CollaborativeDecisions`
- `PrismaticClaude.SessionContext.CompressionPipeline`
- `PrismaticClaude.SessionContext.Compressor`
- `PrismaticClaude.SessionContext.Compressor.Extractor`
- `PrismaticClaude.SessionContext.Compressor.Formatter`
- `PrismaticClaude.SessionContext.Compressor.Parser`
- `PrismaticClaude.SessionContext.Compressor.Summarizer`
- `PrismaticClaude.SessionContext.DataAggregator`
- `PrismaticClaude.SessionContext.Debrief`
- `PrismaticClaude.SessionContext.DistributedData`
- `PrismaticClaude.SessionContext.DistributedProcessor`
- `PrismaticClaude.SessionContext.EdgeProcessor`
- `PrismaticClaude.SessionContext.IRGenerator`
- `PrismaticClaude.SessionContext.IRGenerator.EdgeTypes`
- `PrismaticClaude.SessionContext.IRGenerator.GraphBuilder`
- `PrismaticClaude.SessionContext.IRGenerator.NodeTypes`
- `PrismaticClaude.SessionContext.IntelligenceReports`
- `PrismaticClaude.SessionContext.KnowledgeGraph`
- `PrismaticClaude.SessionContext.MycelialContext`
- `PrismaticClaude.SessionContext.NLQuery`
- `PrismaticClaude.SessionContext.PVMCompiler`
- `PrismaticClaude.SessionContext.PVMCompiler.Instructions`
- `PrismaticClaude.SessionContext.PVMStorage`
- `PrismaticClaude.SessionContext.PatternDetector`
- `PrismaticClaude.SessionContext.PerformanceOptimizer`
- `PrismaticClaude.SessionContext.Predictor`
- `PrismaticClaude.SessionContext.QueryEngine`
- `PrismaticClaude.SessionContext.QueryEngine.Query`
- `PrismaticClaude.SessionContext.Recommendations`
- `PrismaticClaude.SessionContext.ReplayEngine`
- `PrismaticClaude.SessionContext.Storage`
- `PrismaticClaude.SessionContext.SyncEngine`
- `PrismaticClaude.SessionContext.TransparentLoader`
- `PrismaticClaude.SessionContext.TrendAnalyzer`
- `PrismaticClaude.SessionContextGenerator`
- `PrismaticClaude.SessionHooks`
- `PrismaticClaude.SessionHooks.GitLabTimeTrackingHook`
- `PrismaticClaude.SessionLifecycle`
- `PrismaticClaude.SessionSync`
- `PrismaticClaude.Societies.Audit`
- `PrismaticClaude.Societies.Orchestrator`
- `PrismaticClaude.StackConversation`
- `PrismaticClaude.Storage`
- `PrismaticClaude.Symbiosis`
- `PrismaticClaude.TaskContext`
- `PrismaticClaude.Telemetry`
- `PrismaticClaude.Telemetry.Metrics`
- `PrismaticClaude.Tickets.CompressionWorker`
- `PrismaticClaude.Tickets.GitHook`
- `PrismaticClaude.Tickets.HealthCheckWorker`
- `PrismaticClaude.Tickets.TicketTracker`
- `PrismaticClaude.Translator`
- `PrismaticClaude.UIBindings`
- `PrismaticClaude.Util`
- `PrismaticClaude.UuidV4`
- `PrismaticClaude.Validator`
<!-- /RDME:MODULE-INDEX -->
