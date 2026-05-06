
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

**MANDATORY FIRST ACTION** (binding for `/context-preserve`):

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


# Context Preserve Command

**Created**: 2025-11-16 (Evolution based on Wave 3 context documentation excellence) **Pattern
Source**: 60KB forensic-grade documentation enabling perfect restoration **Success Rate**: 100%
session restoration capability from Wave 3

## Command Specification

`command-spec yaml command-spec: id: "context-preserve" name: "/context-preserve" agent: "context-preservation-specialist" category: "documentation" purpose: "Real-time session context preservation with forensic integrity and complete restoration capability" description: "Advanced context management based on Wave 3 documentation innovations" capabilities: - "Real-time session state preservation" - "Forensic-grade documentation with complete audit trail" - "Auto-save triggers every 5-30 minutes during active work" - "Cross-agent coordination and context handoff" - "Complete restoration instructions for future sessions" - "Knowledge accumulation and pattern recognition" parameters: - name: "trigger" type: "string" required: false default: "auto" options: ["auto", "manual", "phase-complete", "agent-handoff", "error"] description: "Context preservation trigger type" - name: "format" type: "string" required: false default: "comprehensive" options: ["minimal", "standard", "comprehensive", "forensic"] description: "Level of detail in context preservation" - name: "interval" type: "integer" required: false default: 30 description: "Auto-save interval in minutes (5-60)" - name: "coordination" type: "boolean" required: false default: true description: "Enable cross-agent context coordination" - name: "audit-trail" type: "boolean" required: false default: true description: "Include forensic audit trail" workflow: - "Detect context preservation trigger" - "Capture current session state comprehensively" - "Document all actions with timestamps" - "Record all files modified/created" - "Capture all deliverables and decisions" - "Generate restoration instructions" - "Coordinate with other active agents" - "Save with forensic integrity sealing" success_criteria: - "100% session restoration capability" - "Forensic-grade documentation quality" - "Complete audit trail preservation" - "Cross-agent coordination successful" - "Knowledge accumulation verified" triggers: - "Session start: Load latest context" - "Every 30 minutes: Auto-save progress" - "Major milestone: Save complete phase" - "Agent handoff: Transfer context" - "Error/termination: Emergency save" - "Session end: Mandatory final save"`

## Usage Examples

```bash
# Auto-save with default settings
/context-preserve

# Manual comprehensive save
/context-preserve manual --format forensic

# Phase completion save
/context-preserve phase-complete --audit-trail true

# Agent handoff with coordination
/context-preserve agent-handoff --coordination true

# Emergency save on error
/context-preserve error --format comprehensive

# Configure auto-save interval
/context-preserve auto --interval 15

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Implementation Pattern

Based on Wave 3 documentation success (60KB forensic-grade docs):

### Real-Time Context Framework

```
Session Start → Load Context → Work Progress → Auto-Save → Agent Handoff → Final Save
      ↑             ↑             ↑            ↑            ↑            ↑
  (Latest)    (Restoration)   (30min)     (Context)    (Transfer)    (Complete)
```

### Context Content Requirements

```yaml
mandatory_content:
  mission_description: "Complete objectives and scope"
  actions_timeline: "All actions with timestamps"
  files_modified: "Every file changed with purpose"
  deliverables: "All outputs created"
  decisions_made: "Key decisions with rationale"
  verification_results: "All validation outcomes"
  next_steps: "Clear continuation instructions"
  restoration_guide: "Step-by-step restoration"
```

### Documentation Quality Levels

```yaml
formats:
  minimal: "Essential mission state only (~1KB)"
  standard: "Standard session documentation (~5KB)"
  comprehensive: "Full session context (~15KB)"
  forensic: "Forensic-grade with audit trail (~30KB+)"
```

## Context Architecture from Wave 3

### Wave 3 Documentation Excellence **Total Documentation**: 60KB across 4 session contexts - ECHO
Squad: 15KB comprehensive session - QA Squad: 18KB with test details - Performance Squad: 15KB with
benchmarks - Orchestration: 12KB executive summary

### Content Structure Pattern

```markdown
# Session Header
- Date, mission type, classification, status

## Executive Summary
- Key achievements, critical success factors

## Technical Deliverables
- Code files modified/created
- Documentation generated
- Infrastructure changes

