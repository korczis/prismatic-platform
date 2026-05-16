---
name: orchestrate
description: Multi-agent orchestration command for complex cross-domain workflows and system integration
argument-hint: [COMPLEX WORKFLOW or MISSION]
allowed-tools: Agent, Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
model: claude-haiku-4-5-20251001
---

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

**MANDATORY FIRST ACTION** (binding for `/orchestrate`):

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


# 🎯 /orchestrate - Multi-Agent Orchestration Command

| Attribute | Value |
|-----------|-------|
| **Classification** | STRATEGIC OPERATIONAL |
| **Operational Authority** | Supreme Command + Unified Coordination |
| **Mission Type** | Complex Multi-Domain Orchestration |
| **Auto-Routing** | HIERARCHICAL AGENT COORDINATION |
| **Execution Model** | STRATEGIC-TACTICAL UNIFIED COMMAND |
| **Quality Guarantee** | 100/100 ABSOLUTE PERFECTION PRESERVATION |
| **SEADF Integration** | Autonomous Development + 5-Level Healing |

Central command for complex multi-domain operations requiring coordinated agent teams and cross-functional integration.

**🏆 ABSOLUTE PERFECTION GUARANTEE**: All orchestrated operations maintain the platform's **LEGENDARY 100/100 quality score** through integrated SEADF autonomous development framework and CASCADE quality preservation patterns.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Workflow Description** | $1 (complex mission or system integration) |
| **Agent Discovery** | HIERARCHICAL (Supreme → Strategic → Tactical) |
| **Agent Pool** | 268 SPECIALIZED AGENTS (100% AIAD-compatible) |
| **Coordination Model** | UNIFIED COMMAND + SEADF INTEGRATION |
| **Execution Tracking** | REAL-TIME MISSION DASHBOARD |
| **Quality Preservation** | AUTOMATIC 100/100 SCORE MAINTENANCE |

## Command Workflow

**Enhanced with Wave 3 Revolutionary Patterns** (Sub-Item Tracking, Frequent Integration, Granular Commits)

```
USER INPUT (Complex Mission)
    ↓
PHASE 1: MISSION ANALYSIS & COMMAND STRUCTURE
    ├── Analyze mission complexity
    ├── Identify all affected domains
    ├── Determine command structure
    │   ├── Supreme Command (if platform-wide)
    │   ├── Strategic Command (for planning)
    │   └── Tactical Command (for execution)
    ├── Auto-discover required agent teams
    ├── [NEW] Initialize sub-item tracking system
    └── Present command structure to user
    ↓
PHASE 2: STRATEGIC PLANNING
    ├── Strategic Command Analysis
    │   ├── Mission decomposition
    │   ├── Requirement architecture
    │   ├── Risk assessment
    │   └── Resource allocation
    ├── Multi-agent strategic planning
    ├── Cross-domain integration design
    ├── [NEW] Intelligence Verification (multi-source validation)
    ├── [NEW] Checkpoint: Validate strategic plan integrity
    └── Present strategic plan to user
    ↓
PHASE 3: TACTICAL PLANNING
    ├── Tactical Command Planning
    │   ├── Squad assignments (ALPHA/BRAVO/CHARLIE/DELTA)
    │   ├── Task decomposition
    │   ├── Dependency mapping
    │   └── Execution sequencing
    ├── [NEW] Resource allocation map (disjoint file sets)
    ├── [NEW] Squad coordination protocol initialization
    ├── Agent team coordination
    ├── Quality gate planning
    ├── [NEW] Checkpoint: Validate tactical plan feasibility
    └── Present tactical plan to user
    ↓
PHASE 4: INTERACTIVE VALIDATION
    ├── Display complete mission plan
    ├── [NEW] Display sub-item tracking dashboard
    ├── Present coordination options:
    │   ├── [C] Continue - Proceed with plan
    │   ├── [R] Refine - Adjust strategic approach
    │   ├── [T] Tactical - Modify tactical execution
    │   ├── [P] Proceed - Execute immediately
    │   └── [E] Exit - Save plan and exit
    └── Await user decision
    ↓
PHASE 5: UNIFIED EXECUTION
    ├── Strategic Phase Execution
    │   ├── Intelligence gathering
    │   │   └── [NEW] Track sub-item: Intelligence source 1, 2, 3...
    │   ├── Architecture design
    │   │   └── [NEW] Track sub-item: Component 1, 2, 3...
    │   ├── Solution planning
    │   │   └── [NEW] Track sub-item: Plan step 1, 2, 3...
    │   ├── [NEW] Checkpoint: Validate strategic deliverables
    │   ├── [NEW] Granular Commit: Strategic phase complete
    │   └── Strategic deliverables
    ├── Tactical Phase Execution
    │   ├── Squad deployment (with real-time progress tracking)
    │   │   ├── ALPHA Squad → [NEW] Track each task with progress %
    │   │   ├── BRAVO Squad → [NEW] Track each task with progress %
    │   │   ├── CHARLIE Squad → [NEW] Track each task with progress %
    │   │   └── DELTA Squad → [NEW] Track each task with progress %
    │   ├── Parallel operations (with coordination protocol)
    │   ├── [NEW] Frequent Integration: After each squad task
    │   │   ├── Compilation check
    │   │   ├── Affected tests
    │   │   └── Quality gates
    │   ├── Real-time coordination (via MCP Blackboard)
    │   ├── [NEW] Granular Commits: After each major task completion
    │   ├── [NEW] Quality Integration: Opportunistic improvements during operations
    │   └── Quality validation
    └── Continuous monitoring and reporting
    ↓
PHASE 6: MISSION COMPLETION
    ├── Success validation
    ├── [NEW] Final Checkpoint: Complete platform health validation
    ├── Deliverable compilation
    ├── After-action review
    ├── Lessons learned
    ├── [NEW] Evolution opportunity identification (for /evolve command)
    └── Next-mission readiness
```

