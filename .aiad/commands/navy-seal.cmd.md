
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

**MANDATORY FIRST ACTION** (binding for `/navy-seal`):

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


# /navy-seal - Command Specification

**Command**: `/navy-seal` **Agent**: `strategic-command` **Category**: intelligence **Priority**:
high

## Description

Deep-water OSINT operations in hostile digital environments

## Command Specification

`command-spec yaml command-spec: id: "navy-seal" name: "/navy-seal" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[deep-target] [aquatic-operation]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Grep, Glob] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "high" source: ".claude/commands/navy-seal.md" migrated_at: "2025-11-13T21:04:56.843153Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🌊 Operation Navy SEAL - Deep Environment Intelligence

| Attribute | Value | |-----------|-------| | **Classification** | TOP SECRET | | **Operational
Authority** | Intel OSINT Specialist + Backend Performance Engineer | | **Mission Type** | Deep
Environment Intelligence Operations | | **Operational Security** | SUBMARINE STEALTH |

Execute deep-water OSINT operations in hostile digital environments with advanced stealth
capabilities.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Deep Target** | $1 | | **Aquatic Operation** | $2
(default: deep-dive) | | **Environment** | HOSTILE DIGITAL WATERS | | **Breathing Apparatus** | TOR
+ VPN CHAIN |

## SEAL Team Deployment

Initiating Navy SEAL operation against deep target: **$1** with aquatic operation: **${2:-deep-dive}**

### Deep Water Capabilities

#### Dark Web Intelligence Gathering - **Environment**: Deep web and dark web networks -
**Equipment**: TOR routing, VPN chains, anonymous browsing - **Objective**: Intelligence collection
from hidden networks - **Risk Level**: HIGH - Hostile environment with active threats

#### Encrypted Communications Analysis - **Environment**: Encrypted communication channels -
**Equipment**: Signal analysis tools, pattern recognition - **Objective**: Communication pattern
analysis and metadata intelligence - **Risk Level**: EXTREME - Nation-state level operational
security required

#### Submarine Network Penetration - **Environment**: Hidden and protected network infrastructures -
**Equipment**: Advanced network reconnaissance tools - **Objective**: Covert network intelligence
gathering - **Risk Level**: CRITICAL - Advanced persistent threat environment

### Aquatic Operation Types

#### Deep Dive Intelligence - **Scope**: Comprehensive deep environment reconnaissance -
**Duration**: Extended operations (hours to days) - **Stealth Requirements**: Maximum stealth with
zero detection - **Intelligence Yield**: High-value strategic intelligence

#### Signal Intelligence (SIGINT) - **Scope**: Communication signal analysis and interception -
**Duration**: Continuous monitoring operations - **Stealth Requirements**: Passive collection only -
**Intelligence Yield**: Communication patterns and metadata

#### Covert Network Reconnaissance - **Scope**: Hidden infrastructure discovery and mapping -
**Duration**: Systematic long-term exploration - **Stealth Requirements**: Ghost-level operational
security - **Intelligence Yield**: Network topology and access points

### Underwater Navigation Protocol

#### Phase 1: Submersion and Environment Assessment (30-60 minutes) - **Deep Environment Survey**:
Threat landscape analysis - **Stealth Configuration**: Maximum operational security deployment -
**Breathing Apparatus Check**: TOR/VPN chain verification - **Underwater Navigation**: Covert route
planning

#### Phase 2: Deep Water Operations (2-8 hours) - **Target Approach**: Covert approach to
intelligence targets - **Information Collection**: Deep intelligence gathering operations - **Threat
Avoidance**: Active threat detection and avoidance - **Communication Blackout**: Radio silence for
operational security

#### Phase 3: Intelligence Extraction (30-90 minutes) - **Data Recovery**: Secure intelligence
extraction and packaging - **Evidence Preservation**: Chain of custody maintenance - **Covert
Withdrawal**: Undetected extraction from hostile environment - **Operational Cleanup**: All traces
eliminated

#### Phase 4: Surface and Debrief (30-60 minutes) - **Operational Security Verification**: Confirm
zero compromise - **Intelligence Processing**: Preliminary analysis and threat assessment -
**Mission Success Validation**: Objective achievement confirmation - **Strategic Intelligence
Briefing**: High-value intelligence delivery

### Equipment and Capabilities

| Equipment | Capability | Risk Level | |-----------|------------|------------| | **TOR Network** |
Anonymous routing and identity protection | Medium | | **VPN Chains** | Multi-layer encryption and
geographic obfuscation | Medium | | **TAILS OS** | Amnesic operating system for maximum security |
High | | **Burner Hardware** | Disposable computing resources | High | | **Signal Analysis** |
Communication pattern recognition | Extreme | | **Network Mapping** | Hidden infrastructure
discovery | Critical |

### Operational Security Protocols

| Protocol | Implementation | Threat Mitigation | |----------|----------------|-------------------|
| **Identity Protection** | Multiple anonymity layers | Prevents attribution | | **Traffic Analysis
Resistance** | Pattern randomization | Defeats traffic analysis | | **Counter-Surveillance** |
Active threat detection | Identifies hostile monitoring | | **Emergency Extraction** | Instant
disconnect capability | Rapid threat response | | **Evidence Destruction** | Secure data elimination
| Prevents compromise |

### Success Criteria

| Criterion | Standard | Verification | |-----------|----------|--------------| | **Intelligence
Collection** | High-value strategic information | Content analysis | | **Operational Security** |
Zero detection or attribution | Security audit | | **Threat Avoidance** | No hostile contact or
compromise | Threat assessment | | **Evidence Quality** | Actionable intelligence with provenance |
Quality review | | **Mission Completion** | All objectives achieved | Success metrics |

## Risk Assessment and Mitigation

| Risk Level | Threats | Mitigation | |------------|---------|------------| | **HIGH** | Law
enforcement detection | Advanced anonymity protocols | | **EXTREME** | Nation-state surveillance |
Maximum operational security | | **CRITICAL** | Hostile actor engagement | Emergency extraction
procedures |

Engaging Intel OSINT Specialist with Backend Performance Engineer for deep water operations...

---

**Migration Information**: - **Source**: .claude/commands/navy-seal.md - **Migrated**:
2025-11-13T21:04:56.844450Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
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
