# Aplikace Prismatic Academy — Interaktivní vzdělávací centrum (Prismatic Academy)

## 🇨🇿 Manažerské shrnutí

Prismatic Academy je interaktivní vzdělávací centrum a uzel správy znalostí celé platformy. Místo statické dokumentace nabízí strukturované, prakticky orientované učení postavené na principech konstruktivismu, spaced repetition (Leitnerův systém) a živého experimentování. Kurátorované tutoriály, spustitelná dokumentace a živé „katas" v IDE umožňují vývojářům i analytikům získat hluboké zvládnutí architektury Prismaticu rychleji a s vyšší retencí.

Technicky je Academy postavena jako Phoenix aplikace s metaprogramovou architekturou — 20 tematických modulů ve 6 kategoriích (OSINT, bezpečnost, datová věda, AI/ML, rozhodování, krizový management) se automaticky registruje přes behaviour + makro při kompilaci. Sub-milisekundový přístup zajišťuje ETS-based `TopicRegistry` se třemi tabulkami (témata, vzájemné vazby, fulltextový index). `InterconnectionEngine` na bázi `:digraph` vytváří sémantické propojení mezi tématy, Labs experimenty a Glossary termíny s Jaccardovou podobností a generováním učebních cest.

Tři integrační moduly (`GlossaryIntegration`, `LabsIntegration`, `UnifiedNavigation`) orchestrují kontextové doporučování pojmů, multi-lab session chaining a personalizovanou navigaci napříč systémy. Pět Alpine.js komponent (SignalMatrix, ConfidenceTracker, GraceWizard a další) poskytuje real-time vizualizaci důvěry pomocí Chart.js a evidence-based hodnocení. Akademie je auto-discovery integrovaná s Prismatic API, takže všechny endpointy se zobrazují automaticky ve Swagger UI bez další konfigurace. Doménová znalost je tak dostupná interaktivně a dohledatelně.

## Original English content

# Prismatic Academy (`prismatic_academy`)

## Abstract

Prismatic Academy is the interactive learning and knowledge management hub for the Prismatic Platform. It provides a structured, hands-on educational experience designed to accelerate developer onboarding and foster deep mastery of the platform's architecture, tools, and theoretical underpinnings. The Academy combines curated tutorials, executable documentation, and live-coding "katas" to create a dynamic and effective learning environment.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Onboarding developers to a complex, proprietary platform is a significant challenge. Traditional static documentation quickly becomes outdated and fails to engage developers in a meaningful way. Prismatic Academy addresses this by creating an interactive learning environment grounded in established educational theories:

- **Constructivist Learning:** The principle that learners construct knowledge through experience. The Academy embodies this by integrating directly with the `/ide` and `/labs`, allowing developers to "learn by doing" in a live environment.
- **Spaced Repetition Systems (SRS):** To ensure long-term retention of key concepts, the Academy includes a system for scheduling reviews of previously completed modules at increasing intervals.
- **Interactive Learning:** Passive reading is replaced with active participation. Live-coding challenges, real-time feedback, and sandboxed experiments are central to the Academy's pedagogy.

### 1.2 Algorithmic Approach

- **Knowledge Graph:** The Academy's content is modeled as a directed acyclic graph, where concepts build upon one another. This allows for personalized learning paths and the identification of knowledge gaps.
- **Leitner System:** A classic Spaced Repetition algorithm is used to schedule content review, optimizing for long-term memory retention.

---

## 2. Architecture & Design

### 2.1 System Composition

Prismatic Academy is a Phoenix application that serves educational content, tracks user progress, and integrates with other platform components to create an interactive experience.

```mermaid
graph TD
    subgraph Browser
        A[User Interface] -- HTTP/WebSocket --> B[Phoenix Endpoint];
    end
    subgraph "Prismatic Academy"
        B --> C{Course Engine};
        C -- Tracks Progress --> D[Progress Tracker (ETS/DB)];
        C -- Fetches Content --> E{Content Ingestor};
    end
    subgraph "Prismatic Platform"
        E -- Scans for Docs --> F[All App Directories];
        B -- Launches Kata --> G[Prismatic IDE (/ide)];
        B -- Deploys Experiment --> H[Prismatic Labs (/labs)];
        E -- References --> I[Prismatic API (/api)];
    end
```elixir