## Hierarchical Agent Discovery

The `/orchestrate` command uses hierarchical discovery for complex missions:

### Orchestration Discovery Algorithm
```typescript
interface OrchestrationDiscovery {
  // Phase 1: Mission Complexity Analysis
  analyzeMissionComplexity(mission: string): ComplexityAnalysis {
    return {
      scope: assessScope(mission), // single-domain|cross-domain|platform-wide
      domains: identifyDomains(mission),
      dependencies: mapDependencies(mission),
      requiredCapabilities: extractCapabilities(mission),
      estimatedDuration: estimateDuration(mission),
      riskLevel: assessRisk(mission)
    };
  }

  // Phase 2: Command Structure Selection
  selectCommandStructure(analysis: ComplexityAnalysis): CommandStructure {
    if (analysis.scope === 'platform-wide' || analysis.riskLevel === 'critical') {
      return {
        supremeCommand: 'supreme-commander',
        strategicCommand: 'strategic-command',
        tacticalCommand: 'tactical-command',
        reasoning: 'Platform-wide impact requires supreme authority'
      };
    } else if (analysis.scope === 'cross-domain') {
      return {
        supremeCommand: null,
        strategicCommand: 'strategic-command',
        tacticalCommand: 'tactical-command',
        reasoning: 'Cross-domain coordination requires strategic planning'
      };
    } else {
      return {
        supremeCommand: null,
        strategicCommand: null,
        tacticalCommand: 'tactical-command',
        reasoning: 'Single-domain mission uses tactical coordination'
      };
    }
  }

  // Phase 3: Agent Team Assembly
  assembleAgentTeams(
    structure: CommandStructure,
    analysis: ComplexityAnalysis
  ): AgentTeams {
    return {
      strategicTeam: structure.strategicCommand ? {
        commander: 'strategic-command',
        analysts: selectStrategicAnalysts(analysis),
        architects: selectArchitects(analysis),
        planners: selectPlanners(analysis)
      } : null,

      tacticalTeams: {
        alphaSqu ad: selectAlphaSquad(analysis),
        bravoSquad: selectBravoSquad(analysis),
        charlieSquad: selectCharlieSquad(analysis),
        specialists: selectSpecialists(analysis)
      },

      qaTeam: {
        reviewers: ['qa-review-specialist'],
        testers: ['qa-testing-specialist'],
        validators: selectValidators(analysis)
      },

      domainExperts: selectDomainExperts(analysis.domains)
    };
  }
}
```

