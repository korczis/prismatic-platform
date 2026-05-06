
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

**MANDATORY FIRST ACTION** (binding for `/operation-order`):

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


# /operation-order - Command Specification

**Command**: `/operation-order` **Agent**: `strategic-command` **Category**: strategic-planning
**Priority**: normal

## Description

Generate detailed operation orders for special operations

## Command Specification

`command-spec yaml command-spec: id: "operation-order" name: "/operation-order" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[mission-type] [complexity-level]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "strategic-planning" priority: "normal" source: ".claude/commands/operation-order.md" migrated_at: "2025-11-13T20:11:34.880792Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 📋 Operation Order Generation - Mission Planning

| Attribute | Value | |-----------|-------| | **Classification** | SECRET | | **Operational
Authority** | Prismatic Guru + Migration Orchestration Specialist | | **Mission Type** | Operation
Planning Workflow | | **Planning Authority** | STRATEGIC COMMAND |

Generate detailed operation orders for special operations with comprehensive tactical planning.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Mission Type** | $1 | | **Complexity Level** | $2
(default: complex) | | **Planning Authority** | STRATEGIC COMMAND | | **Operation Classification** |
SECRET |

## Operation Order Generation

Generating detailed operation order for mission: **$1** with complexity: **${2:-complex}**

### OPORD Generation Process

#### Phase 1: Mission Analysis (30-60 minutes) - **Mission Scope Definition**: Clear mission
boundaries and objectives - **Enemy/Threat Analysis**: Comprehensive threat assessment and
capabilities - **Friendly Forces Assessment**: Available resources and capabilities -
**Environmental Factors**: Operational environment and constraints

#### Phase 2: Course of Action Development (60-120 minutes) - **Strategic Options Analysis**:
Multiple approach evaluation - **Risk Assessment Matrix**: Comprehensive risk evaluation -
**Resource Requirements**: Detailed resource allocation planning - **Timeline Development**:
Realistic execution scheduling

#### Phase 3: Detailed Planning (90-180 minutes) - **Tactical Execution Plan**: Step-by-step
operational procedures - **Coordination Instructions**: Inter-agent and external coordination -
**Contingency Planning**: Alternative approaches and backup plans - **Success Criteria Definition**:
Measurable success indicators

#### Phase 4: Operation Order Compilation (30-60 minutes) - **Formal OPORD Creation**: Military
standard operation order format - **Supporting Documentation**: Detailed annexes and appendices -
**Approval Workflow**: Command review and authorization - **Distribution Planning**: Secure
distribution to execution teams

### Operation Order Format


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
═══ OPERATION ORDER ═══
CLASSIFICATION: SECRET
OPERATION: [CODENAME]
DTG: [Date-Time Group]

1. SITUATION
   a. Enemy/Threat Forces: [Comprehensive threat analysis]
   b. Friendly Forces: [Available assets and capabilities]
   c. Environment: [Operational environment assessment]

2. MISSION
   [Clear, concise mission statement with objectives]

3. EXECUTION
   a. Concept of Operations: [Overall tactical approach]
   b. Tasks to Subordinate Units:
      (1) Primary Agents: [Main execution agents and responsibilities]
      (2) Supporting Agents: [Support and coordination agents]
      (3) Reserve Forces: [Backup and contingency resources]
   c. Coordinating Instructions:
      (1) Timeline: [Detailed execution schedule]
      (2) Coordination Points: [Inter-agent coordination requirements]
      (3) Reporting: [Status reporting and communication protocols]

4. SUPPORT
   a. Intelligence: [Intelligence support requirements and sources]
   b. Logistics: [Resource and equipment requirements]
   c. Technical: [Technical support and infrastructure needs]
   d. Administrative: [Administrative and documentation requirements]

5. COMMAND & CONTROL
   a. Command: [Command structure and authority levels]
   b. Signal: [Communication protocols and procedures]
   c. Succession: [Leadership succession and backup command]

═══ END OPERATION ORDER ═══
```

### Mission Type Templates

#### Intelligence Collection Operations - **Primary Focus**: Information gathering and analysis -
**Key Agents**: Intel OSINT Specialist, AI Cognitive Specialist - **Success Metrics**: Intelligence
yield, source reliability, operational security - **Risk Factors**: Detection, attribution, legal
compliance

#### System Migration Operations - **Primary Focus**: Legacy system modernization and data migration
- **Key Agents**: Migration Orchestration Specialist, Elixir Core Specialist - **Success Metrics**:
Migration success rate, data integrity, timeline adherence - **Risk Factors**: Data loss, system
downtime, business disruption

#### Performance Optimization Operations - **Primary Focus**: System performance improvement and
scalability - **Key Agents**: Backend Performance Engineer, Database Core Specialist - **Success
Metrics**: Performance gains, scalability improvements, resource efficiency - **Risk Factors**:
System instability, performance degradation, resource constraints

#### Strategic Architecture Operations - **Primary Focus**: System architecture planning and
implementation - **Key Agents**: Storage Architecture Expert, Consolidation Architect - **Success
Metrics**: Architecture quality, integration success, maintainability - **Risk Factors**: Design
flaws, integration failures, technical debt

### Complexity Level Planning

#### Standard Complexity - **Planning Duration**: 2-4 hours - **Agent Requirements**: 2-4
specialists - **Timeline**: Standard development cycles - **Risk Level**: Low to medium

#### Complex Operations - **Planning Duration**: 4-8 hours - **Agent Requirements**: 4-8 specialists
with coordination - **Timeline**: Extended development cycles with risk management - **Risk Level**:
Medium to high

#### Impossible Mission Classification - **Planning Duration**: 8+ hours with continuous adaptation
- **Agent Requirements**: All available agents with unlimited coordination - **Timeline**: Whatever
is necessary for success - **Risk Level**: Extreme with innovative approaches required

### Quality Assurance Standards

| Standard | Requirement | Verification | |----------|-------------|--------------| | **Mission
Clarity** | Unambiguous objectives and success criteria | Command review | | **Resource Adequacy** |
Sufficient resources for mission success | Resource analysis | | **Risk Mitigation** | Comprehensive
risk assessment and mitigation | Risk review | | **Coordination** | Clear coordination and
communication protocols | Coordination test | | **Contingency** | Robust backup plans and
alternative approaches | Contingency validation |

### Command Authorization

| Authority Level | Mission Types | Approval Required |
|-----------------|---------------|-------------------| | **Strategic Command** | All operation
types | Prismatic Guru approval | | **Tactical Command** | Standard and complex operations | Agent
lead approval | | **Supreme Command** | Impossible mission classification | Supreme Commander
authority |

Engaging Prismatic Guru with Migration Orchestration Specialist for comprehensive operation
planning...

---

**Migration Information**: - **Source**: .claude/commands/operation-order.md - **Migrated**:
2025-11-13T20:11:34.882033Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
