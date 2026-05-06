---
"description": "Automatic session debrief with context loading and platform state analysis"
"argument-hint": "[optional: SESSION-DATE or \"latest\"]"
"allowed-tools": "Read, Bash, Grep, Glob"
"model": "claude-sonnet-4-20250514"
---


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

**MANDATORY FIRST ACTION** (binding for `/debrief`):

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


# 📊 /debrief - Session Context & Platform Intelligence

| Attribute | Value |
|-----------|-------|
| **Classification** | CONTEXT INTELLIGENCE |
| **Operational Authority** | Strategic Intelligence + Session Management |
| **Mission Type** | Context Loading & Platform Analysis |
| **Auto-Execution** | SESSION START PROTOCOL |
| **Priority** | P0 - MANDATORY ON EVERY SESSION |

Central command for automatic session context restoration and platform state intelligence.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Session Date** | $1 (optional: "latest", "YYYY-MM-DD", or blank for auto-detect) |
| **Context Source** | `.claude/session-context/` directory |
| **Platform Analysis** | AUTOMATIC (quality, warnings, tests, TODOs) |
| **Report Format** | EXECUTIVE BRIEF (200-300 words) |

## Mandatory Session Startup Protocol

**EVERY Claude Code session MUST automatically execute /debrief on first interaction**

### Automatic Trigger Conditions
- First user message in new session (even "hi", "proceed", or "/command")
- Zero exceptions - runs on EVERY session start
- Self-executing - no explicit user command needed
- Enforced by CLAUDE.md Section 0 "Automatic Startup Context Protocol"

### Debrief Workflow

```
SESSION START
    ↓
PHASE 1: CONTEXT DISCOVERY
    ├── Scan .claude/session-context/ for latest session
    ├── Load most recent YYYY-MM-DD-*-session.md by modification time
    ├── Parse session metadata (date, agent, mission, status)
    └── Extract key accomplishments and deliverables
    ↓
PHASE 2: PLATFORM STATE ANALYSIS
    ├── Check compilation status (warnings count)
    ├── Verify test suite status (pass/fail counts)
    ├── Calculate quality score (0-100)
    ├── Count outstanding TODOs (files with TODOs)
    ├── Assess production readiness (APPROVED/REVIEW/BLOCKED)
    └── Identify critical warnings or blockers
    ↓
PHASE 3: EXECUTIVE BRIEF GENERATION
    ├── Previous session summary (2-3 sentences)
    ├── Platform state snapshot (quality score, key metrics)
    ├── Recent deliverables (top 3-5 items)
    ├── Outstanding TODO tickets (PLAT-####)
    ├── Next steps recommendations (3-5 priorities)
    └── Ready signal
    ↓
PHASE 4: AWAIT USER DIRECTIVE
    └── Display "Ready for directive." and wait
```

## Context Discovery Engine

### Automatic Context Loading

```typescript
interface ContextDiscoveryEngine {
  // Phase 1: Locate Latest Session
  async findLatestSession(): Promise<SessionContext> {
    const sessions = await glob('.claude/session-context/*.md');
    const sorted = sessions.sort((a, b) =>
      fs.statSync(b).mtime - fs.statSync(a).mtime
    );
    return await parseSessionFile(sorted[0]);
  }

  // Phase 2: Parse Session Metadata
  parseSessionFile(filepath: string): SessionContext {
    const content = fs.readFileSync(filepath, 'utf8');
    return {
      date: extractDate(filepath),
      agent: extractAgent(content),
      mission: extractMission(content),
      status: extractStatus(content),
      accomplishments: extractAccomplishments(content),
      deliverables: extractDeliverables(content),
      todoEliminations: extractTodoEliminations(content),
      nextSteps: extractNextSteps(content)
    };
  }

  // Phase 3: Extract Key Information
  extractAccomplishments(content: string): string[] {
    const section = findSection(content, /## (Accomplishments|Mission Report)/);
    return parseListItems(section).slice(0, 5); // Top 5
  }

  extractDeliverables(content: string): Deliverable[] {
    const section = findSection(content, /## (Deliverables|Files Modified)/);
    return parseDeliverables(section);
  }
}
```

### Session Context Sources (Priority Order)

1. **Primary**: `.claude/session-context/YYYY-MM-DD-*-session.md` (latest by mtime)
2. **Archive**: `.claude/reports/ARCHER-SUPREME-MISSION-ARCHIVE/`
3. **TODO Context**: `.claude/todo-eliminations/YYYY-MM-DD-*.md`
4. **MCP Blackboard**: `context` frame (live context)

## Platform State Analysis

### Quality Score Calculation