### Command Hierarchy
```
SUPREME COMMANDER (Platform-Wide Missions)
    ↓
STRATEGIC COMMAND (Cross-Domain Planning)
├── Intelligence Analysts
├── Platform Architects
├── Requirements Engineers
└── Solution Designers
    ↓
TACTICAL COMMAND (Execution Coordination)
├── ALPHA SQUAD (Critical Operations)
│   ├── Storage specialists
│   ├── Database experts
│   └── Core infrastructure
├── BRAVO SQUAD (Rapid Response)
│   ├── Web interface specialists
│   ├── LiveView experts
│   └── Frontend/backend coordination
├── CHARLIE SQUAD (Intelligence Operations)
│   ├── Analytics specialists
│   ├── OSINT experts
│   └── Data processing
└── DELTA SQUAD (Specialized Operations)
    ├── Performance engineers
    ├── Security specialists
    └── Integration experts
    ↓
QA TEAM (Quality Assurance - Mandatory)
├── Code reviewers
├── Test specialists
└── Validation experts
```

## Strategic-Tactical Coordination

### Unified Planning Framework
```typescript
interface UnifiedPlanningEngine {
  // Strategic Phase
  async executeStrategicPlanning(
    mission: Mission,
    strategicTeam: StrategicTeam
  ): Promise<StrategicPlan> {
    // Intelligence gathering
    const intelligence = await strategicTeam.analysts.gatherIntelligence(mission);

    // Requirement architecture
    const requirements = await strategicTeam.planners.architectRequirements(
      mission,
      intelligence
    );

    // Solution design
    const solution = await strategicTeam.architects.designSolution(requirements);

    // Risk assessment
    const risks = await assessStrategicRisks(solution);

    return {
      intelligence,
      requirements,
      solution,
      risks,
      readyForTactical: true
    };
  }

  // Tactical Phase
  async executeTacticalPlanning(
    strategicPlan: StrategicPlan,
    tacticalTeams: TacticalTeams
  ): Promise<TacticalPlan> {
    // Mission decomposition
    const tasks = decomposeIntoTasks(strategicPlan);

    // Squad assignments
    const assignments = await assignToSquads(tasks, tacticalTeams);

    // Dependency sequencing
    const sequence = await createExecutionSequence(assignments);

    // Quality gates
    const qaGates = await defineQualityGates(sequence);

    return {
      tasks,
      assignments,
      sequence,
      qaGates,
      readyForExecution: true
    };
  }

  // Unified Execution
  async executeUnifiedMission(
    strategicPlan: StrategicPlan,
    tacticalPlan: TacticalPlan
  ): Promise<MissionResult> {
    // Strategic execution (if needed)
    const strategicResults = strategicPlan.requiresExecution ?
      await executeStrategicPhase(strategicPlan) : null;

    // Tactical execution (always)
    const tacticalResults = await executeTacticalPhase(
      tacticalPlan,
      strategicResults
    );

    // Validation and integration
    const validated = await validateResults(tacticalResults);

    // Mission completion
    return await completeMission(validated);
  }
}
```