### 2.2 Supervision Tree

The core of the Academy is the `ProgressTracker`, which is supervised with a `persistent` strategy to ensure no user data is lost. The `ContentIngestor` runs as a supervised GenServer that periodically scans the platform's applications for new or updated documentation to integrate into the Academy.

### 2.3 Data Flow

1.  A user requests a course from the Phoenix-powered web UI.
2.  The `CourseEngine` fetches the course structure from the Knowledge Graph.
3.  Content (which may be Markdown docs, code samples, or IDE instructions) is loaded via the `ContentIngestor`.
4.  As the user completes a module (e.g., a quiz or a coding kata), the result is sent to the `ProgressTracker`.
5.  If the module is a coding kata, the Academy instructs `app_ide` to open a pre-configured environment.
6.  The `ProgressTracker` updates the user's position in the knowledge graph and schedules future reviews using the Spaced Repetition system.

---

## 3. Implementation Details

### 3.1 Key Modules

- `Academy.CourseEngine`: A GenServer that manages the lifecycle of a user's interaction with a course.
- `Academy.ProgressTracker`: A module responsible for persisting and retrieving user progress data, likely backed by an Ecto schema.
- `Academy.ContentIngestor`: A worker that scans the project's `apps` directory, parsing `README.md` and inline documentation to make it available within the Academy.
- `Academy.Web.CourseLive`: A Phoenix LiveView that renders the course content and handles user interaction.

### 3.2 State Management

- **User Progress:** A user's progress through courses and their Spaced Repetition schedule is stored persistently in the main platform database via Ecto.
- **Course Content:** Educational content is ingested from the filesystem and cached in an ETS table for fast access, with the cache being invalidated as the `ContentIngestor` detects changes.

---

## 4. API Specification

### 4.1 Public Interface

The Academy exposes a simple API for other platform components to query the knowledge base.

```elixir
@doc "Returns the completion status of a concept for a given user."
@spec concept_status(user_id :: integer, concept_id :: atom) :: :completed | :in_progress | :not_started

@doc "Triggers a new learning path for a user."
@spec start_path(user_id :: integer, path_name :: atom) :: {:ok, path_id :: integer} | {:error, :already_started}
```text

---

## 5. Platform Integration & Usage

Prismatic Academy is the starting point for any developer looking to build on the Prismatic Platform.

- **[Prismatic IDE (`/ide`)]**: All coding exercises and "katas" within the Academy are performed in the `/ide`. A single click in the Academy UI can launch a fully configured, sandboxed development environment.
- **[Prismatic Labs (`/labs`)]**: After completing a course on a specific type of agent, developers are encouraged to use the `/labs` environment to experiment with their own creations, applying their newly acquired knowledge.
- **[Prismatic API (`/api`)]**: The Academy's content is the official, interactive documentation for the `/api`. It provides executable examples and detailed explanations for every major API.
- **[Prismatic Core (`prismatic_core`)]**: The fundamental concepts taught in the Academy are those exposed by `prismatic_core`.

### 5.1 Installation

To include the Academy in the platform, add it to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_academy, in_umbrella: true}
    ...
  ]
end
```text

And mount the Academy routes in your main `router.ex`:

```elixir
# in prismatic_web/lib/prismatic_web/router.ex
scope "/academy", PrismaticAcademy.Web do
  pipe_through :browser
  live "/", CourseLive, :index
  live "/courses/:id", CourseLive, :show
end
```elixir

### 5.2 Configuration

```elixir
# config/config.exs
config :prismatic_academy,
  # The path to scan for discoverable documentation
  content_root: File.expand_path("../..", __DIR__),
  # How often to scan for new content (in ms)
  ingestor_interval: 300_000