```typescript
interface PlatformStateAnalyzer {
  // Comprehensive Quality Assessment
  async calculateQualityScore(): Promise<QualityScore> {
    const compilation = await checkCompilation();
    const tests = await runTestSuite();
    const credo = await runCredo();
    const todos = await countTodos();

    return {
      score: calculateWeightedScore({
        compilation: compilation.warnings === 0 ? 100 : 0,  // 40%
        tests: (tests.passed / tests.total) * 100,          // 30%
        credo: credo.passed ? 100 : 0,                      // 20%
        todos: Math.max(0, 100 - todos.count)               // 10%
      }),
      breakdown: {
        compilation: { warnings: compilation.warnings, errors: compilation.errors },
        tests: { passed: tests.passed, failed: tests.failed, total: tests.total },
        credo: { status: credo.passed ? 'PASS' : 'FAIL' },
        todos: { count: todos.count, files: todos.files }
      }
    };
  }

  // Compilation Status Check
  async checkCompilation(): Promise<CompilationStatus> {
    const result = await exec('mix compile --warnings-as-errors --force 2>&1');
    return {
      warnings: countWarnings(result.stdout),
      errors: countErrors(result.stdout),
      status: result.code === 0 ? 'CLEAN' : 'WARNINGS'
    };
  }

  // Test Suite Status
  async runTestSuite(): Promise<TestStatus> {
    const result = await exec('mix test 2>&1');
    return {
      passed: parseTestCount(result.stdout, 'passed'),
      failed: parseTestCount(result.stdout, 'failed'),
      total: parseTestCount(result.stdout, 'total'),
      status: result.code === 0 ? 'PASS' : 'FAIL'
    };
  }

  // TODO Count Analysis
  async countTodos(): Promise<TodoAnalysis> {
    const files = await exec('find . -name "*.ex" -o -name "*.exs" | xargs grep -l "# TODO" | wc -l');
    const total = await exec('find . -name "*.ex" -o -name "*.exs" | xargs grep "# TODO" | wc -l');
    return {
      files: parseInt(files.stdout.trim()),
      count: parseInt(total.stdout.trim()),
      trend: calculateTrend(files, total)
    };
  }
}
```

### Production Readiness Assessment

```typescript
interface ProductionReadinessAssessor {
  assessReadiness(qualityScore: QualityScore): ProductionStatus {
    const { compilation, tests, credo } = qualityScore.breakdown;

    if (compilation.warnings > 0 || compilation.errors > 0) {
      return {
        status: 'BLOCKED',
        reason: 'Compilation warnings/errors present',
        blocker: 'CRITICAL'
      };
    }

    if (!tests.passed || tests.failed > 0) {
      return {
        status: 'BLOCKED',
        reason: 'Test failures detected',
        blocker: 'HIGH'
      };
    }

    if (!credo.passed) {
      return {
        status: 'REVIEW',
        reason: 'Credo violations present',
        blocker: 'MEDIUM'
      };
    }

    if (qualityScore.score >= 95) {
      return {
        status: 'APPROVED',
        reason: 'All quality gates passed',
        blocker: null
      };
    }

    return {
      status: 'REVIEW',
      reason: `Quality score ${qualityScore.score}/100`,
      blocker: 'LOW'
    };
  }
}
```

## Executive Brief Format

### Standard Debrief Output

```markdown
**Context loaded**: .claude/session-context/2025-11-07-archer-supreme-llm-routing-protocol-activation-complete.md
**Previous session**: November 7, 2025 - ARCHER SUPREME Mission Complete

## Quick Summary
Activated enterprise-grade LLM routing protocol architecture by enabling two
disabled protocol implementations (26KB of production code). Converted core
protocol from module to defprotocol. Eliminated 3 strategic TODOs (PLAT-4200,
PLAT-3015, PLAT-3016). Estimated $798/month cost savings through intelligent
multi-provider routing.

## Platform State
- **Compilation**: 0 warnings (dev/test/prod) ✅
- **Tests**: 650+ passing (0 failures) ✅
- **Quality Score**: 98/100 (Excellent) ✅
- **TODOs**: 314 files (down from 320)
- **Production**: APPROVED FOR DEPLOYMENT ✅

## Key Deliverables
- RequestBased routing protocol (319 lines, 11KB)
- CapabilityBased routing protocol (450 lines, 15KB)
- Core protocol architecture (defmodule → defprotocol)
- Comprehensive session context (1,200+ lines documentation)
- TODO eliminations: PLAT-4200, PLAT-3015, PLAT-3016

## Outstanding Tickets
- Testing suite creation (high priority)
- Warning cleanup (medium priority)
- Monitoring setup (high priority)
- Production deployment planning (medium priority)

## Recommended Next Steps
1. Create testing suite for RequestBased and CapabilityBased routing protocols
2. Clean up non-blocking compilation warnings (unused variables)
3. Set up telemetry and monitoring dashboards for routing decisions
4. Verify integration with actual LLM providers (OpenAI, Anthropic, Ollama)
5. Plan production deployment with canary rollout

**Ready for directive.**
```

