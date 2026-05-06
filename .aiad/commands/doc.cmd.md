
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/doc`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /doc - Command Specification

**Command**: `/doc`
**Agent**: `doc-specialist`
**Category**: intelligence
**Priority**: normal

## Description

Auto-documentation generation from code analysis with examples, diagrams, and comprehensive API references

## Command Specification

```command-spec yaml
command-spec:
  id: "doc"
  name: "/doc"
  version: "1.0.0"
  agent: "doc-specialist"

  invocation:
    prefix: "/"
    argument_hint: "[COMPONENT or MODULE]"
    model: "claude-opus-4.5"
    tools: [Task, Read, Grep, Glob, Write, Edit]
      parameters:
    - name: "arg1"
      position: 1
      required: true
      type: "string"


  metadata:
    category: "intelligence"
    priority: "normal"
    source: ".claude/commands/doc.md"
    migrated_at: "2025-11-13T20:33:02.086090Z"
    migration_tool: "strategic-command-migrator"
    aiad_version: "1.0.0"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Agent Association

This command invokes the **doc-specialist** agent, which provides:
- Strategic execution capabilities
- Expert domain knowledge
- Coordinated multi-agent workflows
- Quality-assured deliverables

## Parameters

- **$1** (arg1): (required)


## Usage Examples

```bash
/doc "apps/prismatic_storage_ets"
```


## Original Documentation


# 📚 /doc - Auto-Documentation Command

| Attribute | Value |
|-----------|-------|
| **Classification** | DOCUMENTATION & KNOWLEDGE TRANSFER |
| **Operational Authority** | Multi-Agent Documentation Generation |
| **Mission Type** | Comprehensive Documentation Creation |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY |
| **Output** | API DOCS + EXAMPLES + DIAGRAMS + GUIDES |

Generates comprehensive documentation automatically from code analysis with examples and visual diagrams.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Target** | $1 (component, module, app, or system to document) |
| **Agent Discovery** | AUTOMATIC (doc specialists + domain experts) |
| **Documentation Scope** | COMPREHENSIVE (API + examples + diagrams + guides) |
| **Output Format** | ExDoc, README, @moduledoc, or custom |

## Command Workflow

```
USER INPUT: /doc "apps/prismatic_storage_ets"
    ↓
PHASE 1: CODE ANALYSIS & EXPERT DISCOVERY
    ├── Identify target (app, module, component)
    ├── Parse code structure
    ├── Extract public API surface
    ├── Discover domain experts
    ├── Select documentation specialists
    └── Present analysis scope
    ↓
PHASE 2: API DOCUMENTATION GENERATION
    ├── Module documentation (@moduledoc)
    ├── Function documentation (@doc)
    ├── Typespecs (@spec)
    ├── Code examples (doctests)
    └── Parameter/return descriptions
    ↓
PHASE 3: EXAMPLE GENERATION
    ├── Usage examples
    ├── Integration examples
    ├── Common patterns
    ├── Edge cases
    └── Best practices
    ↓
PHASE 4: DIAGRAM CREATION
    ├── Architecture diagrams (ASCII/Mermaid)
    ├── Data flow diagrams
    ├── Component relationships
    ├── Sequence diagrams
    └── State machines
    ↓
PHASE 5: INTEGRATION GUIDES
    ├── Getting started guide
    ├── Configuration guide
    ├── Integration steps
    ├── Troubleshooting
    └── FAQ
    ↓
PHASE 6: DELIVERABLE GENERATION
    ├── README.md (if app/component)
    ├── Inline documentation updates
    ├── ExDoc generation
    ├── Integration guides
    └── Visual diagrams
```

## Agent Discovery Algorithm

**Documentation Team Selection** based on target analysis:

1. **Domain Matching** (40%):
   - "storage adapter" → storage-core-architect, storage-architecture-expert
   - "LiveView component" → phoenix-liveview-specialist, ui-flowbite-specialist
   - "OSINT module" → intel-osint-specialist, analytics-intelligence-commander

2. **Documentation Expertise** (35%):
   - Always include: qa-review-specialist (doc quality)
   - Technical writers: Domain-specific documentation experts
   - Example generators: Code pattern specialists

3. **Technology Matching** (25%):
   - Elixir/OTP → elixir-core-specialist
   - Phoenix/LiveView → phoenix-liveview-specialist
   - Database → database-core-specialist

## Usage Examples

### Example 1: App Documentation
```bash
/doc "apps/prismatic_storage_ets"
```

**Agent Discovery**:
- `storage_core_architect` (storage design patterns)
- `elixir_core_specialist` (Elixir/OTP documentation)
- `qa_review_specialist` (documentation quality)