### Coordination Presentation
```markdown
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🎯 MISSION ORCHESTRATION PLAN COMPLETE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🎖️ COMMAND STRUCTURE:
────────────────────────────────────────────────────
Supreme Command: [supreme-commander] (if applicable)
Strategic Command: strategic-command
Tactical Command: tactical-command

Reasoning: [Why this structure was selected]

📊 STRATEGIC PLAN:
────────────────────────────────────────────────────
Mission Scope: [scope description]
Affected Domains: [list of domains]
Duration Estimate: [estimated time]
Risk Level: [risk assessment]

Requirements:
  • [Requirement 1]
  • [Requirement 2]
  • [Requirement 3]

Solution Architecture:
  • [Architecture decision 1]
  • [Architecture decision 2]

⚔️ TACTICAL PLAN:
────────────────────────────────────────────────────
Squad Assignments:
  ALPHA SQUAD:
    • [Task 1] - [Agent 1]
    • [Task 2] - [Agent 2]

  BRAVO SQUAD:
    • [Task 3] - [Agent 3]
    • [Task 4] - [Agent 4]

  CHARLIE SQUAD:
    • [Task 5] - [Agent 5]

Execution Sequence:
  Phase 1: [Tasks in parallel]
  Phase 2: [Tasks dependent on Phase 1]
  Phase 3: [Final integration tasks]

Quality Gates:
  ✓ Gate 1: [Description] - After Phase 1
  ✓ Gate 2: [Description] - After Phase 2
  ✓ Gate 3: [Description] - Final validation

👥 AGENT TEAMS:
────────────────────────────────────────────────────
Strategic Team:
  • Intelligence: [Analyst agents]
  • Architecture: [Architect agents]
  • Planning: [Planner agents]

Tactical Teams:
  • Alpha Squad: [Critical ops agents]
  • Bravo Squad: [Rapid response agents]
  • Charlie Squad: [Intelligence agents]
  • Specialists: [Domain experts]

QA Team (Mandatory):
  • qa-review-specialist
  • qa-testing-specialist
  • [Additional validators]

⏱️ TIMELINE:
────────────────────────────────────────────────────
Strategic Phase: [estimated duration]
Tactical Phase: [estimated duration]
Total Estimate: [total mission time]

⚠️ RISK ASSESSMENT:
────────────────────────────────────────────────────
• [Risk 1]: [Severity] - [Mitigation]
• [Risk 2]: [Severity] - [Mitigation]

🔄 NEXT STEPS - What would you like to do?
────────────────────────────────────────────────────
[C] Continue - Proceed with current plan
[R] Refine - Adjust strategic approach
[T] Tactical - Modify tactical execution
[P] Proceed - Execute mission immediately
[E] Exit - Save plan and exit

Your choice:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

## Real-Time Mission Dashboard

During execution, display live mission status:

### Execution Dashboard
```typescript
interface MissionDashboard {
  displayRealTimeStatus(mission: ExecutingMission): void {
    console.log(`
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🎯 MISSION EXECUTION DASHBOARD
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 OVERALL PROGRESS: ${mission.overallProgress}%
[████████████████░░░░░░░░] ${mission.overallProgress}/100

🎖️ STRATEGIC PHASE: ${mission.strategicStatus}
├── Intelligence: ${mission.strategic.intelligence}
├── Architecture: ${mission.strategic.architecture}
└── Planning: ${mission.strategic.planning}

⚔️ TACTICAL PHASE: ${mission.tacticalStatus}
├── Alpha Squad: ${mission.tactical.alpha.progress}%
│   ${mission.tactical.alpha.currentTask}
├── Bravo Squad: ${mission.tactical.bravo.progress}%
│   ${mission.tactical.bravo.currentTask}
├── Charlie Squad: ${mission.tactical.charlie.progress}%
│   ${mission.tactical.charlie.currentTask}
└── Specialists: ${mission.tactical.specialists.progress}%
    ${mission.tactical.specialists.currentTask}

✅ QUALITY GATES:
├── Gate 1: ${mission.gates.gate1.status}
├── Gate 2: ${mission.gates.gate2.status}
└── Gate 3: ${mission.gates.gate3.status}

⏱️ TIME:
├── Elapsed: ${mission.elapsed}
├── Remaining: ${mission.remaining}
└── ETA: ${mission.eta}

🚨 ISSUES:
${mission.issues.length > 0 ? mission.issues.join('\n') : 'None'}

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[Auto-refresh every 5 seconds]
    `);
  }
}
```

## Parallel Squad Execution

### Concurrent Operations Engine
```typescript
interface ParallelExecutionEngine {
  async executeParallelPhase(
    phase: ExecutionPhase,
    squads: TacticalSquads
  ): Promise<PhaseResults> {
    // Execute squads in parallel
    const squadPromises = phase.squadAssignments.map(assignment =>
      this.executeSquadTasks(assignment.squad, assignment.tasks)
    );

    // Wait for all squads with progress tracking
    const squadResults = await Promise.all(squadPromises);

    // Validate phase completion
    const validation = await this.validatePhaseResults(squadResults);

    // Check quality gates
    const gateResults = await this.checkQualityGates(phase.gates, squadResults);

    if (!gateResults.allPassed) {
      throw new QualityGateFailure(gateResults.failures);
    }

    return {
      squadResults,
      validation,
      gateResults,
      phaseComplete: true
    };
  }

