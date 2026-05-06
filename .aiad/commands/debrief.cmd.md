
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


# /debrief - Enhanced Session Debrief Command

**Command**: `/debrief` **Agent**: `session-debrief-specialist` **Category**: context_management
**Priority**: P0-CRITICAL **Version**: 2.0.0

## Description

Comprehensive session debrief with platform state analysis, changelog detection, session context
summaries, and interactive next-steps selector. Automatically executed at session start to provide
full situational awareness.

## Command Specification

`command-spec yaml command-spec: id: "debrief" name: "/debrief" version: "2.0.0" agent: "session-debrief-specialist" invocation: prefix: "/" argument_hint: "[SCOPE] [OPTIONS]" model: "claude-sonnet-4-20250514" tools: [Read, Glob, Bash, Grep, AskUserQuestion] parameters: - name: "scope" position: 1 required: false type: "string" default: "full" values: ["full", "quick", "changelog", "context", "suggest"] description: | - full: Complete debrief with all sections - quick: Minimal status check (30 seconds) - changelog: Focus on recent git changes - context: Focus on session context history - suggest: Focus on next-step recommendations options: - name: "--days" type: "integer" default: 7 description: "Number of days for changelog analysis" - name: "--sessions" type: "integer" default: 5 description: "Number of recent sessions to summarize" - name: "--interactive" type: "boolean" default: true description: "Enable interactive next-steps selector" - name: "--full" type: "boolean" default: false description: "Show full session details" - name: "--quiet" type: "boolean" default: false description: "Minimal output mode" metadata: category: "context_management" priority: "P0-CRITICAL" auto_execute: true source: ".aiad/commands/debrief.cmd.md" aiad_version: "1.0.0"`

## Usage Examples

```bash
# Full debrief with all sections (default)
/debrief

# Quick status check (~30 seconds)
/debrief quick

# Focus on changelog (last 14 days)
/debrief changelog --days 14

# Focus on session context (last 10 sessions)
/debrief context --sessions 10

# Get next-step suggestions with interactive selector
/debrief suggest

# Specific session file
/debrief 2025-12-11-archer-supreme-session.md

# Full details without interactive prompt
/debrief full --interactive false

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Output Sections

### 1. Platform State

```markdown
## Platform State

**Quality Score**: 100/100 (ABSOLUTE PERFECTION)
**Compilation**: 0 warnings
**Tests**: All passing (1,638 files)
**Credo**: 0 violations

| Metric | Value | Change |
|--------|-------|--------|
| Files | 6,542 | +15 |
| Agents | 258 | +5 |
| Commands | 105 | +2 |
| Apps | 44 | - |
| Quality Domains | 13/13 | PERFECT |
```

### 2. Changelog (Git Activity)

```markdown
## Recent Changes (Last 7 Days)

### Commits by Category
| Type | Count | Description |
|------|-------|-------------|
| feat | 12 | New features |
| fix | 8 | Bug fixes |
| refactor | 5 | Code improvements |
| docs | 3 | Documentation |
| test | 2 | Test additions |

### Notable Commits
1. `bcb6bc90c` feat(issues): Add colored CLI output and extended filtering
2. `38424db59` feat(aiad): Implement AIAD-enforced GitLab sync
3. `bd9aa00a6` fix(osint): Email Intelligence rate-limited adapter fixes

### Staged Changes (Not Committed)
- 16 staged files (presales app integration)
- 4 modified tracked files
```

### 3. Session History

```markdown
## Recent Sessions (Last 5)

### 1. 2025-12-13 - ARCHER SUPREME Orchestrator Self-Improvement
**Mission**: ML-enhanced LearningSystem for orchestration
**Key Achievement**: First AI meta-orchestration self-improvement
**Deliverables**:
- LearningSystem GenServer (500+ LOC)
- ETS-backed execution history
- Confidence-based agent recommendations

### 2. 2025-12-13 - MCP Service Rock-Solid Completion
**Mission**: MCP service stability
**Key Achievement**: 100% service reliability via launchd
**Deliverables**:
- prismatic-mcp-launcher.sh
- Updated plist configuration