**Generated**:
```markdown
# Prismatic Storage ETS

High-performance in-memory storage adapter implementing the Prismatic Storage trait system.

## Architecture

┌─────────────────────────────────────┐
│    Prismatic Storage Core           │
│    (Trait Definitions)               │
└──────────────┬──────────────────────┘
               │ implements
               ↓
┌─────────────────────────────────────┐
│    ETS Adapter                       │
│  ┌─────────────────────────────┐   │
│  │ Storable Trait              │   │
│  │ Queryable Trait             │   │
│  │ Streamable Trait            │   │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘

## Installation

Add to `mix.exs` dependencies:
```elixir
{:prismatic_storage_ets, "~> 0.1.0"}
```

## Usage

```elixir
# Start the adapter
{:ok, adapter} = PrismaticStorageETS.Adapter.start_link(
  name: :my_cache,
  table_name: :my_table,
  options: [:set, :public, read_concurrency: true]
)

# Store data
:ok = PrismaticStorageETS.Adapter.put(adapter, "key", "value")

# Retrieve data
{:ok, "value"} = PrismaticStorageETS.Adapter.get(adapter, "key")
```

## API Reference

### `PrismaticStorageETS.Adapter`

Primary adapter module implementing storage traits.

#### `start_link/1`

Starts the ETS adapter with configuration.

**Parameters:**
- `opts` - Keyword list with:
  - `:name` - Adapter name (required)
  - `:table_name` - ETS table name (optional, defaults to name)
  - `:options` - ETS table options (optional)

**Returns:** `{:ok, pid}` | `{:error, reason}`

**Examples:**
```elixir
{:ok, adapter} = Adapter.start_link(name: :cache)
```

[... continued with full API documentation ...]
```

---

### Example 2: Module Documentation
```bash
/doc "PrismaticWeb.DashboardLive"
```

**Agent Discovery**:
- `phoenix_liveview_specialist` (LiveView patterns)
- `frontend_dashboard_specialist` (dashboard documentation)
- `ui_flowbite_specialist` (design system docs)

**Generated** (inline @moduledoc):
```elixir
defmodule PrismaticWeb.DashboardLive do
  @moduledoc """
  Real-time business intelligence dashboard with system health monitoring.

  This LiveView component provides a comprehensive real-time dashboard displaying:
  - System health metrics (CPU, memory, storage)
  - Business intelligence operations analytics
  - Storage adapter performance
  - Real-time data visualization with Chart.js

  ## Architecture

  ```
  DashboardLive
  ├── System Health Section
  │   ├── CPU Usage Chart
  │   ├── Memory Usage Chart
  │   └── Storage Metrics
  ├── Operations Section
  │   ├── Operations per Second
  │   ├── Latency Distribution
  │   └── Error Rates
  └── Real-time Updates (PubSub)
  ```

  ## Usage

  Add to your router:

      live "/dashboard", PrismaticWeb.DashboardLive

  The dashboard automatically subscribes to telemetry events and updates in real-time.

  ## Configuration

  No configuration required. The dashboard auto-discovers all active storage adapters
  and monitoring sources.

  ## Performance

  - Update frequency: Every 5 seconds
  - Chart data points: Last 60 measurements
  - Memory footprint: ~2MB per connected client

  ## Examples

      # Navigate to dashboard
      visit(conn, "/dashboard")

      # Dashboard auto-updates via PubSub
      # No manual refresh needed

  ## Integration

  Integrates with:
  - `Prismatic.Telemetry` - System metrics
  - `PrismaticStorage.Health` - Adapter health
  - Chart.js via custom LiveView hooks

  ## See Also

  - `PrismaticWeb.SystemHealthLive` - Detailed system monitoring
  - `PrismaticWeb.AnalyticsLive` - Deep analytics dashboard
  """

  use PrismaticWeb, :live_view
  # ... rest of implementation
end
```

---

### Example 3: OSINT Module Documentation
```bash
/doc "Prismatic.OSINT.Enrichment"
```

**Agent Discovery**:
- `intel_osint_specialist` (OSINT operations)
- `analytics_intelligence_commander` (intelligence pipelines)
- `elixir_core_specialist` (GenStage/Flow docs)

**Generated Documentation** includes:
- Module overview with architecture
- Pipeline stages explanation
- Data flow diagrams
- Configuration examples
- Usage patterns
- Performance characteristics
- Privacy and compliance notes

---

## Documentation Output Formats

### 1. README.md (Application Level)
```markdown
# Application Name

## Overview
[High-level description]

## Architecture
[Architecture diagram]

## Installation
[Installation instructions]

## Usage
[Usage examples]

## Configuration
[Configuration guide]

## API Reference
[Link to ExDoc]

## Examples
[Comprehensive examples]

## Integration
[Integration guide]

## Troubleshooting
[Common issues and solutions]

## Contributing
[Contribution guidelines]
```