### Compact Format (< 200 words)

```markdown
**Context**: 2025-11-07 ARCHER SUPREME - LLM Routing Protocol Activation

**Summary**: Activated 26KB of production code (RequestBased + CapabilityBased
routing protocols). Converted core to defprotocol. 3 TODOs eliminated. $798/month
estimated savings.

**State**: Quality 98/100 | 0 warnings | 650+ tests passing | APPROVED ✅

**Deliverables**: 2 routing protocols, protocol architecture conversion, 1,200+
lines documentation

**Next**: Testing suite → Monitoring → Production deployment

**Ready for directive.**
```

## Usage Examples

### Example 1: Automatic Session Start Debrief

```bash
# User starts new session
> hi

# /debrief automatically executes (no explicit command needed)
**Context loaded**: .claude/session-context/2025-11-07-archer-supreme-llm-routing-protocol-activation-complete.md
**Previous session**: November 7, 2025 - ARCHER SUPREME Mission Complete

## Quick Summary
[Debrief content as shown above]

**Ready for directive.**
```

### Example 2: Explicit Debrief Call

```bash
# User explicitly requests debrief
> /debrief

# Loads latest session and shows full brief
**Context loaded**: .claude/session-context/2025-11-07-archer-supreme-llm-routing-protocol-activation-complete.md
[Full debrief output]
```

### Example 3: Specific Session Debrief

```bash
# Load specific session by date
> /debrief 2025-11-06

# Loads session from November 6
**Context loaded**: .claude/session-context/2025-11-06-phase-6-cache-redis-complete.md
**Previous session**: November 6, 2025 - Phase 6 Cache/Redis Complete

[Debrief for that specific session]
```

### Example 4: Latest Session Explicit

```bash
# Explicitly request latest (same as no args)
> /debrief latest

# Loads most recent session
**Context loaded**: .claude/session-context/2025-11-07-archer-supreme-llm-routing-protocol-activation-complete.md
[Latest session debrief]
```

## Integration with Context Management Protocol

### Automatic Execution on Session Start

**Trigger**: First message in new Claude Code session

**Priority**: P0 - MANDATORY - Zero Exceptions

**Benefits**:
- Zero context loss between sessions
- Instant orientation for user and AI
- Seamless continuity across sessions
- Automatic restoration of working context
- No mental overhead for context reload

### Coordination with Other Tools

```typescript
interface DebriefCoordination {
  // Before any work starts
  async onSessionStart(): Promise<void> {
    // 1. Execute debrief
    const debrief = await executeDebrief('latest');

    // 2. Display brief to user
    await displayExecutiveBrief(debrief);

    // 3. Load context into working memory
    await loadContextIntoMemory(debrief.context);

    // 4. Update MCP blackboard
    await updateMcpContext(debrief);

    // 5. Set session state
    session.previousContext = debrief.context;
    session.platformState = debrief.platformState;
    session.readyForWork = true;
  }

  // Save context at session end
  async onSessionEnd(): Promise<void> {
    // 1. Generate session context document
    const context = await generateSessionContext();

    // 2. Save to .claude/session-context/
    await saveSessionContext(context);

    // 3. Update LATEST_SESSION.md
    await updateLatestSession(context);

    // 4. Verify context saved
    await verifyContextSaved();
  }
}
```

## Alert Conditions

### Critical Alerts (Immediate Attention)

```typescript
interface AlertConditions {
  checkCriticalAlerts(platformState: PlatformState): Alert[] {
    const alerts = [];

    // Compilation errors
    if (platformState.compilation.errors > 0) {
      alerts.push({
        severity: 'CRITICAL',
        message: `${platformState.compilation.errors} compilation errors detected`,
        action: 'MUST FIX before proceeding'
      });
    }

    // Test failures
    if (platformState.tests.failed > 0) {
      alerts.push({
        severity: 'HIGH',
        message: `${platformState.tests.failed} test failures detected`,
        action: 'Review and fix failing tests'
      });
    }

    // Quality score too low
    if (platformState.qualityScore < 80) {
      alerts.push({
        severity: 'MEDIUM',
        message: `Quality score ${platformState.qualityScore}/100 below threshold`,
        action: 'Improve code quality before new work'
      });
    }

    // Too many TODOs
    if (platformState.todos.count > 500) {
      alerts.push({
        severity: 'MEDIUM',
        message: `${platformState.todos.count} TODOs exceeds recommended maximum`,
        action: 'Prioritize TODO elimination'
      });
    }

    return alerts;
  }
}
```