```

---

## 6. References

- [Constructivism (philosophy of education) - Wikipedia](https://en.wikipedia.org/wiki/Constructivism_(philosophy_of_education))
- [Making Things Public: The Gift of Fine-Grained & Live Programming](http://worrydream.com/MagicInk/#p207)
- **[Back to Apps Overview](../README.md)**

---

## Cross-References

### Related Applications

| App | Relationship | Link |
|-----|-------------|------|
| **Prismatic IDE** | Development interface -- Academy katas and coding exercises launch in the IDE; primary development environment for case completion | [app_ide](../app_ide/README.md) |
| **Prismatic Labs** | Execution environment -- Academy cases execute within Labs sandboxes; Labs provides process isolation, resource monitoring, and audit trails for all interactive content | [prismatic_labs](../prismatic_labs/README.md) |
| **Prismatic API** | REST gateway -- Academy endpoints are auto-discovered and exposed as REST API on port 4004; API is the interactive documentation source | [prismatic_api](../prismatic_api/README.md) |
| **Prismatic Auth** | Authorization -- Academy sessions use platform authentication, RBAC, and user identity for progress tracking | [prismatic_auth](../prismatic_auth/README.md) |
| **Prismatic Safety** | Safety guardrails -- circuit breakers, rate limiting, and quality floor enforcement protect Academy operations | [prismatic_safety](../prismatic_safety/README.md) |
| **Prismatic Web** | Host application -- Academy UI is mounted as LiveView routes within the web interface on port 4000 | [prismatic_web](../prismatic_web/README.md) |
| **Prismatic Telemetry** | Observability -- Academy operations emit telemetry events for learning analytics and performance monitoring | [prismatic_telemetry](../prismatic_telemetry/README.md) |
| **Prismatic Core** | Core traits -- provides fundamental traits, protocols, and utilities used across Academy modules | [prismatic_core](../prismatic_core/README.md) |
| **Prismatic Lean** | Formal verification -- Lean4 Labs cases in the Academy use theorem proving and type checking | [prismatic_lean](../prismatic_lean/README.md) |
| **Prismatic Blackboard** | Shared memory -- Blackboard Labs cases leverage the blackboard architecture for multi-agent coordination exercises | [prismatic_blackboard](../prismatic_blackboard/README.md) |

### Architecture Documentation

| Document | Description | Link |
|----------|-------------|------|
| Labs Architecture Summary | Architecture of the Labs sandbox system used by Academy cases | [docs/architecture/LABS-ARCHITECTURE-SUMMARY.md](../../docs/architecture/LABS-ARCHITECTURE-SUMMARY.md) |
| Labs Technical Specifications | Technical specs for execution environments and resource limits | [docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md](../../docs/architecture/LABS-TECHNICAL-SPECIFICATIONS.md) |
| Labs Framework Architecture | Detailed framework design for sandboxed execution | [docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md](../../docs/architecture/LABS-FRAMEWORK-ARCHITECTURE.md) |
| Cross-Component Integration | Integration patterns across IDE, Labs, Academy, and API | [docs/architecture/cross-component-integration.md](../../docs/architecture/cross-component-integration.md) |
| IDE LiveView Architecture | IDE LiveView design that Academy katas launch into | [docs/architecture/prompt-ide-liveview.md](../../docs/architecture/prompt-ide-liveview.md) |

### Glossary Terms

| Term | Definition Link |
|------|----------------|
| LiveView | [sites/promo/content/glossary/liveview.md](../../sites/promo/content/glossary/liveview.md) |
| Phoenix | [sites/promo/content/glossary/phoenix.md](../../sites/promo/content/glossary/phoenix.md) |
| OTP | [sites/promo/content/glossary/otp.md](../../sites/promo/content/glossary/otp.md) |
| GenServer | [sites/promo/content/glossary/genserver.md](../../sites/promo/content/glossary/genserver.md) |
| Process Isolation | [sites/promo/content/glossary/process-isolation.md](../../sites/promo/content/glossary/process-isolation.md) |
| Supervision Tree | [sites/promo/content/glossary/supervision-tree.md](../../sites/promo/content/glossary/supervision-tree.md) |
| ETS | [sites/promo/content/glossary/ets.md](../../sites/promo/content/glossary/ets.md) |
| Ecto | [sites/promo/content/glossary/ecto.md](../../sites/promo/content/glossary/ecto.md) |
| Telemetry | [sites/promo/content/glossary/telemetry.md](../../sites/promo/content/glossary/telemetry.md) |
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

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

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

- `ContentMetrics`
- `CrisisTraining.CharacterVoice`
- `CrisisTraining.CoachingSystem`
- `CrisisTraining.SpeechProcessor`
- `CrisisTraining.VideoRegistry`
- `CrisisTraining.VideoScenarioEngine`
- `CrisisTraining.VideoScenarioLive`
- `CrisisTraining.VoiceNegotiation`
- `Enhancement`
- `Path`
- `PrismaticAcademy`
- `PrismaticAcademy.AIContentGenerator`
- `PrismaticAcademy.AIContentGenerator.ContentCache`
- `PrismaticAcademy.AIContentGenerator.TemplateEngine`
- `PrismaticAcademy.AIContentGenerator.TypeStrategy`
- `PrismaticAcademy.Application`
- `PrismaticAcademy.Badges`
- `PrismaticAcademy.Case`
- `PrismaticAcademy.ContentAnalytics`
- `PrismaticAcademy.ContentEnhancer`
- `PrismaticAcademy.DdIntegration`
- `PrismaticAcademy.Exercises.Catalog`
- `PrismaticAcademy.Exercises.Exercise`
- `PrismaticAcademy.GlossaryIntegration`
- `PrismaticAcademy.InterconnectionEngine`
- `PrismaticAcademy.LabsBridge`
- `PrismaticAcademy.LabsIntegration`
- `PrismaticAcademy.LearnTarget`
- `PrismaticAcademy.LearningPaths`
- `PrismaticAcademy.Progress`
- `PrismaticAcademy.ProgressTracker`
- `PrismaticAcademy.Session`
- `PrismaticAcademy.SessionManager`
- `PrismaticAcademy.Telemetry`
- `PrismaticAcademy.Templates.P5VisualizationExamples`
- `PrismaticAcademy.Topic`
- `PrismaticAcademy.TopicRegistry`
- `PrismaticAcademy.Topics.APISecurityAnalysis`
- `PrismaticAcademy.Topics.AdvancedDataAnalysis`
- `PrismaticAcademy.Topics.AdvancedThreatHunting`
- `PrismaticAcademy.Topics.AiMlSecurityDefense`
- `PrismaticAcademy.Topics.CognitiveLoadCrisisManagement`
- `PrismaticAcademy.Topics.ComplianceAutomationFramework`
- `PrismaticAcademy.Topics.CounterfactualGeneration`
- `PrismaticAcademy.Topics.DataPreprocessing`
- `PrismaticAcademy.Topics.DecisionIntegrity`
- `PrismaticAcademy.Topics.DevOpsSecurityPipeline`
- `PrismaticAcademy.Topics.DimensionalityReduction`
- `PrismaticAcademy.Topics.DistributionDriftDetection`
- `PrismaticAcademy.Topics.FeatureAttribution`
- `PrismaticAcademy.Topics.MultiCriteriaAggregation`
- `PrismaticAcademy.Topics.NetworkIntelligenceGathering`
- `PrismaticAcademy.Topics.OSINTSignalSynthesis`
- `PrismaticAcademy.Topics.ProbabilityCalibration`
- `PrismaticAcademy.Topics.SensitivityAnalysis`
- `PrismaticAcademy.Topics.SocialMediaOSINT`
- `PrismaticAcademy.Topics.UncertaintyQuantification`
- `PrismaticAcademy.UnifiedNavigation`
- `PrismaticAcademy.UnifiedProgressTracker`
- `ProgressRecord`
- `Step`
<!-- /RDME:MODULE-INDEX -->
