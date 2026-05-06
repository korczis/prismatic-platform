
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

**MANDATORY FIRST ACTION** (binding for `/delta-force`):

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


# /delta-force - Command Specification

**Command**: `/delta-force` **Agent**: `strategic-command` **Category**: intelligence **Priority**:
normal

## Description

Precision OSINT operations with surgical accuracy

## Command Specification

`command-spec yaml command-spec: id: "delta-force" name: "/delta-force" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[precise-target] [surgical-operation]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/delta-force.md" migrated_at: "2025-11-13T21:04:56.007487Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🎯 Operation Delta Force - Precision Intelligence

| Attribute | Value | |-----------|-------| | **Classification** | TOP SECRET | | **Operational
Authority** | Intel OSINT Specialist + Elixir Core Specialist | | **Mission Type** | Precision
Intelligence Operations | | **Operational Security** | SURGICAL PRECISION |

Execute precision OSINT operations with surgical accuracy and zero collateral damage.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Precise Target** | $1 | | **Surgical Operation** |
$2 (default: background-check) | | **Precision Level** | SURGICAL | | **Collateral Damage** | NONE
PERMITTED |

## Delta Force Precision Execution

Initiating Delta Force precision operation against target: **$1** with surgical precision: **${2:-background-check}**

### Precision Strike Capabilities - **Executive Background Analysis**: Comprehensive leadership
profiling - **Company Financial Forensics**: Detailed financial intelligence analysis - **Legal
Entity Deep Dive**: Complex ownership structure analysis - **Regulatory Compliance Audit**:
Comprehensive compliance verification - **Risk Assessment Matrix**: Complete risk profile
development

### Surgical Operation Types

#### Executive Background Check - **Target Profile**: Individual executive or decision maker -
**Intelligence Scope**: Professional history, affiliations, decision patterns - **Precision Tools**:
Multi-source verification, cross-referencing - **Deliverable**: Comprehensive executive intelligence
profile

#### Company Financial Analysis - **Target Profile**: Corporate financial structure and performance
- **Intelligence Scope**: Financial health, ownership, transaction patterns - **Precision Tools**:
Financial forensics, regulatory filing analysis - **Deliverable**: Complete financial intelligence
assessment

#### Beneficial Ownership Investigation - **Target Profile**: Complex ownership structures and
hidden relationships - **Intelligence Scope**: Ultimate beneficial owners, control structures -
**Precision Tools**: Multi-jurisdictional analysis, relationship mapping - **Deliverable**: Complete
ownership transparency report

### Precision Execution Protocol

#### Phase 1: Target Acquisition and Verification (15-30 minutes) - Precise target identification
and verification - Intelligence requirements specification - Operational security protocol
activation - Evidence chain initialization

#### Phase 2: Surgical Intelligence Collection (30-90 minutes) - Multi-source precision intelligence
gathering - Real-time data verification and cross-referencing - Evidence quality assurance and
validation - Operational security maintenance

#### Phase 3: Precision Analysis and Synthesis (30-60 minutes) - Advanced analytical processing of
collected intelligence - Pattern recognition and correlation analysis - Risk assessment and threat
evaluation - Intelligence confidence scoring

#### Phase 4: Surgical Strike Report Generation (15-30 minutes) - Comprehensive precision
intelligence report - Court-admissible evidence compilation - Strategic recommendations development
- Mission success verification

## Quality Assurance Standards

| Standard | Requirement | |----------|-------------| | **Evidence Quality** | Court Admissible | |
**Source Verification** | Multi-Source Cross-Reference | | **Operational Security** | Zero
Attribution Risk | | **Precision Level** | Surgical Accuracy | | **Confidence Threshold** | 95%+ |

## Delta Force Success Metrics

| Metric | Target | |--------|--------| | **Precision Accuracy** | 100% | | **Collateral Damage** |
0% | | **Evidence Quality** | Court Admissible | | **Operation Speed** | Rapid Execution | |
**Security Compromise** | None |

## Integration with Universal Investigation Command

**For automated precision investigation routing, use the universal investigation command:**

```bash
# Automatic subject detection with precision protocols
/investigate target-subject comprehensive

# Specialized precision investigation (this command)
/delta-force target-subject surgical-precision

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

The `/investigate` command automatically applies precision protocols when surgical accuracy is
required, while this specialized command provides maximum precision capabilities for targeted
intelligence extraction.

**Related Commands**: - `/investigate` - Universal investigation command with precision routing -
`/ghost-recon` - Maximum stealth operations - `/email-osint` - Email intelligence with precision
options - `/osint-engines` - Multi-engine precision search

---

Engaging Intel OSINT Specialist with Elixir Core Specialist for maximum precision effectiveness...

---

**Migration Information**: - **Source**: .claude/commands/delta-force.md - **Migrated**:
2025-11-13T21:04:56.010419Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