## Issues Resolved
- Problems encountered
- Solutions implemented
- Verification completed

## Context Restoration
- How to restore this session
- Dependencies and prerequisites
- Next steps and priorities
```

### Forensic Integrity Features - **Cryptographic Sealing**: Content hash verification - **Audit
Trail**: Complete action timeline - **Cross-References**: Links to related contexts -
**Verification**: Restoration instruction validation

## Context Coordination Protocol

### Cross-Agent Context Sharing

```elixir
context_coordination = %{
  shared_state: %{
    mission_objectives: shared,
    platform_state: shared,
    quality_metrics: shared,
    deliverables: coordinated
  },
  handoff_protocol: %{
    current_agent: "source-agent-id",
    next_agent: "target-agent-id",
    context_transfer: "seamless",
    state_validation: "verified"
  },
  coordination_topics: [
    "mcp:context",
    "mcp:session-state",
    "mcp:agent-handoff"
  ]
}
```

### Multi-Instance Coordination - **Session Collision Detection**: Prevent context overwrites -
**Unique Session Identifiers**: Timestamp-based naming - **Latest Context Loading**: Automatic
detection and loading - **Parallel Session Coordination**: Cross-instance awareness

## Success Metrics from Wave 3

**Documentation Quality Evidence**: - **Volume**: 60KB comprehensive technical documentation -
**Restoration**: 100% capability for session continuation - **Accuracy**: Forensic-grade detail
enabling perfect restoration - **Coverage**: Every decision, action, file modification documented

**Restoration Success Rate**: - **Session Continuity**: 100% (proven across Wave 3) - **Context
Loading**: Automatic and seamless - **Knowledge Preservation**: Complete technical knowledge
retained - **Timeline Acceleration**: 20-30% faster startup with context

## Context Triggers

### Automatic Triggers 1. **Session Start**: Load latest `.claude/session-context/*.md` 2.
**Auto-Save**: Every 30 minutes during active work 3. **Phase Complete**: After major milestone
completion 4. **Agent Handoff**: When switching between agents 5. **Session End**: Mandatory
comprehensive final save

### Manual Triggers 6. **Emergency Save**: On error or unexpected termination 7. **Checkpoint
Save**: User-requested preservation 8. **Coordination Save**: Before multi-agent operations

## Agent Integration

**Primary Agent**: context-preservation-specialist **Support Agents**: - evidence-scribe
(documentation generation) - registry-syncer (cross-reference validation) - session-coordinator
(multi-instance coordination)

## Integration Points

### Command Integration - **Mandatory for**: ALL commands and agent operations - **Auto-triggered
by**: `/orchestrate`, `/archer-supreme`, `/evolve` - **Manual trigger**: Available for all users and
agents

### Workflow Integration - **Session Management**: Integrated into all workflows - **Multi-Agent
Operations**: Context handoff protocol - **Quality Gates**: Context preservation verification

## File System Integration

### Context Storage Structure

```
.claude/session-context/
├── 2025-11-16-wave3-orchestration-complete-session.md
├── 2025-11-16-echo-squad-zero-warning-compilation-session.md
├── 2025-11-16-qa-squad-comprehensive-testing-session.md
├── 2025-11-16-performance-squad-validation-session.md
└── LATEST_SESSION.md → symlink to most recent
```

### Naming Convention

```
YYYY-MM-DD-{agent-or-mission-name}-{unique-identifier}-session.md
```

### Content Validation - **Markdown Formatting**: Valid structure and headers -
**Cross-References**: Links to related contexts verified - **Restoration Instructions**:
Step-by-step validation - **Forensic Sealing**: Content integrity verification

## Evolution Impact

**Pattern Propagation**: Context preservation → ALL agent operations **Quality Enhancement**: 60KB
forensic documentation standard **Restoration Success**: 100% session continuity capability
**Knowledge Accumulation**: Perfect technical knowledge retention

**Cross-Domain Benefits**: - **OSINT**: Investigation context preservation - **Development**: Code
change context tracking - **Operations**: Deployment context maintenance - **ALL Agents**: Universal
context coordination

---

**Evolution Source**: Wave 3 60KB documentation excellence **Implementation Priority**: Critical
(Foundation for all operations) **Validation**: 100% restoration capability proven in Wave 3
**Innovation**: Real-time preservation + forensic integrity + cross-agent coordination

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
