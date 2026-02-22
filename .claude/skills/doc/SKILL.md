---
name: doc
description: Auto-documentation generation from code analysis with examples, diagrams, and comprehensive API references
argument-hint: [COMPONENT or MODULE]
model: claude-sonnet-4-20250514
allowed-tools: Task, Read, Grep, Glob, Write, Edit
version: 1.0.0
category: developer-experience
classification: DOCUMENTATION & KNOWLEDGE TRANSFER
operational-authority: Multi-Agent Documentation Generation + Code Analysis
mission-type: Comprehensive Documentation Creation with Examples and Diagrams
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: API DOCS + EXAMPLES + DIAGRAMS + INTEGRATION GUIDES
requires-user-input: false
interactive: false
estimated-duration: 2-5 minutes
success-metrics: Complete API documentation, usage examples, architecture diagrams generated
quality-gates: Documentation completeness, example validity, diagram accuracy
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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
