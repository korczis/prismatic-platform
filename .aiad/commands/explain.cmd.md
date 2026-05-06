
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

**MANDATORY FIRST ACTION** (binding for `/explain`):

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


# /explain - Command Specification

**Command**: `/explain` **Agent**: `explain-specialist` **Category**: intelligence **Priority**:
normal

## Description

Intelligent code explanation with multi-agent pattern analysis and visual diagrams

## Command Specification

`command-spec yaml command-spec: id: "explain" name: "/explain" version: "1.0.0" agent: "explain-specialist" invocation: prefix: "/" argument_hint: "[CODE-PATTERN or COMPONENT]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, WebFetch, Edit] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/explain.md" migrated_at: "2025-11-13T20:33:08.728342Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **explain-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/explain "How does the trait system work?"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🔍 /explain - Code Understanding Command

| Attribute | Value | |-----------|-------| | **Classification** | DEVELOPER EXPERIENCE | |
**Operational Authority** | Knowledge Transfer + Pattern Analysis | | **Mission Type** | Multi-Agent
Code Understanding | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** |
COMPREHENSIVE EXPLANATION |

Central command for understanding complex codebase patterns with multi-perspective analysis.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Pattern** | $1 (code pattern, component, or concept
to explain) | | **Agent Discovery** | AUTOMATIC (domain + code experts) | | **Analysis Depth** |
COMPREHENSIVE (architecture + implementation + usage) | | **Output Format** | Multi-perspective
explanation + diagrams + examples |

## Command Workflow

```
USER INPUT: /explain "trait system"
    ↓
PHASE 1: EXPERT DISCOVERY
    ├── Parse query for domain/technology
    ├── Identify relevant code files
    ├── Discover domain experts (storage, elixir, architecture)
    ├── Discover code specialists (pattern recognition, docs)
    └── Select 4-6 optimal explainers
    ↓
PHASE 2: CODE ANALYSIS
    ├── Locate relevant files (Glob + Grep)
    ├── Extract key patterns and structures
    ├── Identify related components
    ├── Map dependencies and relationships
    └── Build conceptual model
    ↓