### 3. 2025-12-11 - ARCHER SUPREME Phase 3 Absolute Perfection
**Mission**: 100/100 quality score achievement
**Key Achievement**: LEGENDARY - First platform with perfect quality
**Deliverables**:
- Nuclear cache invalidation protocol
- 13/13 perfect quality domains
```

### 4. Recommendations

```markdown
## Recommended Next Steps

Based on platform state and session history:

### High Priority
1. **Commit staged presales files** - 16 files ready for commit
2. **Run full test suite** - Verify after recent LearningSystem changes

### Medium Priority
3. **Update LATEST_SESSION.md** - Current state not documented
4. **Run /evolve** - Propagate patterns from recent changes

### Low Priority
5. **Review GitLab sync** - Verify bidirectional sync working
6. **Clean up memory files** - `:memory:_3` and `:memory:_4612` in root

### Suggested Commands
- `mix test` - Full test suite
- `/evolve --scope=presales` - Evolve presales patterns
- `git status` - Review staged changes
```

### 5. Interactive Selector (when --interactive true)

Uses AskUserQuestion tool:

```
What would you like to do next?

[1] Commit staged presales changes (16 files ready)
[2] Run full test suite
[3] Execute /evolve for pattern propagation
[4] Continue previous session work
[5] Start new task
```

## Implementation Workflow

```
/debrief [scope] [options]
    |
    v
PHASE 1: PLATFORM STATE ANALYSIS (10s)
    - mix compile status
    - mix quality.gates
    - mix test --dry-run
    - mix credo --strict
    - File/agent/command counts
    |
    v
PHASE 2: CHANGELOG DETECTION (5s)
    - git log --oneline --since="N days ago"
    - git diff --stat HEAD~20..HEAD
    - git status (staged/unstaged)
    - Categorize by conventional commits
    |
    v
PHASE 3: SESSION CONTEXT LOADING (5s)
    - ls -t .claude/session-context/*.md
    - Extract summaries from each
    - Identify missions/achievements/deliverables
    |
    v
PHASE 4: RECOMMENDATION ENGINE (5s)
    - Analyze git status
    - Check quality violations
    - Review TODO items
    - Cross-reference with session history
    |
    v
PHASE 5: SYNTHESIS & DISPLAY (5s)
    - Generate markdown report
    - Display to user
    |
    v
PHASE 6: INTERACTIVE SELECTION (if enabled)
    - Present options via AskUserQuestion
    - Execute selected action
```

## Commands Used

```bash
# Platform state
mix compile --warnings-as-errors --force 2>&1 | grep -c 'warning' || echo '0'
mix quality.gates 2>&1 | grep 'QUALITY SCORE' | head -1
mix credo --strict 2>&1 | grep -c 'issue' || echo '0'

# Changelog
git log --oneline --since="7 days ago" --pretty=format:"%h %s"
git log --oneline --since="7 days ago" | grep -E "^[a-f0-9]+ (feat|fix|refactor|docs|test|chore)"
git diff --stat HEAD~20..HEAD
git status --porcelain

# Session context
ls -t .claude/session-context/*.md | head -5
```

## Auto-Execution

This command is automatically executed at the start of every Claude Code session per the Automatic
Startup Context Protocol in CLAUDE.md.

**Bootstrap Integration**: - Added to `.aiad/lib/bootstrap.ex` Phase 6 (Activation) - Runs after
AIAD index loading - Provides immediate situational awareness

## Session Context Location

Sessions are stored in `.claude/session-context/` with naming: `YYYY-MM-DD-{agent-or-mission-name}-session.md`

## Related Commands

- `/health` - System health monitoring - `/evolve` - Living ecosystem evolution - `/rebrief` -
Retrospective briefing over time ranges - `/investigate` - Deep investigation command

---

**Migration Information**: - **Previous Version**: 1.0.0 - **Current Version**: 2.0.0 - **AIAD
Version**: 1.0.0 - **Enhancements**: Changelog detection, interactive selector, recommendations
engine

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