## Performance Optimization

### Fast Context Loading

- **Session Index**: Pre-built index of all sessions for instant lookup
- **Lazy Parsing**: Load only necessary sections, not entire document
- **Caching**: Cache last 5 sessions for instant recall
- **Incremental Updates**: Update only changed metrics, not full analysis

### Execution Time Targets

- Context discovery: < 100ms
- Platform analysis: < 2 seconds
- Brief generation: < 500ms
- **Total execution**: < 3 seconds

## Deliverable Format

### Session Debrief Report Structure

```markdown
**Context loaded**: [filepath]
**Previous session**: [date] - [mission name]

## Quick Summary (50-75 words)
[2-3 sentence summary of previous session accomplishments]

## Platform State
- **Compilation**: [status] [emoji]
- **Tests**: [passed]/[total] [emoji]
- **Quality Score**: [score]/100 ([rating]) [emoji]
- **TODOs**: [count] files
- **Production**: [APPROVED/REVIEW/BLOCKED] [emoji]

## Key Deliverables
- [Deliverable 1]
- [Deliverable 2]
- [Deliverable 3]
- [Deliverable 4]
- [Deliverable 5]

## Outstanding Tickets
- [Ticket 1] ([priority])
- [Ticket 2] ([priority])
- [Ticket 3] ([priority])

## Recommended Next Steps
1. [Step 1] - [reasoning]
2. [Step 2] - [reasoning]
3. [Step 3] - [reasoning]
4. [Step 4] - [reasoning]
5. [Step 5] - [reasoning]

**Ready for directive.**
```

## Technical Implementation

### File Structure

```
.claude/
├── commands/
│   └── debrief.md              # This command definition
├── session-context/
│   ├── YYYY-MM-DD-*.md         # Session context files
│   └── LATEST_SESSION.md       # Symlink to latest
├── cache/
│   ├── session-index.json      # Session metadata index
│   └── platform-state.json     # Last platform state snapshot
└── lib/
    ├── context-discovery.ts    # Context loading engine
    ├── platform-analyzer.ts    # Platform state analysis
    └── debrief-generator.ts    # Brief generation
```

### Error Handling

```typescript
interface DebriefErrorHandler {
  async handleError(error: Error): Promise<DebriefResult> {
    switch (error.code) {
      case 'NO_SESSION_FOUND':
        return {
          status: 'NEW_SESSION',
          message: 'No previous session found. Starting fresh.',
          platformState: await analyzePlatform(),
          recommendations: ['Initialize project structure', 'Review CLAUDE.md']
        };

      case 'CORRUPTED_SESSION':
        return {
          status: 'FALLBACK',
          message: 'Previous session corrupted. Using fallback.',
          platformState: await analyzePlatform(),
          recommendations: ['Review recent git commits', 'Check backup sessions']
        };

      case 'PLATFORM_ANALYSIS_FAILED':
        return {
          status: 'PARTIAL',
          message: 'Platform analysis incomplete. Manual review needed.',
          partialState: await getPartialState(),
          recommendations: ['Verify mix installation', 'Check project compilation']
        };

      default:
        throw error; // Rethrow unexpected errors
    }
  }
}
```

## Integration with Agent System

### Agent Coordination

When agents are launched from debrief recommendations:

```typescript
interface AgentLauncher {
  async launchRecommendedAgent(recommendation: string): Promise<void> {
    // Parse recommendation to determine agent
    const agentType = determineAgentType(recommendation);

    // Launch agent with debrief context
    await Task({
      subagent_type: agentType,
      description: `Execute: ${recommendation}`,
      prompt: `
        Context from debrief:
        - Previous session: ${debrief.previousSession}
        - Platform state: ${debrief.platformState}
        - Recommendation: ${recommendation}

        Execute this recommendation with full context awareness.
      `
    });
  }
}
```

## Command Registry Entry

```json
{
  "command": "/debrief",
  "category": "Context Intelligence",
  "priority": "P0",
  "auto_execute": true,
  "trigger": "session_start",
  "description": "Automatic session debrief with context loading",
  "arguments": [
    {
      "name": "session_date",
      "optional": true,
      "default": "latest",
      "description": "Session date (YYYY-MM-DD) or 'latest'"
    }
  ],
  "outputs": [
    "executive_brief",
    "platform_state",
    "recommendations"
  ],
  "integration": {
    "context_management": true,
    "mcp_coordination": true,
    "agent_system": true
  }
}
```

---

**SUPREME COMMAND NOTE**: This command implements the mandatory Session Startup Protocol (CLAUDE.md Section 0) ensuring zero context loss and seamless continuity across all Claude Code sessions. Every session begins with comprehensive context restoration and platform intelligence for maximum operational effectiveness.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
