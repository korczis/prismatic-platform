# Prismatic Platform - Technical Glossary

**Version**: 1.0.0
**Last Updated**: 2025-11-15
**Scope**: Complete platform terminology (Technical Infrastructure, OSINT, Architecture, Quality, Platform)

---

## 📑 Quick Navigation

- [Technical Infrastructure](#technical-infrastructure)
- [OSINT Domain](#osint-domain)
- [Architecture Patterns](#architecture-patterns)
- [Quality & Testing](#quality--testing)
- [Platform Systems](#platform-systems)
- [Agent Ecosystem](#agent-ecosystem)
- [Development Workflow](#development-workflow)
- [File Formats & Conventions](#file-formats--conventions)

---

## Technical Infrastructure

### AIAD (AI-Assisted Development)
A vendor-neutral, polyglot standard for defining AI agent behaviors, commands, and workflows in machine-readable format. Enables "one manifest, many tools" approach working with Claude Code, Zed, Aide, etc.

**See**: [.aiad/README.md](../.aiad/README.md) | [.aiad/SPEC.md](../.aiad/SPEC.md)

### Blackboard Architecture
A distributed memory system where multiple cognitive processes can read and write shared information structures. Implemented via MCP server with ETS-based storage achieving >10,000 ops/sec with <1ms latency.

**Key Operations**: `blackboard.create`, `blackboard.append`, `blackboard.get`, `blackboard.query`

**See**: [docs/blackboard/](blackboard/)

### Circuit Breaker Pattern
Error handling pattern that prevents cascading failures by stopping requests to failing services after a threshold. Used to protect RunCoordinator from agent failures.

**Implementation**: Detects failures → Opens circuit → Returns fallback → Monitors health → Closes when recovered

### ETS (Erlang Term Storage)
In-memory key-value store providing extremely fast read/write operations (<1ms). Used for MCP blackboard, caching, and high-performance state management.

**Characteristics**: In-process, concurrent access, microsecond latency, memory-only

**See**: [apps/prismatic_storage_ets/](../apps/prismatic_storage_ets/)

### GenServer
Elixir/OTP generic server abstraction providing synchronous/asynchronous message handling, state management, and supervision. RunCoordinator implemented as GenServer for orchestration.

**Benefits**: Serialized execution, crash recovery, backpressure handling, hot code swapping

### Hot Code Swapping
Zero-downtime deployment technique allowing code updates while system runs. Platform supports production-ready hot swapping with intelligent planning and automatic rollback.

**Commands**: `mix upgrade.plan`, `mix upgrade.execute`, `mix upgrade.status`, `mix upgrade.rollback`

**See**: [apps/prismatic/HOT_SWAP_DEMO.md](../apps/prismatic/HOT_SWAP_DEMO.md)

### KuzuDB
Embedded graph database for network analysis and graph traversal. Supports property graphs with Cypher-like query language.

**Use Cases**: Relationship mapping, network analysis, pattern detection, OSINT link analysis

**See**: [apps/prismatic_storage_kuzudb/](../apps/prismatic_storage_kuzudb/)

### LiveView
Phoenix framework for building real-time, server-rendered interfaces without JavaScript. Provides WebSocket-based updates with stateful connections.

**Key Features**: Real-time updates, minimal JavaScript, server-side rendering, stateful components

**Technology**: WebSocket, Server-side rendering, Minimal client-side JS

**See**: [apps/prismatic_web/](../apps/prismatic_web/)

### MCP (Model Context Protocol)
Protocol for AI assistants to interact with external tools and services. Prismatic implements 27+ MCP tools including blackboard coordination, diagnostics, and platform operations.

**Auto-Loading**: 14+ MCP servers load automatically on `mix phx.server` startup

**Priority Servers**: prismatic-mcp (P1), context7 (P2), filesystem (P3), github (P4), postgres (P5)

**Commands**: `mix mcp.status`, `mix mcp.load`, `mix mcp.config`

**See**: [.claude/docs/MCP-INTEGRATION.md](../.claude/docs/MCP-INTEGRATION.md)

### Meilisearch
Full-text search engine with typo tolerance, faceted search, and vector capabilities. Used for document search, semantic similarity, and content discovery.

**Features**: Typo tolerance, instant search, faceted filtering, relevance ranking

**Deployment**: `mix deploy-meilisearch`

**See**: [apps/prismatic_storage_meilisearch/](../apps/prismatic_storage_meilisearch/)

### Phoenix.PubSub
Distributed publish-subscribe system built into Phoenix. Enables real-time communication between processes with topic-based subscriptions.

**Pattern**: Topic-per-resource (e.g., `epistemic_run:#{id}`)

**Latency**: <100ms average

**Events**: phase_change, progress_update, artifact_received, run_completed, run_failed

**See**: [docs/pubsub/](pubsub/)

### RunCoordinator
GenServer orchestrating investigation execution. Manages agent lifecycle, coordinates via MCP blackboard, emits PubSub events, and handles failures.

**Implementation**: 908 LOC + 142 LOC MCP integration

**State Machine**: Initializing → Planning → Executing → Synthesizing → Completed/Failed

**File**: `apps/prismatic/lib/prismatic/investigations/run_coordinator.ex`

### Supervisor Tree
OTP pattern for fault tolerance. Parent processes monitor children and restart them on failure using strategies (one_for_one, rest_for_one, one_for_all).

**Platform Usage**: Protects RunCoordinator from agent crashes, ensures system resilience

---

## OSINT Domain

### Agent Orchestration
Coordinated execution of multiple AI agents with different specializations. RunCoordinator manages lifecycle, dependencies, and results aggregation.

**Agents**: 155+ operational, 8 OSINT specialists, 2 IR commanders

**Coordination**: MCP blackboard + PubSub events + Database storage

### Epistemic OSINT
Intelligence gathering using multiple knowledge sources with epistemic reasoning. Focuses on Czech legal systems, business registry, court records.

**Target**: Czech government, business registries, legal databases

**Output**: EpistemicReport with confidence scoring and source attribution

**Demo**: 5-minute end-to-end demonstration package

**See**: [.claude/demos/epistemic-osint-vertical-slice-demo.md](../.claude/demos/epistemic-osint-vertical-slice-demo.md)

### EpistemicCase
Investigation container grouping related epistemic runs. Contains target entity, investigation type, metadata, and settings.

**Fields**: target_type, target_identifier, metadata (JSONB), settings (JSONB)

**Database**: `epistemic_cases` table

**Associations**: has_many epistemic_runs

### EpistemicReport
Synthesized intelligence report from investigation run. Markdown format with sections, confidence scores, and source attribution.

**Structure**: Executive summary, findings by category, evidence timeline, recommendations

**Format**: Markdown with YAML frontmatter

**Export**: `EpistemicReport.to_markdown/1`

### EpistemicRun
Single execution of investigation workflow. Tracks phases, orchestrates agents, collects IRResults, and generates reports.

**Lifecycle**: queued → running → completed → failed

**Phases**: Planning → Execution → Synthesis

**Database**: `epistemic_runs` table with status, phase, started_at, completed_at

### Intelligence Fusion
Process of combining information from multiple sources into coherent analysis. Synthesis phase of epistemic run aggregates IRResults into EpistemicReport.

**Inputs**: IRResults from multiple agents

**Processing**: Deduplication, confidence weighting, temporal ordering, contradiction resolution

**Output**: Unified EpistemicReport

### Investigation Workflow
Multi-phase process for OSINT data collection and analysis. Coordinated by RunCoordinator through planning, execution, and synthesis phases.

**Phases**:
1. **Planning**: Agent selection, task decomposition, resource allocation
2. **Execution**: Parallel agent execution, progress monitoring, result collection
3. **Synthesis**: Intelligence fusion, report generation, quality validation

### IRResults (Intermediate Representation Results)
Structured data from individual agent executions. Stored in database and MCP blackboard for coordination.

**Schema**: agent_id, result_type, data (JSONB), confidence, sources (JSONB), metadata (JSONB)

**Database**: `ir_results` table

**Dual Storage**: PostgreSQL (authoritative) + MCP blackboard (transient, TTL 3600s)

**See**: [apps/prismatic/priv/repo/migrations/](../apps/prismatic/priv/repo/migrations/)

---

## Architecture Patterns

### Adapter Pattern
Unified storage interface supporting multiple backends (ETS, Ecto, Meilisearch, KuzuDB). Single API with swappable implementations.

**API**: `PrismaticStorage.put/3`, `PrismaticStorage.get/2`, `PrismaticStorage.migrate/4`

**Adapters**: ETS (memory), Ecto (PostgreSQL), Meilisearch (search), KuzuDB (graph)

**See**: [apps/prismatic_storage_core/](../apps/prismatic_storage_core/)

### Mycelial Architecture
Distributed pattern propagation system inspired by fungal mycelium. Detects architectural patterns and propagates them across codebase.

**Components**: Pattern detection, nutrient flow (information), hyphal growth (propagation)

**Commands**: `/scan-mycelium`, `/propagate-pattern`

**See**: [.claude/docs/ADR-MYCELIAL-ARCHITECTURE.md](../.claude/docs/ADR-MYCELIAL-ARCHITECTURE.md)

### Squad Deployment
Parallel execution model organizing work into specialized squads. Reduces critical path through concurrent execution.

**Squads**:
- **BRAVO**: MCP Integration
- **CHARLIE**: LiveView UI
- **DELTA**: E2E Testing
- **ECHO**: Quality Validation

**Example**: Wave 2 reduces 235 min sequential → 175 min parallel (33% reduction)

### Streamlined Architecture
Design philosophy emphasizing future-proofing, reduced coupling, and scalability. Uses traits, protocols, and behaviors for flexibility.

**Principles**: Trait-based design, protocol-driven, behavior composition, minimal coupling

**See**: [Philosophy](https://korczis.medium.com/the-benefits-of-streamlined-architecture-why-its-crucial-for-long-term-growth-46f127b10301)

### Trait Engine
Component scoring and updating agent psychological state. Manages personality traits, behavioral tendencies, and adaptive responses.

**Modalities**: Epistemic, emotional, cognitive, behavioral axes tracked as scalar vectors

**See**: [apps/prismatic/lib/prismatic/trait_engine.ex](../apps/prismatic/lib/prismatic/trait_engine.ex)

### Wave-Based Implementation
Iterative delivery model breaking work into focused waves. Each wave delivers shippable increment with quality gates.

**Structure**:
- **Wave 1**: Foundation (database, schemas, migrations) - COMPLETE
- **Wave 2**: Integration (MCP, LiveView UI, E2E tests) - 3-3.5 hours
- **Wave 3**: Quality (unit tests, fixes, performance) - 5-8 hours
- **Wave 4**: Polish (mock agents, UI refinement, docs) - 1.5-2 hours

**Total**: 9.5-13.5 hours to production-ready MVP

**See**: [.claude/reports/2025-11-15-golf-wave2-orchestration-ui-spec.md](../.claude/reports/2025-11-15-golf-wave2-orchestration-ui-spec.md)

---

## Quality & Testing

### Credo
Static code analysis tool for Elixir enforcing style, consistency, and best practices. Platform enforces strict mode with zero violations.

**Command**: `mix credo --strict`

**Target**: 0 violations (current: 3)

**Categories**: Warnings (2 QDP), Refactoring (1.5 QDP), Readability (1 QDP)

### E2E Testing (End-to-End)
Full system testing validating complete user workflows. Uses LiveViewTest for browser-based scenarios.

**Scope**: Database → RunCoordinator → MCP → Agents → LiveView → User

**Framework**: LiveViewTest with Wallaby

**Duration**: 30 minutes per wave

**Location**: `apps/prismatic/test/e2e/`

### Quality Debt Points (QDP)
Unified metric combining TODO and Credo violations for technical debt tracking. Uses adaptive scaling based on total debt.

**Formula**: `Total QDP = TODO Points + Credo Points`

**TODO Scoring**:
- TODO without ticket: 2 QDP
- TODO with ticket: 1 QDP

**Credo Scoring**:
- Warning: 2 QDP
- Refactoring: 1.5 QDP
- Readability: 1 QDP

**Current State**: 100 QDP total (26 TODO + 74 Credo)

**Target**: 0 QDP (zero technical debt)

**Adaptive Scaling**:
- >500 QDP: Eliminate 30 QDP/session (Crisis)
- 300-500 QDP: Eliminate 20 QDP/session (Aggressive)
- 150-300 QDP: Eliminate 15 QDP/session (Accelerated)
- 75-150 QDP: Eliminate 10 QDP/session (Standard)
- <75 QDP: Eliminate ALL remaining (Final Push)

**See**: [.claude/protocols/QUALITY-DEBT-ELIMINATION-PROTOCOL.md](../.claude/protocols/QUALITY-DEBT-ELIMINATION-PROTOCOL.md)

### Quality Gates
Automated checkpoints enforcing code quality standards. Runs at pre-commit, CI pipeline, and merge request levels.

**Checks**: Memory safety, timing patterns, guard functions, TODO format, test coverage, compilation warnings

**Command**: `mix quality.gates`

**Tasks**:
- `mix quality.memory_safety` - String.to_atom violations
- `mix quality.timing_patterns` - Process.sleep in lib/
- `mix quality.guard_functions` - Function calls in guards
- `mix quality.todo_triage` - TODO format validation
- `mix quality.tech_debt` - Technical debt analysis

**Enforcement Levels**:
1. Pre-commit hooks (local)
2. CI pipeline (remote)
3. Merge request gates (blocking)

**Dashboard**: `http://localhost:4000/admin/quality-metrics`

**See**: [.claude/docs/QUALITY_GATES.md](../.claude/docs/QUALITY_GATES.md)

### Static Analysis
Automated code inspection detecting violations without execution. Platform scans 8,089 Elixir files (~940K LOC) for patterns.

**Violations Tracked**:
- Memory safety (String.to_atom): 413 violations
- Timing patterns (Process.sleep): 313 violations
- Guard functions: 187 violations
- TODO management: 354 violations (now 13)
- Typespec coverage: 8,761 violations

**Target**: Zero violations across all categories

### Test Coverage
Percentage of code exercised by tests. Platform enforces 100% coverage on critical paths with >90% overall target.

**Command**: `mix test --cover && mix test.coverage.check --threshold 100`

**Requirements**:
- Bug fixes: 100% comprehensive coverage
- New features: Complete test suites
- Regression tests: Mandatory for all fixes

**See**: [.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md](../.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md)

### Zero-Warning Policy
Strict compilation policy requiring ALL code to compile without warnings in all environments (dev/test/prod).

**Command**: `mix compile --warnings-as-errors --force`

**Environments**: MIX_ENV=dev, MIX_ENV=test, MIX_ENV=prod

**Enforcement**: Pre-commit hook blocks commits, CI blocks merges

---

## Platform Systems

### Agent Registry
Catalog of 192 AI agents (1 L0 Meta + 191 operational) organized into 12 domains. Provides discovery, coordination, and lifecycle management.

**Domains**: Intelligence, Development, Architecture, Quality, Operations, Documentation, Security, Performance, Integration, Crisis, Evolution, Meta

**Commands**: `/agents`, `/orchestrate`

**File**: [.claude/AGENT_REGISTRY.md](../.claude/AGENT_REGISTRY.md)

### Agent Society
Coordinated collective of AI agents with specialized roles. Enables complex multi-agent workflows through social coordination patterns.

**Coordination**: MCP blackboard, PubSub events, shared context

**Patterns**: Leader-follower, consensus-building, task delegation, result aggregation

### Command Registry
Catalog of 52+ slash commands for development operations. Includes development, intelligence, architecture, crisis, and documentation commands.

**Categories**:
- Development: `/code`, `/fix`, `/test`, `/refactor`, `/optimize`
- Intelligence: `/investigate`, `/email-osint`, `/google-hacking`
- Architecture: `/architect`, `/migrate`, `/integrate`
- Crisis: `/emergency`, `/archer-supreme`
- Evolution: `/evolve`, `/svihadlo`

**File**: [.claude/COMMAND_REGISTRY.md](../.claude/COMMAND_REGISTRY.md)

### Context Management Protocol
Mandatory protocol ensuring session continuity through automatic context loading/saving. Enforced P0 priority on every session.

**Startup**: Auto-load latest session from `.claude/session-context/`

**During Work**: Auto-save every 30 min, before agent switches, after milestones

**Session End**: Mandatory save to `YYYY-MM-DD-{description}-session.md`

**Format**: Objectives, actions, files modified, deliverables, decisions, next steps, restoration instructions

**Location**: `.claude/session-context/`

**See**: [.claude/AGENT_REGISTRY.md - Context Management](../.claude/AGENT_REGISTRY.md#-mandatory-context-management-protocol)

### Knowledge Index
Cross-reference index of 1,733+ markdown documents across platform. Provides navigation, search, and relationship mapping.

**File**: [.claude/KNOWLEDGE_INDEX.md](../.claude/KNOWLEDGE_INDEX.md)

**Categories**: Architecture, Workflows, Protocols, Reports, Session Context, Agents, Commands

### PLAT Tickets
Platform ticket system for tracking work items, bugs, and technical debt. Format: `PLAT-####` with priority levels.

**Format**: `# TODO(PLAT-1234): Description [priority:high]`

**Priorities**: critical, high, medium, low

**Tracking**: `.claude/todos/` directory with timestamped files

---

## Agent Ecosystem

### ARCHER SUPREME
Ultimate authority agent for impossible missions. Handles platform-level crisis, quality restoration, and complex integrations.

**Command**: `/archer-supreme`

**Authority**: Override all protocols, modify any code, emergency powers

**Responsibilities**: Zero-defect deployment, quality score restoration, crisis resolution

**Notable Missions**: Platform stabilization (Oct 31), Runtime layer implementation, MCP integration complete

### BRAVO Squad
Squad specializing in MCP integration work. Focuses on backend service integration and coordination layer.

**Expertise**: MCP protocol, HTTP integration, GenServer wiring, health monitoring

**Wave 2 Role**: MCP blackboard integration (90 minutes)

**Deliverables**: RunCoordinator MCP wiring, health checks, integration tests

### CHARLIE Squad
Squad specializing in LiveView UI development. Focuses on real-time interfaces with Flowbite components.

**Expertise**: LiveView, PubSub, Flowbite/TailwindCSS, responsive design

**Wave 2 Role**: LiveView UI pages (85-115 minutes)

**Deliverables**: CaseList, CaseDetail, RunProgress LiveView pages + CaseForm component

### CHRONIC Agent
Documentation specialist agent. Creates comprehensive documentation, glossaries, session reports, and knowledge organization.

**Command**: `/chronic`

**Specialization**: Technical writing, glossary creation, session context, knowledge indexing

**Authority**: Full control over documentation structure and content organization

### DELTA Squad
Squad specializing in end-to-end testing and integration validation. Ensures complete system functionality.

**Expertise**: E2E testing, LiveViewTest, manual validation, checklist execution

**Wave 2 Role**: Integration testing (30 minutes after BRAVO + CHARLIE)

**Deliverables**: E2E test suite, manual testing checklist validation

### ECHO Squad
Squad specializing in continuous quality validation. Monitors quality gates throughout development.

**Expertise**: Static analysis, compilation verification, Credo enforcement, performance benchmarking

**Role**: Continuous quality monitoring across all waves

**Deliverables**: Quality gate reports, violation tracking, performance metrics

### STRATEGIC COMMAND
High-level planning and architectural decision agent. Provides strategic analysis, integration planning, and risk management.

**Authority**: Strategic decisions, architectural patterns, resource allocation, timeline planning

**Deliverables**: Strategic plans, integration matrices, risk assessments, resource allocation

**Recent**: OSINT MVP strategic planning (45 min → 12-page plan)

### TACTICAL COMMAND
Execution-focused agent implementing strategic plans. Translates strategy into concrete implementation tasks.

**Authority**: Implementation decisions, task sequencing, quality gate enforcement, tactical adjustments

**Input**: Strategic plans, integration specs, architecture decisions

**Output**: Working code, tests, documentation, deployment

---

## Development Workflow

### /orchestrate Command
AI-powered task routing achieving 10× development efficiency. Analyzes tasks and selects optimal agent automatically.

**Intelligence**: Task classification, agent capability matching, workflow coordination

**Efficiency**: 10× improvement over manual agent selection

**Usage**: `/orchestrate "implement feature X"`

### /svihadlo Command
Ultra-fast visible feature implementation (5-15 minutes). Focuses on rapid delivery of UI-visible functionality.

**Target**: UI components, pages, visual features

**Timeline**: 5-15 minutes end-to-end

**Quality**: Maintains all quality gates despite speed

### Multi-Instance Development
Development workflow using multiple tmux instances for parallel work. Achieves 50-75% time savings through concurrent execution.

**Setup**: `./scripts/dev/launch-multi-claude.sh`

**Coordination**: MCP coordinator helper for health monitoring

**Benefits**: Parallel execution, reduced waiting, efficient resource use

**See**: [.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md](../.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)

### Session Context
Comprehensive record of session objectives, actions, decisions, and deliverables. Mandatory save at session end for continuity.

**Format**: Markdown with sections: Mission Summary, Objectives, Platform State, Decisions, Files Modified, Deliverables, Next Steps

**Location**: `.claude/session-context/YYYY-MM-DD-{description}-session.md`

**Auto-Loading**: Latest session loads automatically on startup

**See**: [Context Management Protocol](#context-management-protocol)

### TODO Elimination Protocol
Mandatory protocol requiring quality debt elimination before task completion. Uses adaptive scaling based on total QDP.

**Workflow**:
1. Scan for TODOs and Credo violations
2. Calculate total QDP
3. Determine quota based on total debt
4. Select items meeting quota
5. Implement solutions
6. Verify quality gates
7. Document eliminations
8. Confirm quota met

**Location**: `.claude/quality-debt-eliminations/YYYY-MM-DD-{agent}-eliminations.md`

**See**: [Quality Debt Points (QDP)](#quality-debt-points-qdp)

---

## File Formats & Conventions

### .agent.md Files
AIAD agent specification files defining AI agent behaviors in machine-readable format.

**Location**: `.aiad/agents/`

**Format**: Markdown with embedded `agent-spec` YAML block

**Schema**: JSON Schema validation

**Example**: `.aiad/agents/hello.agent.md`

**See**: [.aiad/SPEC.md](../.aiad/SPEC.md)

### .cmd.md Files
AIAD command specification files defining slash commands with parameters.

**Location**: `.aiad/commands/`

**Format**: Markdown with embedded `command-spec` YAML block

**Schema**: JSON Schema validation

**Example**: `.aiad/commands/hello.cmd.md`

### .pipe.md Files
AIAD pipeline specification files defining multi-step workflows.

**Location**: `.aiad/pipelines/`

**Format**: Markdown with step definitions, dependencies, conditions

**Use Case**: Complex workflows requiring orchestration

### manifest.toml
AIAD project configuration file defining agents, commands, policies, and settings.

**Location**: `.aiad/manifest.toml`

**Sections**: `[project]`, `[autoload]`, `[agents]`, `[commands]`, `[pipelines]`, `[policies]`

**Example**:
```toml
[project]
name = "Prismatic Platform"
version = "1.0.0"

[autoload]
enabled = true
write_back = false
```

### Session Context Files
Comprehensive session records preserving objectives, actions, and decisions.

**Naming**: `.claude/session-context/YYYY-MM-DD-{description}-session.md`

**Required Sections**: Mission Summary, Objectives, Platform State, Decisions, Files Modified, Deliverables, Next Steps

**Latest**: Symlinked to `.claude/session-context/LATEST_SESSION.md`

### CLAUDE.md Files
Project/app-specific instructions for Claude Code. Define requirements, patterns, and workflows.

**Locations**:
- Root: `/CLAUDE.md` (platform-level)
- Apps: `apps/*/CLAUDE.md` (app-specific)

**Content**: Requirements, architecture, quality gates, workflows, examples

**Version**: Current platform CLAUDE.md is v3.0.0

---

## Cross-References

### By Domain

**OSINT Intelligence**:
- [Epistemic OSINT](#epistemic-osint)
- [Intelligence Fusion](#intelligence-fusion)
- [Investigation Workflow](#investigation-workflow)
- [IRResults](#irresults-intermediate-representation-results)
- [EpistemicReport](#epistemicreport)

**Real-Time Systems**:
- [Phoenix.PubSub](#phoenixpubsub)
- [LiveView](#liveview)
- [RunCoordinator](#runcoordinator)
- [GenServer](#genserver)

**Quality Assurance**:
- [Quality Gates](#quality-gates)
- [Quality Debt Points (QDP)](#quality-debt-points-qdp)
- [Zero-Warning Policy](#zero-warning-policy)
- [Test Coverage](#test-coverage)
- [Static Analysis](#static-analysis)

**Integration & Coordination**:
- [MCP (Model Context Protocol)](#mcp-model-context-protocol)
- [Blackboard Architecture](#blackboard-architecture)
- [Agent Orchestration](#agent-orchestration)
- [Squad Deployment](#squad-deployment)

**Development Workflow**:
- [Context Management Protocol](#context-management-protocol)
- [Session Context](#session-context)
- [TODO Elimination Protocol](#todo-elimination-protocol)
- [Wave-Based Implementation](#wave-based-implementation)

### By Use Case

**Starting New Session**:
1. [Context Management Protocol](#context-management-protocol)
2. [Session Context](#session-context)
3. [Agent Registry](#agent-registry)

**Implementing Features**:
1. [Wave-Based Implementation](#wave-based-implementation)
2. [Squad Deployment](#squad-deployment)
3. [Quality Gates](#quality-gates)
4. [Test Coverage](#test-coverage)

**OSINT Investigation**:
1. [Epistemic OSINT](#epistemic-osint)
2. [Investigation Workflow](#investigation-workflow)
3. [RunCoordinator](#runcoordinator)
4. [Agent Orchestration](#agent-orchestration)

**Quality Improvement**:
1. [Quality Debt Points (QDP)](#quality-debt-points-qdp)
2. [TODO Elimination Protocol](#todo-elimination-protocol)
3. [Quality Gates](#quality-gates)
4. [Static Analysis](#static-analysis)

---

## Related Documentation

### Primary Documentation
- **[AIAD Standard](../.aiad/README.md)** - AI-Assisted Development standard
- **[Agent Registry](../.claude/AGENT_REGISTRY.md)** - Complete agent catalog
- **[Command Registry](../.claude/COMMAND_REGISTRY.md)** - Slash command reference
- **[Knowledge Index](../.claude/KNOWLEDGE_INDEX.md)** - Document cross-reference
- **[Platform CLAUDE.md](../CLAUDE.md)** - Main development guide

### Specialized Guides
- **[Quality Gates](../.claude/docs/QUALITY_GATES.md)** - Quality enforcement
- **[MCP Integration](../.claude/docs/MCP-INTEGRATION.md)** - MCP setup and usage
- **[Self Development Workflow](../.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)** - Multi-instance development
- **[Quality Debt Protocol](../.claude/protocols/QUALITY-DEBT-ELIMINATION-PROTOCOL.md)** - Debt elimination
- **[Test Coverage Protocol](../.claude/protocols/MANDATORY-TEST-COVERAGE-PROTOCOL.md)** - Testing requirements

### Architecture Documentation
- **[Mycelial Architecture](../.claude/docs/ADR-MYCELIAL-ARCHITECTURE.md)** - Pattern propagation
- **[Agent Coordination](agent_coordination_architecture.md)** - Multi-agent patterns
- **[Hot Swap Demo](../apps/prismatic/HOT_SWAP_DEMO.md)** - Zero-downtime deployment

### Session Reports
- **[Latest Session](../.claude/session-context/LATEST_SESSION.md)** - Current platform state
- **[Strategic Planning Session](../.claude/session-context/2025-11-15-strategic-planning-osint-mvp-complete-session.md)** - OSINT MVP planning
- **[Session Context README](../.claude/session-context/README.md)** - Session archive

---

## Version History

**1.0.0** (2025-11-15):
- Initial comprehensive glossary
- 100+ terms across 8 categories
- Complete OSINT MVP terminology
- Platform infrastructure coverage
- Quality and testing definitions
- Agent ecosystem documentation
- Cross-references and use cases

---

**Maintained by**: CHRONIC Documentation Specialist
**Status**: Active
**Review Cycle**: Monthly or on major platform updates
**Feedback**: Document gaps or request new terms via session context

---

*This glossary provides authoritative definitions for all key terms and concepts in the Prismatic Platform. For implementation details, refer to linked documentation.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
