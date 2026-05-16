
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 4
  max_agents: 8
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/seadf`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (4) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 4 and 8 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# SEADF Command - Self-Evolving Autonomous Development Framework

**Command**: `/seadf` **Classification**: STRATEGIC COMMAND - Autonomous Development Framework
Control **Authority**: ARCHER SUPREME **Agent**: `seadf-ecosystem-commander`

```yaml
command-spec:
  name: "/seadf"
  version: "1.0.0"
  description: "Complete control and monitoring interface for Self-Evolving Autonomous Development Framework"

  arguments:
    action:
      type: "string"
      required: true
      description: "SEADF operation to perform"
      options:
        - "status"     # Framework operational status
        - "start"      # Start autonomous operations
        - "stop"       # Stop autonomous operations
        - "evolve"     # Execute evolution cycle
        - "heal"       # Trigger self-healing cycle
        - "sync"       # Force knowledge synchronization
        - "report"     # Generate comprehensive report
        - "integrate"  # Execute ecosystem integration
        - "optimize"   # Performance optimization cycle
        - "validate"   # Comprehensive validation cycle

    scope:
      type: "string"
      required: false
      description: "Operation scope limitation"
      options:
        - "scanner"           # Scanner subsystem only
        - "pipeline"          # Pipeline subsystem only
        - "quality_guardian"  # Quality Guardian subsystem only
        - "knowledge_sync"    # Knowledge Sync subsystem only
        - "cross_domain"      # Cross-Domain Innovator only
        - "reporter"          # Autonomous Reporter only
        - "ecosystem"         # Full ecosystem (default)

    priority:
      type: "string"
      required: false
      description: "Operation priority level"
      default: "normal"
      options:
        - "critical"  # Emergency intervention
        - "high"      # Urgent operation
        - "normal"    # Standard operation
        - "low"       # Background operation

    options:
      type: "array"
      required: false
      description: "Additional operation options"
      items:
        - "--force"           # Override safety checks
        - "--dry-run"         # Preview without execution
        - "--verbose"         # Detailed output
        - "--auto-approve"    # Skip confirmation prompts
        - "--background"      # Run as background process
        - "--monitor"         # Continuous monitoring mode

  examples:
    basic_status:
      command: "/seadf status"
      description: "Display current SEADF framework operational status"

    ecosystem_evolution:
      command: "/seadf evolve ecosystem --verbose"
      description: "Execute full ecosystem evolution with detailed output"

    quality_healing:
      command: "/seadf heal quality_guardian --priority critical"
      description: "Emergency quality healing intervention"

    knowledge_sync:
      command: "/seadf sync --scope knowledge_sync --auto-approve"
      description: "Force knowledge synchronization without prompts"

    comprehensive_report:
      command: "/seadf report --scope ecosystem --background"
      description: "Generate comprehensive ecosystem report in background"

    integration_check:
      command: "/seadf integrate --dry-run --verbose"
      description: "Preview ecosystem integration changes"

  agent_coordination:
    primary_agent: "seadf-ecosystem-commander"

    supporting_agents:
      quality_operations:
        - "quality-enforcement-commander"
        - "qa-review-specialist"
        - "code-review-automation-agent"

      infrastructure_operations:
        - "deployment-commander"
        - "backend-performance-engineer"
        - "storage-architecture-expert"

      intelligence_operations:
        - "analytics-intelligence-commander"
        - "intelligence-fusion-coordinator"
        - "ai-coordination-expert"

      ecosystem_coordination:
        - "cross-domain-integration-orchestrator"
        - "consolidation-architect-v2"
        - "prismatic-supreme-commander"

  workflow_integration:
    triggers:
      - "Quality score degradation below 95/100"
      - "Compilation warnings detected"
      - "Test failures in CI/CD pipeline"
      - "Performance degradation >10%"
      - "Manual intervention request"

    automations:
      - "Daily evolution cycle execution"
      - "Hourly quality validation"
      - "Real-time knowledge synchronization"
      - "Continuous opportunity scanning"
      - "Automatic report generation"

  safety_mechanisms:
    validation_required:
      - "Framework configuration changes"
      - "Multi-subsystem operations"
      - "Critical priority operations"
      - "Production environment changes"

    rollback_triggers:
      - "Quality score drop >5 points"
      - "Compilation failures introduced"
      - "Test coverage reduction >5%"
      - "Performance regression >15%"

    circuit_breakers:
      - "3 consecutive operation failures"
      - "Resource utilization >90%"
      - "Error rate >5% in 10-minute window"
      - "Response time degradation >100%"

  output_formats:
    status:
      - "Framework health dashboard"
      - "Subsystem operational status"
      - "Recent activity summary"
      - "Performance metrics"

    reports:
      - "Executive summary (markdown)"
      - "Technical details (json)"
      - "Performance analytics (csv)"
      - "Historical trends (charts)"

    logs:
      - "Operation audit trail"
      - "Error and warning logs"
      - "Performance metrics"
      - "Integration status"

  success_criteria:
    reliability: ">99% successful command execution"
    performance: "<2 seconds average response time"
    accuracy: ">98% correct status reporting"
    automation: ">90% operations completed autonomously"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Command Usage Patterns

### Daily Operations

```bash
# Morning health check
/seadf status --verbose

# Execute daily evolution cycle
/seadf evolve ecosystem --auto-approve

# Generate morning report
/seadf report --scope ecosystem
```

### Quality Assurance

```bash
# Emergency quality intervention
/seadf heal quality_guardian --priority critical --force

# Validate framework integrity
/seadf validate --scope ecosystem --verbose

# Optimize performance
/seadf optimize --priority high
```

### Development Workflow

```bash
# Pre-deployment validation
/seadf validate --dry-run --verbose

# Sync documentation before commit
/seadf sync --scope knowledge_sync

# Background evolution during development
/seadf evolve --background --monitor
```

### Monitoring and Maintenance

```bash
# Continuous monitoring mode
/seadf status --monitor --background

# Weekly comprehensive report
/seadf report --scope ecosystem --verbose

# Integration health check
/seadf integrate --dry-run
```

## Integration with Platform Tools

- **Mix Tasks**: Integrates with `mix quality.gates`, `mix test`, `mix compile`
- **CI/CD Pipeline**: Provides hooks for automated validation and deployment
- **MCP Protocol**: Coordinates via MCP blackboard for distributed operations
- **AIAD Ecosystem**: Seamless integration with 257+ platform agents
- **Quality System**: Direct integration with CASCADE methodology and quality gates

## Error Handling and Recovery

The `/seadf` command includes comprehensive error handling:

1. **Graceful Degradation**: Operations continue with reduced functionality if subsystems fail
1. **Automatic Rollback**: Failed operations trigger automatic state restoration
1. **Circuit Breakers**: Repeated failures activate safety mechanisms
1. **Human Escalation**: Critical issues automatically escalate to human operators
1. **Audit Trail**: Complete logging of all operations for debugging and compliance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