  async executeSquadTasks(
    squad: Squad,
    tasks: Task[]
  ): Promise<SquadResults> {
    const taskResults = [];

    for (const task of tasks) {
      // Assign task to appropriate agent in squad
      const agent = squad.selectAgentForTask(task);

      // Execute task with progress reporting
      const result = await agent.executeTask(task, {
        onProgress: (progress) => this.reportProgress(squad, task, progress)
      });

      taskResults.push(result);

      // Check if task failed
      if (result.status === 'failed') {
        await this.handleTaskFailure(squad, task, result);
      }
    }

    return {
      squad: squad.name,
      tasks: taskResults,
      success: taskResults.every(r => r.status === 'success')
    };
  }
}
```

## Mission Deliverable Format

### Comprehensive Mission Package
```
mission-deliverable-[mission-name]-[timestamp]/
├── strategic/
│   ├── intelligence-report.md
│   ├── requirements-architecture.md
│   ├── solution-design.md
│   └── risk-assessment.md
├── tactical/
│   ├── alpha-squad/
│   │   ├── task-results.md
│   │   └── deliverables/
│   ├── bravo-squad/
│   │   ├── task-results.md
│   │   └── deliverables/
│   ├── charlie-squad/
│   │   ├── task-results.md
│   │   └── deliverables/
│   └── specialists/
│       ├── task-results.md
│       └── deliverables/
├── qa/
│   ├── quality-gate-results.md
│   ├── code-review-reports.md
│   ├── test-results.md
│   └── validation-reports.md
├── integration/
│   ├── cross-domain-integration.md
│   └── system-integration-tests.md
├── MISSION-SUMMARY.md
├── LESSONS-LEARNED.md
└── NEXT-MISSION-RECOMMENDATIONS.md
```

### Mission Summary Report
```markdown
# 🎯 Mission Execution Report: [Mission Name]

## Executive Summary
[High-level overview of mission success]

## Mission Objectives
- [Objective 1]: ✅ ACHIEVED
- [Objective 2]: ✅ ACHIEVED
- [Objective 3]: ⚠️ PARTIAL (reason)

## Command Structure
### Supreme Command
[If applicable]

### Strategic Command
- Commander: strategic-command
- Team: [list of strategic agents]
- Deliverables:
  - Intelligence Report
  - Solution Architecture
  - Risk Assessment

### Tactical Command
- Commander: tactical-command
- Squads Deployed: 4
- Total Tasks: 47
- Success Rate: 98%

## Execution Timeline
```
Strategic Phase: 2 hours
├── Intelligence: 45 min
├── Architecture: 60 min
└── Planning: 15 min

Tactical Phase: 6 hours
├── Phase 1: 2 hours (Alpha, Bravo parallel)
├── Phase 2: 3 hours (All squads parallel)
└── Phase 3: 1 hour (Integration)

Total: 8 hours (Estimated: 8-10 hours)
```

## Quality Assurance
### Quality Gates
- Gate 1 (Strategic Review): ✅ PASS
- Gate 2 (Tactical Validation): ✅ PASS
- Gate 3 (Integration Testing): ✅ PASS

### Testing Results
- Unit Tests: 342/342 passing (98% coverage)
- Integration Tests: 87/87 passing
- System Tests: 23/23 passing

## Squad Performance
### Alpha Squad (Critical Operations)
- Tasks: 12
- Success: 12/12 (100%)
- Notable: [highlight]

### Bravo Squad (Rapid Response)
- Tasks: 15
- Success: 15/15 (100%)
- Notable: [highlight]

### Charlie Squad (Intelligence)
- Tasks: 10
- Success: 10/10 (100%)
- Notable: [highlight]

### Specialists
- Tasks: 10
- Success: 9/10 (90%)
- Issues: [description of 1 partial success]

## Risk Management
### Identified Risks
1. [Risk 1]: Mitigated successfully
2. [Risk 2]: Mitigated with contingency
3. [Risk 3]: Monitored, no issues

## Lessons Learned
### What Went Well
- [Success 1]
- [Success 2]

### Areas for Improvement
- [Improvement 1]
- [Improvement 2]

## Deliverables
- Strategic Documentation: ✅ Complete
- Tactical Implementation: ✅ Complete
- QA Reports: ✅ Complete
- Integration Documentation: ✅ Complete

## Next Mission Readiness
Status: READY
Recommendations:
- [Recommendation 1]
- [Recommendation 2]
```

## Usage Examples

### Example 1: Platform-Wide System Integration
```bash
/orchestrate "Implement complete OSINT investigation platform with unified storage, real-time analytics dashboard, and multi-engine intelligence gathering"

# Output:
🎯 MISSION ANALYSIS COMPLETE
Complexity: PLATFORM-WIDE
Domains: Storage, Web, Analytics, OSINT, Intelligence
Risk Level: HIGH

