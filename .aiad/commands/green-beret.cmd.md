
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

**MANDATORY FIRST ACTION** (binding for `/green-beret`):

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


# /green-beret - Command Specification

**Command**: `/green-beret` **Agent**: `strategic-command` **Category**: intelligence **Priority**:
high

## Description

Unconventional OSINT warfare and irregular intelligence operations

## Command Specification

`command-spec yaml command-spec: id: "green-beret" name: "/green-beret" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[unconventional-target] [irregular-tactics]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep, Glob, Read] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "high" source: ".claude/commands/green-beret.md" migrated_at: "2025-11-13T21:04:57.698533Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🥷 Operation Green Beret - Unconventional Intelligence Warfare

| Attribute | Value | |-----------|-------| | **Classification** | SECRET | | **Operational
Authority** | Intel OSINT Specialist + AI Cognitive Specialist + Consolidation Architect | |
**Mission Type** | Unconventional Intelligence Warfare | | **Operational Environment** | HOSTILE
TERRITORY |

Execute unconventional OSINT warfare and irregular intelligence operations using non-traditional
methods.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Unconventional Target** | $1 | | **Irregular
Tactics** | $2 (default: social-engineering) | | **Operational Environment** | HOSTILE | |
**Indigenous Support** | UTILIZE LOCAL SOURCES |

## Green Beret Special Operations

Initiating Green Beret unconventional operation against target: **$1** using irregular tactics: **${2:-social-engineering}**

### Unconventional Warfare Capabilities

#### Shadow Network Analysis - **Target Profile**: Hidden influence networks and shadow
organizations - **Tactical Approach**: Non-traditional intelligence gathering methods -
**Intelligence Scope**: Informal power structures and hidden relationships - **Operational
Challenge**: Complex, non-obvious organizational structures

#### Social Engineering Intelligence - **Target Profile**: Human intelligence through social
manipulation - **Tactical Approach**: Psychological operations and influence techniques -
**Intelligence Scope**: Human behavior patterns and social vulnerabilities - **Operational
Challenge**: Ethical boundaries and legal compliance

#### Disinformation Campaign Analysis - **Target Profile**: Propaganda networks and information
warfare operations - **Tactical Approach**: Source tracing and influence operation analysis -
**Intelligence Scope**: Information flow patterns and manipulation techniques - **Operational
Challenge**: Complex multi-layer deception operations

#### Influence Operation Attribution - **Target Profile**: State and non-state influence campaigns -
**Tactical Approach**: Attribution analysis through behavioral patterns - **Intelligence Scope**:
Operational signatures and campaign coordination - **Operational Challenge**: Advanced tradecraft
and operational security

### Irregular Tactics Arsenal

#### Guerrilla Intelligence Gathering - **Approach**: Hit-and-run information collection -
**Method**: Rapid collection with immediate withdrawal - **Advantage**: Minimal exposure and
detection risk - **Application**: High-risk target environments

#### Insurgent Source Development - **Approach**: Indigenous asset recruitment and management -
**Method**: Local source network development - **Advantage**: Cultural knowledge and insider access
- **Application**: Closed or culturally specific environments

#### Psychological Operations (PSYOPS) - **Approach**: Psychological influence for intelligence
collection - **Method**: Behavioral manipulation and social engineering - **Advantage**: Access to
protected or sensitive information - **Application**: Human intelligence requirements

#### Counter-Intelligence Operations - **Approach**: Defensive intelligence and threat
neutralization - **Method**: Hostile intelligence detection and disruption - **Advantage**:
Protection of friendly operations - **Application**: Hostile counter-intelligence environments

### Special Operations Planning

#### Phase 1: Unconventional Assessment (1-2 weeks) - **Indigenous Environment Analysis**: Local
conditions and cultural factors - **Unconventional Threat Assessment**: Non-traditional security
challenges - **Irregular Opportunity Identification**: Unique access and collection opportunities -
**Special Operations Planning**: Custom tactical approach development

#### Phase 2: Irregular Force Preparation (2-4 weeks) - **Local Source Development**: Indigenous
asset recruitment - **Unconventional Training**: Specialized skill development - **Equipment
Adaptation**: Non-standard tool and technique deployment - **Cultural Integration**: Local
environment adaptation

#### Phase 3: Guerrilla Operations Execution (Variable duration) - **Hit-and-Run Intelligence
Collection**: Rapid collection operations - **Sustained Irregular Warfare**: Long-term
unconventional operations - **Psychological Operations**: Influence and manipulation campaigns -
**Counter-Intelligence Activities**: Hostile threat neutralization

#### Phase 4: Indigenous Capability Transfer (1-2 months) - **Local Capacity Building**: Indigenous
intelligence capability development - **Knowledge Transfer**: Specialized skill and technique
transfer - **Sustainable Operations**: Long-term operational capability establishment - **Graceful
Withdrawal**: Operational handover and departure

### Unconventional Success Metrics

| Metric | Standard | Measurement | |--------|----------|-------------| | **Indigenous Integration**
| Full cultural adaptation | Local acceptance and trust | | **Irregular Operations** | Sustained
unconventional capability | Long-term operational success | | **Psychological Influence** | Target
behavior modification | Documented behavioral changes | | **Counter-Intelligence** | Hostile threat
neutralization | Threat reduction measurement | | **Capability Transfer** | Independent indigenous
operations | Local operational sustainability |

### Ethical and Legal Framework

| Consideration | Requirement | Compliance | |---------------|-------------|------------| | **Legal
Boundaries** | All operations within legal limits | Legal compliance verification | | **Ethical
Guidelines** | Strict ethical standards | Ethics review and approval | | **Cultural Sensitivity** |
Respect for local customs | Cultural competency training | | **Source Protection** | Asset safety
and security | Source security protocols | | **Operational Ethics** | Professional conduct standards
| Continuous ethics monitoring |

### Risk Management Matrix

| Risk Category | Level | Mitigation Strategy | |---------------|-------|-------------------| |
**Legal Risk** | HIGH | Comprehensive legal review | | **Ethical Risk** | HIGH | Ethics committee
oversight | | **Operational Risk** | EXTREME | Advanced security protocols | | **Cultural Risk** |
MEDIUM | Cultural advisors and training | | **Political Risk** | HIGH | Political sensitivity
analysis |

### Special Forces Integration

#### A-Team Formation - **Team Leader**: Consolidation Architect (Strategic coordination) -
**Intelligence Specialist**: Intel OSINT Specialist (Primary intelligence) - **Psychological
Operations**: AI Cognitive Specialist (Behavioral analysis) - **Communications**: AI Coordination
Expert (Multi-agent coordination) - **Cultural Advisor**: Local expertise integration - **Security
Specialist**: Operational security and protection

#### Multi-Agent Coordination - **Primary Agent**: Intel OSINT Specialist for core intelligence
operations - **Supporting Agent**: AI Cognitive Specialist for psychological analysis -
**Coordinating Agent**: Consolidation Architect for strategic integration

Engaging Green Beret A-Team for unconventional intelligence warfare operations...

---

**Migration Information**: - **Source**: .claude/commands/green-beret.md - **Migrated**:
2025-11-13T21:04:57.699845Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