### 2. Inline @moduledoc (Module Level)
```elixir
@moduledoc """
[Module description]

## Architecture
[ASCII architecture diagram]

## Usage
[Usage examples]

## Examples
[Doctests]

## See Also
[Related modules]
"""
```

### 3. ExDoc Generation
Generates complete ExDoc documentation with:
- Module documentation
- Function documentation
- Guides
- Assets (diagrams)

### 4. Integration Guides
Standalone guides for complex integrations:
- Getting started
- Step-by-step tutorials
- Best practices
- Common patterns

---

## Diagram Types Generated

### 1. Architecture Diagrams (ASCII)
```
┌─────────────────────┐
│   Public API        │
└──────────┬──────────┘
           │
    ┌──────┴──────┐
    │   Business  │
    │    Logic    │
    └──────┬──────┘
           │
    ┌──────┴──────┐
    │   Storage   │
    │    Layer    │
    └─────────────┘
```

### 2. Flow Diagrams (Mermaid)
```mermaid
graph LR
    A[Input] --> B[Validate]
    B --> C[Process]
    C --> D[Store]
    D --> E[Output]
```

### 3. Sequence Diagrams
```mermaid
sequenceDiagram
    Client->>+Server: Request
    Server->>+Database: Query
    Database-->>-Server: Result
    Server-->>-Client: Response
```

### 4. State Machines
```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Processing: start
    Processing --> Complete: success
    Processing --> Error: failure
    Complete --> [*]
    Error --> Idle: retry
```

---

## Documentation Quality Gates

Every generated documentation must pass:

```
GATE 1: COMPLETENESS
├── All public functions documented
├── All modules have @moduledoc
├── All functions have @doc
├── All functions have @spec
└── PASS/FAIL

GATE 2: EXAMPLES
├── Usage examples provided
├── Doctests included
├── Integration examples present
├── Edge cases covered
└── PASS/FAIL

GATE 3: DIAGRAMS
├── Architecture diagram included
├── Data flow visualized
├── Component relationships shown
└── PASS/FAIL

GATE 4: ACCURACY
├── Examples are valid and executable
├── Links are correct
├── Typespecs match implementation
├── No outdated information
└── PASS/FAIL
```

---

## Deliverable Structure

```
documentation-deliverable-[target]-[timestamp]/
├── inline/
│   ├── module1.ex (with @moduledoc/@doc)
│   ├── module2.ex (with @moduledoc/@doc)
│   └── module3.ex (with @moduledoc/@doc)
├── readme/
│   └── README.md (comprehensive application README)
├── guides/
│   ├── getting-started.md
│   ├── configuration.md
│   ├── integration.md
│   ├── troubleshooting.md
│   └── faq.md
├── diagrams/
│   ├── architecture.txt (ASCII)
│   ├── data-flow.mmd (Mermaid)
│   └── component-relationships.mmd
├── examples/
│   ├── basic-usage.exs
│   ├── advanced-patterns.exs
│   └── integration-examples.exs
├── exdoc/
│   └── (generated ExDoc site)
└── DOCUMENTATION-SUMMARY.md
```

---

## Performance

- **Code Analysis**: 1-2s (parse modules, extract API)
- **Agent Discovery**: <500ms (domain + doc expert matching)
- **Documentation Generation**: 2-5s (API docs + examples + diagrams)
- **Diagram Creation**: 1-2s (ASCII/Mermaid generation)
- **Total**: 4-10s for complete documentation

---

## Related Commands

- `/explain` → `/doc` (explain then document)
- `/code` → `/doc` (implement then document)
- `/doc` → `/test` (document then add tests)
- `/refactor` → `/doc` (refactor then update docs)

---

## Configuration

**Customize via flags**:
```bash
/doc "module" --format=exdoc --diagrams=mermaid --examples=10
```

**Flags**:
- `--format=[inline|readme|exdoc|all]` - Output format
- `--diagrams=[ascii|mermaid|both]` - Diagram type
- `--examples=N` - Number of examples to generate
- `--depth=[minimal|standard|comprehensive]` - Detail level

---

## Tips for Best Results

1. **Specify Scope**: Module path or app directory
2. **Complete Code**: Ensure code compiles before documenting
3. **Existing Docs**: Command enhances existing documentation
4. **Review**: Always review generated docs for accuracy
5. **Iterate**: Run multiple times for different components

**Good Examples**:
```bash
/doc "apps/prismatic_storage_ets"
/doc "PrismaticWeb.DashboardLive"
/doc "Prismatic.OSINT.Enrichment.Pipeline"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02


---

**Migration Information**:
- **Source**: .claude/commands/doc.md
- **Migrated**: 2025-11-13T20:33:02.087493Z
- **Tool**: Strategic Command Migrator (Wave 1)
- **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