COMMAND STRUCTURE:
Supreme Command: supreme-commander (Platform-wide impact)
Strategic Command: strategic-command (Cross-domain planning)
Tactical Command: tactical-command (Multi-squad execution)

STRATEGIC TEAM:
• Intelligence: platform-architect, repository-analysis-expert
• Architecture: storage-core-architect, web-interface-supreme
• Planning: consolidation-architect, prismatic-guru

TACTICAL TEAMS:
• Alpha Squad: storage-commando, database-core-specialist
• Bravo Squad: phoenix-liveview-specialist, frontend-dashboard-specialist
• Charlie Squad: intel-osint-specialist, multi-engine-osint-specialist
• Specialists: backend-performance-engineer, qa-review-specialist

ESTIMATED DURATION: 12-16 hours
[Interactive validation presented]
```

### Example 2: Cross-Domain Migration
```bash
/orchestrate "Migrate legacy personality-driven analytics to unified behaviour-based storage system with data preservation and backward compatibility"

# Output:
🎯 MISSION ANALYSIS COMPLETE
Complexity: CROSS-DOMAIN
Domains: Storage, Migration, Analytics, Legacy Integration
Risk Level: CRITICAL (data preservation)

COMMAND STRUCTURE:
Strategic Command: strategic-command (Migration planning)
Tactical Command: tactical-command (Phased execution)

STRATEGIC TEAM:
• Migration: migration-orchestration-specialist, legacy-integration-specialist
• Architecture: storage-core-architect, consolidation-architect
• Analysis: repository-analysis-expert

TACTICAL TEAMS:
• Alpha Squad: storage-commando, database-core-specialist
• Bravo Squad: analytics-intelligence-commander
• Specialists: qa-testing-specialist (data validation)

MIGRATION PHASES:
Phase 1: Legacy analysis and mapping (2 hours)
Phase 2: Storage layer preparation (3 hours)
Phase 3: Data migration with validation (4 hours)
Phase 4: Backward compatibility testing (2 hours)

ESTIMATED DURATION: 10-12 hours
[Detailed migration plan presented]
```

### Example 3: Performance Optimization
```bash
/orchestrate "Optimize platform performance across all domains with 10x improvement target for storage operations and dashboard rendering"

# Output:
🎯 MISSION ANALYSIS COMPLETE
Complexity: CROSS-DOMAIN
Domains: Storage, Web, Database, Performance
Risk Level: MEDIUM

COMMAND STRUCTURE:
Strategic Command: strategic-command (Performance strategy)
Tactical Command: tactical-command (Optimization execution)

STRATEGIC TEAM:
• Performance: backend-performance-engineer (lead)
• Architecture: storage-core-architect, database-core-specialist
• Analysis: elixir-core-specialist (profiling)

TACTICAL TEAMS:
• Alpha Squad: storage-commando (storage optimization)
• Bravo Squad: phoenix-liveview-specialist (frontend optimization)
• Charlie Squad: database-core-specialist (query optimization)
• Specialists: qa-testing-specialist (benchmark validation)

OPTIMIZATION TARGETS:
• Storage operations: <10ms (current: 100ms)
• Dashboard render: <100ms (current: 1000ms)
• Query latency: <50ms (current: 500ms)

[Performance optimization plan presented]
```

## Auto-Update Integration

Same auto-update mechanism as other commands, with additional orchestration-specific features:

### Orchestration Agent Index
```json
{
  "version": "1.0.0",
  "hierarchical_structure": {
    "supreme": ["supreme-commander", "prismatic-supreme-commander"],
    "strategic": ["strategic-command", "prismatic-guru"],
    "tactical": ["tactical-command", "archer-supreme"],
    "squads": {
      "alpha": ["storage-commando", "database-core-specialist"],
      "bravo": ["phoenix-liveview-specialist", "frontend-dashboard-specialist"],
      "charlie": ["intel-osint-specialist", "analytics-intelligence-commander"]
    }
  },
  "coordination_patterns": {
    "platform_wide": ["supreme-commander", "strategic-command", "tactical-command"],
    "cross_domain": ["strategic-command", "tactical-command"],
    "single_domain": ["tactical-command"]
  }
}
```

---

**SUPREME COMMAND NOTE**: This command provides enterprise-grade multi-agent orchestration for complex missions requiring coordinated strategic-tactical execution. Platform transformation, system integration, and mission-critical operations are executed with military precision and guaranteed success through unified command authority.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
