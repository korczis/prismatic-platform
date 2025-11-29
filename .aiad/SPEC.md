# AIAD Technical Specification

**Version**: 1.1.0
**Status**: Production Ready (Living Evolution Methodology)
**Last Updated**: 2025-11-29
**Cosmic Cascade Achievement**: 9.4x efficiency, 762 violations eliminated, zero regressions

---

## Abstract

AIAD (AI-Assisted Development) is a **vendor-neutral, polyglot standard** for defining AI agent behaviors, commands, and workflows in a machine-readable format. It provides a **manifest-driven architecture** that enables automatic integration with AI coding assistants (Claude Code, Zed, Aide, etc.) through **non-intrusive adapter exports**.

---

## Table of Contents

1. [Introduction](#introduction)
2. [Architecture](#architecture)
3. [Manifest Specification](#manifest-specification)
4. [Agent Specification](#agent-specification)
5. [Command Specification](#command-specification)
6. [Pipeline Specification](#pipeline-specification)
7. [Adapter System](#adapter-system)
8. [Bootstrap Protocol](#bootstrap-protocol)
9. [Policies](#policies)
10. [Telemetry](#telemetry)
11. [Versioning](#versioning)
12. [Security](#security)

---

## 1. Introduction

### 1.1 Motivation

Modern AI coding assistants lack a **standardized format** for defining:
- Agent behaviors and capabilities
- Slash commands and parameters
- Multi-step workflows
- Quality policies and constraints

Each tool (Claude Code, Zed, Aide, etc.) uses **proprietary formats**, leading to:
- **Vendor lock-in**
- **Duplicate definitions**
- **No cross-tool portability**

AIAD solves this with a **single source of truth** that adapts to any AI tool.

### 1.2 Design Goals

1. **Vendor Neutrality** - Works with any AI assistant
2. **Non-Intrusive** - No modification of host tool configs
3. **Deterministic** - Reproducible builds
4. **Human & Machine Readable** - Markdown with embedded specs
5. **Extensible** - Add new agent types without breaking changes
6. **📈 Progressive Quality Enforcement** - Mandatory quality debt elimination (v1.0.1)
7. **🔒 Regression Prevention** - Comprehensive test coverage for all fixes (v1.0.1)
8. **🚀 Living Evolution** - Session learning integration and propagation (NEW - v1.1.0)
9. **⚡ Parallel Coordination** - 4-squad deployment for 4x throughput (NEW - v1.1.0)
10. **📊 QDP Measurement** - Unified Quality Debt Points tracking (NEW - v1.1.0)

### 1.3 Key Concepts

- **Manifest** - Project configuration (`manifest.toml`)
- **Agent** - AI behavior specification (`.agent.md`)
- **Command** - Slash command definition (`.cmd.md`)
- **Pipeline** - Multi-step workflow (`.pipe.md`)
- **Adapter** - Integration bridge to host tools
- **Registry** - Index of agents/commands/pipelines (`registry.jsonl`)

---

## 2. Architecture

### 2.1 Directory Structure

```
.aiad/
├── manifest.toml            # Main configuration
├── schemas/                 # JSON Schema definitions
│   ├── manifest.schema.json
│   ├── agent-spec.schema.json
│   ├── command-spec.schema.json
│   └── pipeline-spec.schema.json
├── agents/                  # Agent specifications
│   ├── *.agent.md
│   └── registry.jsonl       # Auto-generated index
├── commands/                # Command specifications
│   ├── *.cmd.md
│   └── registry.jsonl
├── pipelines/               # Pipeline specifications
│   ├── *.pipe.md
│   └── registry.jsonl
├── policies/                # Policy declarations
│   ├── quality.md
│   └── security.md
├── adapters/                # Adapter configurations
│   ├── claude.yaml
│   ├── zed.yaml
│   └── aide.yaml
└── bootstrap/               # Startup specifications
    ├── hooks.md
    └── checks.md
```

### 2.2 Data Flow

```
┌─────────────┐
│ manifest.   │
│ toml        │
└──────┬──────┘
       │
       ├─────► Loader ──────► Runtime Context
       │                            │
┌──────┴───────┐                    │
│ agents/      │                    │
│ commands/    ├─► Indexer ─────────┤
│ pipelines/   │                    │
└──────────────┘                    │
                                    │
┌──────────────┐                    │
│ adapters/    │                    │
│ *.yaml       ├─► Exporter ◄───────┘
└──────┬───────┘
       │
       ├─► .claude/aiad-index.json
       ├─► .zed/aiad-index.json
       └─► .aide/aiad-index.json
```

### 2.3 Component Responsibilities

| Component | Responsibility |
|-----------|----------------|
| **Manifest** | Project config, autoload settings |
| **Indexer** | Parse .md files, build registries |
| **Loader** | Validate manifest, load registries |
| **Bootstrap** | Startup sequence, preflight checks |
| **Exporter** | Generate adapter sidecar files |
| **Registry** | JSONL index for fast lookup |

---

## 3. Manifest Specification

### 3.1 File Format

**Filename**: `manifest.toml`
**Format**: TOML
**Schema**: `schemas/manifest.schema.json`

### 3.2 Required Fields

```toml
[project]
name = "Project Name"

version = "1.0.0"  # Semantic Versioning

[kernel.min_requirements]
# Optional: llm, mcp, capabilities

[autoload]
enabled = true

write_back = false
```

### 3.3 Optional Fields

```toml
[project]
description = "Project description"
repository = "https://github.com/user/repo"

[kernel.min_requirements]
llm = "claude-3.5-sonnet"
mcp = "1.0.0"
capabilities = ["elixir", "phoenix"]

[autoload]
priority = ["aiad", "claude", "agents"]

[adapters]
enabled = ["claude", "zed", "aide"]

[policies]
quality = "policies/quality.md"
security = "policies/security.md"
allow_bidirectional = false

[telemetry]
endpoints = ["stdout", "http://telemetry.example.com"]
```

### 3.4 Validation Rules

- `version` MUST match semver 2.0.0 pattern
- `project.name` MUST be non-empty
- `autoload.enabled` MUST be boolean
- `adapters.enabled` MUST be array of `["claude", "zed", "aide"]`
- `write_back` MUST be boolean

---

## 4. Agent Specification

### 4.1 File Format

**Filename**: `*.agent.md`
**Location**: `.aiad/agents/`
**Schema**: `schemas/agent-spec.schema.json`

### 4.2 Structure

```markdown
# Agent Name

Human-readable description.

## Machine-Readable Specification

\`\`\`agent-spec yaml
id: "agent-id.v1"
version: "1.0.0"
roles: ["role1", "role2"]
entrypoint: "pipelines/example.pipe.md#main"
inputs: ["input/**/*.md"]
outputs: ["output/**/*.md"]
policies: ["policies/quality.md"]
capabilities: ["capability1"]
metadata:
  author: "Author Name"
  tags: ["tag1", "tag2"]
\`\`\`

## Usage

Documentation and examples.
```

### 4.3 Field Definitions

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `id` | string | ✅ | Unique identifier (pattern: `[a-z0-9-]+\.[a-z0-9]+`) |
| `version` | string | ✅ | Semantic version |
| `roles` | array | ✅ | Agent roles (min 1) |
| `entrypoint` | string | ❌ | Pipeline entrypoint |
| `inputs` | array | ❌ | Input file patterns |
| `outputs` | array | ❌ | Output file patterns |
| `policies` | array | ❌ | Policy files to enforce |
| `capabilities` | array | ❌ | Required capabilities |
| `metadata` | object | ❌ | Additional metadata |

### 4.4 ID Naming Convention

Format: `{name}.{version-tag}`

Examples:
- `estimator.v1`
- `planner.v2`
- `analyzer.beta`

Rules:
- Lowercase alphanumeric + hyphens
- Version tag separated by dot
- Must be globally unique within project

---

## 5. Command Specification

### 5.1 File Format

**Filename**: `*.cmd.md`
**Location**: `.aiad/commands/`
**Schema**: `schemas/command-spec.schema.json`

### 5.2 Structure

```markdown
# /command-name

Description.

\`\`\`command-spec yaml
id: "command-name"
version: "1.0.0"
name: "/command-name"
description: "Short description"
usage: "/command-name [options]"
parameters:
  - name: "param1"
    type: "string"
    required: true
    description: "Parameter description"
    default: "value"
agent: "agent-id.v1"
pipeline: "pipelines/example.pipe.md"
policies: ["policies/quality.md"]
\`\`\`
```

### 5.3 Parameter Types

| Type | Description | Example |
|------|-------------|---------|
| `string` | Text value | `"hello"` |
| `integer` | Whole number | `42` |
| `boolean` | True/false | `true` |
| `array` | List of values | `["a", "b"]` |
| `object` | Key-value map | `{"key": "value"}` |

---

## 6. Pipeline Specification

### 6.1 File Format

**Filename**: `*.pipe.md`
**Location**: `.aiad/pipelines/`
**Schema**: `schemas/pipeline-spec.schema.json`

### 6.2 Structure

```markdown
# Pipeline Name

\`\`\`pipeline-spec yaml
id: "pipeline-id"
version: "1.0.0"
name: "Pipeline Name"
description: "Description"
steps:
  - id: "step1"
    action: "Action description"
    agent: "agent-id.v1"
    inputs: ["input/**/*.md"]
    outputs: ["output/**/*.md"]
  - id: "step2"
    action: "Next action"
    condition: "step1.success"
policies: ["policies/quality.md"]
\`\`\`
```

### 6.3 Step Conditions

| Condition | Meaning |
|-----------|---------|
| `step1.success` | Previous step succeeded |
| `step1.failure` | Previous step failed |
| `step1.skipped` | Previous step skipped |
| `always` | Run unconditionally |

---

## 7. Adapter System

### 7.1 Purpose

Adapters generate **sidecar index files** for host tools **without modifying** their native configs.

### 7.2 Adapter Configuration

**File**: `.aiad/adapters/{tool}.yaml`

```yaml
export:
  file: ".{tool}/aiad-index.json"
  include:
    - agents
    - commands
    - pipelines
  format: "json"

runtime:
  debrief: true
  activation_list: true
  auto_integrate: true
```

### 7.3 Export Format

**File**: `.claude/aiad-index.json` (example)

```json
{
  "version": "1.0.0",
  "timestamp": "2025-11-11T12:00:00Z",
  "agents": [
    {
      "id": "estimator.v1",
      "version": "1.0.0",
      "roles": ["estimation"],
      "source": ".aiad/agents/estimator.agent.md"
    }
  ],
  "commands": [
    {
      "id": "estimate",
      "name": "/estimate",
      "agent": "estimator.v1"
    }
  ],
  "pipelines": [
    {
      "id": "estimation",
      "steps": 7
    }
  ]
}
```

---

## 8. Bootstrap Protocol

### 8.1 Startup Sequence

1. **Preflight Checks** - Verify manifest, version, schemas
2. **Index Build** - Parse .md files, extract specs
3. **Merge Plan** - Apply autoload.priority
4. **Debrief Generation** - Create startup report
5. **Telemetry Emit** - Send bootstrap events

### 8.2 Preflight Checks

- Manifest exists and is valid TOML
- Version is compatible (≥ 0.1.0)
- Schemas are valid JSON
- Required files present

### 8.3 Index Build

- Scan `.aiad/{agents,commands,pipelines}/*.md`
- Extract machine-readable code blocks
- Validate against schemas
- Build `registry.jsonl` with stable sorting

### 8.4 Debrief Format

```json
{
  "timestamp": "2025-11-11T12:00:00Z",
  "project": "Prismatic Platform",
  "version": "1.0.0",
  "loaded": {
    "agents": 2,
    "commands": 2,
    "pipelines": 1
  },
  "warnings": [],
  "errors": []
}
```

---

## 9. Quality Enforcement Framework (NEW - v1.0.1)

### 9.1 Progressive Quality Debt Elimination

**MANDATORY requirement for ALL AIAD operations**

#### 9.1.1 Quality Debt Points (QDP) System

```
Total QDP = TODO Points + Static Analysis Points

TODO Points:
- TODO without ticket: 2 QDP
- TODO with ticket: 1 QDP

Static Analysis Points:
- Critical violation: 2 QDP
- Standard violation: 1.5 QDP
- Minor violation: 1 QDP
```

#### 9.1.2 Adaptive Scaling Requirements

Every AIAD agent operation MUST eliminate quality debt based on total QDP:

| Total QDP | Required Elimination | Phase |
|-----------|---------------------|-------|
| **>500** | **30 QDP minimum** | Crisis |
| **300-500** | **20 QDP minimum** | Aggressive |
| **150-300** | **15 QDP minimum** | Accelerated |
| **75-150** | **10 QDP minimum** | Standard |
| **<75** | **ALL remaining** | Final Push |

#### 9.1.3 Verification Protocol

**MANDATORY verification before task completion**:

1. ✅ Scan codebase for TODOs
2. ✅ Run static analysis tools
3. ✅ Calculate total QDP
4. ✅ Apply scaling quota
5. ✅ Eliminate required items
6. ✅ Verify quality gates pass
7. ✅ Document elimination

### 9.2 Regression Test Enforcement

**MANDATORY for ALL bug fixes and error corrections**

#### 9.2.1 Test-First Requirements

Before fixing any issue:
1. ✅ Create failing test reproducing the issue
2. ✅ Implement comprehensive test coverage
3. ✅ Include edge cases and boundary conditions
4. ✅ Verify test fails before fix
5. ✅ Implement fix
6. ✅ Verify test passes after fix
7. ✅ Add to CI/CD pipeline

#### 9.2.2 Coverage Requirements

- **Bug fixes**: 100% test coverage of affected code paths
- **New features**: ≥85% test coverage
- **Refactoring**: Maintain existing coverage
- **Quality debt elimination**: Test completed functionality

### 9.3 Enforcement Integration

#### 9.3.1 Agent Specification Enforcement

Agents MUST reference quality policies:

```yaml
policies: ["policies/quality.md", "policies/security.md"]
```

#### 9.3.2 Command Enforcement

Commands MUST include quality checks:

```yaml
policies: ["policies/quality.md"]
quality_gates: ["progressive_elimination", "regression_tests"]
```

#### 9.3.3 Pipeline Enforcement

Pipelines MUST include quality steps:

```yaml
steps:
  - id: "quality_scan"
    action: "Scan for quality debt"
    agent: "quality-scanner.v1"
  - id: "implement_fixes"
    action: "Implement required fixes"
    condition: "quality_scan.debt_found"
  - id: "verify_quality"
    action: "Verify quality gates"
    agent: "quality-verifier.v1"
```

---

## 10. Policies

### 10.1 Purpose

Policies are **declarative specifications** of quality, security, and compliance requirements.

### 10.2 Location

`.aiad/policies/*.md`

### 10.3 Format

```markdown
# Policy Name

Description of policy.

## Rules

1. Rule 1
2. Rule 2

## Enforcement

How this policy is enforced.
```

### 10.4 Built-in Policies

- `quality.md` - Code quality standards with progressive elimination
- `security.md` - Security requirements
- `epistemic-validation.md` - Data validation and integrity

---

## 11. Telemetry

### 11.1 Events

| Event | Description |
|-------|-------------|
| `[:aiad, :bootstrap, :started]` | Bootstrap began |
| `[:aiad, :index, :built]` | Registry built |
| `[:aiad, :bootstrap, :completed]` | Bootstrap finished |
| `[:aiad, :adapter, :exported]` | Adapter index exported |

### 10.2 Event Format

```json
{
  "event": "aiad.bootstrap.completed",
  "timestamp": "2025-11-11T12:00:00Z",
  "duration_ms": 150,
  "metadata": {
    "agents": 2,
    "commands": 2
  }
}
```

---

## 11. Versioning

### 11.1 Semantic Versioning

All versions use **semver 2.0.0**:

```
MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]
```

### 11.2 Version Compatibility

| Change Type | Version Bump |
|-------------|--------------|
| Breaking change to manifest | MAJOR |
| New optional field | MINOR |
| Bug fix | PATCH |

---

## 12. Security

### 12.1 Read-Only by Default

All AIAD operations are **read-only** unless `write_back = true` in manifest.

### 12.2 No Code Execution

AIAD does **not execute code** from specifications. It only:
- Parses metadata
- Validates schemas
- Generates indexes

### 12.3 Path Restrictions

- All paths must be **within project directory**
- No absolute paths allowed
- No symlinks outside project

---

## Appendix A: Schema Reference

See `schemas/*.schema.json` for complete JSON Schema definitions.

## Appendix B: Examples

See `.aiad/examples/` for reference implementations.

---

---

## 13. Living Evolution Methodology (NEW - v1.1.0)

### 13.1 Overview

The Living Evolution Methodology is a **proven approach achieving 9.4x efficiency** through systematic automation, parallel coordination, and session learning propagation. This methodology was validated during the COSMIC CASCADE session.

### 13.2 Core Principles

```yaml
living_evolution_principles:
  1_continuous_learning:
    description: "Every session captures learnings for future sessions"
    implementation:
      - Document patterns discovered
      - Measure efficiency metrics
      - Capture automation opportunities
      - Update pattern libraries

  2_exponential_efficiency:
    description: "Systematic automation creates compound improvements"
    target: ">5x efficiency vs baseline"
    achieved: "9.4x efficiency"

  3_parallel_coordination:
    description: "4-squad deployment for 4x throughput"
    squads: ["ALPHA", "BRAVO", "CHARLIE", "DELTA"]

  4_session_propagation:
    description: "Learnings propagate to AIAD ecosystem"
    artifacts: ["agents", "commands", "patterns", "quality"]
```

### 13.3 Parallel Squad Framework

```yaml
squad_definitions:
  alpha_squad:
    focus: "Primary domain execution"
    capabilities: ["Automated transformations", "Batch processing"]
    pattern_types: ["Fully automatable patterns"]

  bravo_squad:
    focus: "Quality certification"
    capabilities: ["Compilation validation", "Test execution", "Regression detection"]
    timing: "Continuous after each ALPHA batch"

  charlie_squad:
    focus: "Complex transformations"
    capabilities: ["Context-aware fixes", "Manual review", "Edge cases"]
    pattern_types: ["Semi-automatable and manual patterns"]

  delta_squad:
    focus: "Performance monitoring"
    capabilities: ["QDP tracking", "Efficiency metrics", "Strategic intelligence"]
    reporting: "Real-time progress"
```

### 13.4 QDP Framework

```yaml
qpd_calculation:
  weights:
    unsafe_map_access: 2
    todo_without_ticket: 2
    todo_with_ticket: 1
    credo_warning: 2
    credo_refactoring: 1.5
    credo_readability: 1
    compilation_warning: 2
    process_sleep: 2

adaptive_scaling:
  crisis: "QDP > 500 -> 30 QDP/session"
  aggressive: "300-500 QDP -> 20 QDP/session"
  accelerated: "150-300 QDP -> 15 QDP/session"
  standard: "75-150 QDP -> 10 QDP/session"
  final_push: "QDP < 75 -> ALL remaining"
```

### 13.5 Session Learning Integration

```yaml
session_learning_workflow:
  phase_1_capture:
    - Document patterns discovered
    - Calculate efficiency metrics
    - Identify automation opportunities
    - Note edge cases

  phase_2_analyze:
    - Compare actual vs projected
    - Calculate efficiency multiplier
    - Classify pattern applicability
    - Assess replication potential

  phase_3_propagate:
    - Update agent specifications
    - Enhance command definitions
    - Add to pattern library
    - Evolve quality policies

  phase_4_validate:
    - Verify agent updates
    - Test command enhancements
    - Confirm pattern applicability
    - Archive session context
```

### 13.6 Efficiency Metrics

```yaml
efficiency_tracking:
  qpd_per_hour:
    target: ">100"
    excellent: ">200"
    legendary: ">300"

  efficiency_multiplier:
    target: ">2x"
    excellent: ">5x"
    legendary: ">9x"

  automation_rate:
    target: ">40%"
    excellent: ">60%"
    legendary: ">80%"

  regression_rate:
    target: "0%"
    maximum: "<1%"
```

### 13.7 Pattern Library Structure

```
.aiad/patterns/
├── unsafe-map-access-transformations.md  # 6 patterns, 48% automation
├── map-access-safety.md                  # Decision tree for transformations
├── cascade-patterns.md                   # Compound improvement patterns
└── session-learning-template.md          # Session capture template
```

### 13.8 Coordination Protocol Structure

```
.aiad/coordination/
├── parallel-squad-deployment.md   # 4-squad coordination protocol
├── checkpoint-protocol.md         # Batch synchronization
└── rollback-strategy.md          # Recovery procedures
```

### 13.9 Quality Enforcement Structure

```
.aiad/quality/
├── qpd-enforcement.md      # QDP calculation and adaptive scaling
├── verification-gates.md   # Quality gate definitions
└── reporting-template.md   # Elimination report format
```

### 13.10 Command Integration

```bash
# Full cosmic cascade evolution
/evolve --methodology cosmic-cascade --parallel-squads --efficiency-target 9.4

# Living evolution with session learning
/evolve --mode full --session-learning --qpd-tracking

# Analyze QDP status
/evolve --mode analyze --qpd-tracking --scope credo
```

### 13.11 Proven Results

| Metric | Achievement |
|--------|-------------|
| Violations Eliminated | 762 (53.4% reduction) |
| QDP Reduced | 1,524 points |
| Efficiency Multiplier | 9.4x vs baseline |
| QDP/Hour | 381 |
| Automation Rate | 48% |
| Regressions | 0 |

---

**End of Specification**

*Version: 1.1.0*
*Status: Production Ready (Living Evolution Methodology)*
*Last Updated: 2025-11-29*