PHASE 3: MULTI-PERSPECTIVE EXPLANATION
    ├── Architecture perspective (high-level design)
    ├── Implementation perspective (code patterns)
    ├── Usage perspective (how to use it)
    ├── Best practices perspective (dos and don'ts)
    └── Troubleshooting perspective (common issues)
    ↓
PHASE 4: SYNTHESIS & DELIVERY
    ├── Combine all perspectives
    ├── Generate visual diagrams (ASCII/Mermaid)
    ├── Create usage examples
    ├── Provide related resources
    └── Interactive Q&A option
```

## Agent Discovery Algorithm

**Expert Selection** based on query analysis:

1. **Domain Matching** (40%): - "storage" → storage-core-architect, storage-architecture-expert -
"LiveView" → phoenix-liveview-specialist, web-interface-supreme - "OSINT" →
analytics-intelligence-commander, osint specialists

2. **Technology Matching** (35%): - "Elixir" → elixir-core-specialist - "PostgreSQL" →
database-core-specialist - "Graph" → knowledge graph specialists

3. **Expertise Type** (25%): - Architecture → architects and coordinators - Implementation → code
specialists - Documentation → doc specialists + QA reviewers

**Always Included**: - 1-2 domain experts - 1 architecture specialist - 1 implementation expert - 1
doc/explanation specialist

## Usage Examples

### Example 1: Architecture Pattern

```bash
/explain "How does the trait system work?"
```

**Agent Discovery**: - `storage_core_architect` (trait system designer) - `elixir_core_specialist`
(Elixir protocols/behaviors) - `px_core_expert` (platform integration) - `qa_review_specialist`
(documentation expert)

**Output**:

```markdown
# Trait System Explanation

## 🏗️ Architecture Overview (storage-core-architect)
The trait system is inspired by Rust, implemented using Elixir behaviors...

[ASCII diagram of trait hierarchy]

## 💻 Implementation Details (elixir-core-specialist)
Traits are defined as Elixir behaviors with protocols...

```

defmodule PrismaticStorageCore.Traits.Storable do @callback get(adapter :: term(), key :: term()) ::
... # Implementation examples end

```

## 🎯 Usage Guide (px-core-expert)
To create a new storage adapter:
1. Use `use PrismaticStorageCore.Adapter`
2. Implement required traits: Storable, Identifiable
3. Add optional traits: Queryable, Streamable

## ✅ Best Practices (qa-review-specialist)
- Always implement default implementations
- Use compile-time verification
- Document trait contracts clearly

## 🔗 Related Components
- `apps/prismatic_storage_core/lib/traits/`
- `apps/prismatic_storage_ets/` (example implementation)
```

---

### Example 2: Component Understanding

```bash
/explain "LiveView navigation system"
```

**Agent Discovery**: - `phoenix_liveview_specialist` (LiveView expert) - `web_interface_supreme` (UI
architecture) - `ui_flowbite_specialist` (design system) - `ui_consistency_coordinator` (navigation
patterns)

**Output**:

```markdown
# LiveView Navigation Explanation

## 🎨 Design Pattern (web-interface-supreme)
Navigation uses Flowbite dropdowns with Phoenix.LiveView.JS...

[Flowchart of navigation flow]

## ⚡ LiveView Integration (phoenix-liveview-specialist)
Dropdowns use `phx-click` with JS commands, no JavaScript required...

```

def toggle_dropdown(id) do JS.toggle(to: "##{id}", in: {"ease-out duration-100", "opacity-0",
"opacity-100"}, out: {"ease-in duration-75", "opacity-100", "opacity-0"}) end

```

## 🎯 Usage Example (ui-flowbite-specialist)
```

<button phx-click={toggle_dropdown("dropdown-id")}> Menu </button> <div id="dropdown-id"
class="hidden"> <!-- Dropdown content --> </div>

```

## 🐛 Common Issues & Fixes (ui-consistency-coordinator)
- **Issue**: Dropdown doesn't open
  - Fix: Ensure `phx-click` attribute present
  - Fix: Verify ID matches between button and menu
```

---

### Example 3: OSINT Pipeline

```bash
/explain "OSINT enrichment pipeline"
```

**Agent Discovery**: - `analytics_intelligence_commander` (OSINT architecture) -
`intel_osint_specialist` (OSINT operations) - `elixir_core_specialist` (GenStage/Flow
implementation) - `database_core_specialist` (data storage patterns)

**Output**:

```markdown
# OSINT Enrichment Pipeline Explanation

## 🔄 Pipeline Architecture (analytics-intelligence-commander)
5-stage enrichment pipeline using GenStage/Flow...

```

Sources → Validator → Enricher → Synthesizer → Storage

```

## 🛠️ Implementation (intel-osint-specialist)
Uses Broadway for parallel enrichment with backpressure...

## 📊 Data Flow (database-core-specialist)
Checkpoint system prevents duplicate enrichment...

## 🚀 Performance (elixir-core-specialist)
Handles 27,000 sources with 4-stage parallel processing...
```

---

## Output Format

**Standard Explanation Structure**:

```markdown
# [Pattern/Component] Explanation

## 🏗️ Architecture Overview
High-level design and purpose

[Visual Diagram - ASCII or Mermaid]

## 💻 Implementation Details
Code patterns and structure

```

[Code examples with annotations]

```

## 🎯 How to Use It
Practical usage guide

Step-by-step instructions with examples

## ✅ Best Practices
Dos and don'ts from experts

## 🐛 Common Issues & Solutions
Troubleshooting guide

## 🔗 Related Components
Links to related code/docs
- [File path](relative/path)
- [Related pattern]()

## 📚 Further Reading
- Documentation links
- Related commands to explore
```

---

## Interactive Features

### Follow-Up Questions

After explanation, user can ask:

```
[Q] Ask a specific question
[D] Dive deeper into a section
[E] See more examples
[R] Related patterns/components
[X] Exit
```

**Example Flow**:

```
You: /explain "trait system"
→ [Full explanation provided]

Your next step:
  [Q] Ask question
  [D] Dive deeper
  [E] More examples
  [R] Related patterns
  [X] Exit

You: D
Which section?
  1. Architecture Overview
  2. Implementation Details
  3. Usage Guide

You: 2
→ [Detailed implementation deep-dive with more code examples]
```

---

## Agent Selection Examples

| Query | Discovered Agents | Rationale | |-------|------------------|-----------| | "storage
adapters" | storage-core-architect, elixir-core-specialist, database-core-specialist | Domain:
storage, Tech: Elixir/DB | | "LiveView hooks" | phoenix-liveview-specialist, web-interface-supreme,
frontend-dashboard-specialist | Domain: web, Tech: LiveView/JS | | "OSINT sources" |
analytics-intelligence-commander, multi-engine-osint-specialist, intel-osint-specialist | Domain:
OSINT, Type: intelligence | | "agent coordination" | supreme-coordinator, ai-coordination-expert,
px-architecture-coordinator | Domain: agents, Type: architecture |

---

## Visual Diagram Generation

**Automatically generates**:

1. **Architecture Diagrams** (ASCII art):

```
┌─────────────┐
│   Trait     │
│  Definition │
└──────┬──────┘
       │ implements
       ↓
┌─────────────┐
│   Adapter   │
│Implementation│
└─────────────┘
```

2. **Flow Diagrams** (Mermaid):

```mermaid
graph LR
    A[User Request] --> B[Parse Query]
    B --> C[Discover Experts]
    C --> D[Multi-Agent Analysis]
    D --> E[Synthesize Explanation]
    E --> F[Deliver to User]
```

3. **Component Relationships**:

```
PrismaticStorageCore (traits)
    ├── Storable ──→ ETS Adapter
    ├── Queryable ──→ Ecto Adapter
    └── Streamable ──→ All Adapters
```

---

## Performance

- **Discovery**: <500ms (agent matching + file scanning) - **Analysis**: 1-3s (code reading +
pattern extraction) - **Explanation**: 2-5s (multi-agent synthesis) - **Total**: 3-8s for
comprehensive explanation

**Optimizations**: - Caches file structure (5min TTL) - Parallelizes agent analysis - Reuses
previous explanations (10min cache)

---

## Related Commands

- `/explain` → `/doc` (generate documentation) - `/explain` → `/code` (implement what you learned) -
`/explain` → `/refactor` (improve the pattern) - `/explain` → `/test` (test your understanding)

---

## Configuration

**Customize via flags**:

```bash
/explain "pattern" --depth=deep --format=mermaid --examples=5
```

**Flags**: - `--depth=[quick|medium|deep]` - Explanation detail level -
`--format=[ascii|mermaid|both]` - Diagram format - `--examples=N` - Number of code examples -
`--interactive` - Enable Q&A mode

---

## Tips for Best Results

1. **Be Specific**: "trait composition in storage core" > "how traits work" 2. **Include Context**:
Mention the domain if ambiguous 3. **Use Follow-Ups**: [D]ive deeper for details, [E]xamples for
practice 4. **Chain Commands**: `/explain` → understand → `/code` → implement

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/explain.md - **Migrated**:
2025-11-13T20:33:08.729549Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
