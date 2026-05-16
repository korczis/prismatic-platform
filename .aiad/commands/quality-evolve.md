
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

**MANDATORY FIRST ACTION** (binding for `/quality-evolve`):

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


# /quality-evolve - AIAD Quality Evolution Command

**Command**: `/quality-evolve`
**Version**: 1.0.0
**Category**: Meta-Evolution
**Authority**: Quality Enforcement
**Classification**: AUTO-EVOLUTION

---

## Command Specification

```command-spec yaml
id: "quality-evolve"
name: "/quality-evolve"
version: "1.0.0"
category: "quality"
authority: "supreme"
classification: "auto-evolution"

agent: "quality-evolution-supreme.v1"

parameters:
  - name: "mode"
    type: "string"
    required: false
    default: "analyze"
    options: ["analyze", "generate", "full", "status", "report"]
    description: "Evolution mode to execute"

  - name: "dry_run"
    type: "boolean"
    required: false
    default: false
    description: "Preview changes without generating files"

  - name: "sessions"
    type: "integer"
    required: false
    default: 100
    description: "Number of sessions to analyze"

  - name: "threshold"
    type: "integer"
    required: false
    default: 10
    description: "Minimum occurrences for check generation"

triggers:
  - "scheduled_quality_evolution"
  - "session_threshold_reached"
  - "new_error_pattern_detected"

coordination:
  agents:
    - "session-pattern-analyzer.v1"
    - "check-generator.v1"
    - "quality-enforcement-commander.v1"

  blackboard_topics:
    - "mcp:quality_evolution"
    - "mcp:session_patterns"
    - "mcp:credo_checks"

quality_gates:
  - "compilation_success"
  - "test_pass"
  - "zero_regression"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Command Overview

**Primary Mission**: Automatically evolve Credo quality checks based on recurring error patterns from development sessions.

**Evolution Cycle**: `bug → fix → test → improvement to AIAD`

---

## Usage

### Basic Commands

```bash
# Analyze session patterns (default)
/quality-evolve

# Full evolution cycle with check generation
/quality-evolve --mode full

# Preview what would be generated
/quality-evolve --mode full --dry-run

# Get current status
/quality-evolve --mode status

# Generate evolution report
/quality-evolve --mode report
```

### Advanced Usage

```bash
# Analyze last 50 sessions with lower threshold
/quality-evolve --sessions 50 --threshold 5

# Full cycle for patterns appearing 20+ times
/quality-evolve --mode full --threshold 20
```

---

## Evolution Modes

### 1. **Analyze Mode** (Default)
```yaml
analyze_mode:
  actions:
    - "Scan session context files"
    - "Extract error patterns"
    - "Count pattern frequencies"
    - "Identify gaps in coverage"

  output:
    - "Pattern frequency report"
    - "Gap analysis"
    - "Recommendations"
```

### 2. **Generate Mode**
```yaml
generate_mode:
  actions:
    - "Run analysis"
    - "Generate Credo checks"
    - "Generate tests"
    - "Update configuration"

  output:
    - "New check modules"
    - "Test files"
    - "Configuration updates"
```

### 3. **Full Mode**
```yaml
full_mode:
  actions:
    - "Complete analysis"
    - "Generate all missing checks"
    - "Run compilation"
    - "Run tests"
    - "Generate report"

  quality_gates:
    - "mix compile --warnings-as-errors"
    - "mix test"
    - "mix credo --strict"
```

### 4. **Status Mode**
```yaml
status_mode:
  output:
    - "Patterns tracked"
    - "Checks coverage"
    - "Last evolution time"
    - "Health score"
```

---

## Integration with Mix Tasks

```bash
# Run via mix task
mix credo.evolve

# With options
mix credo.evolve --mode full --dry-run

# Status check
mix credo.evolve --status
```

---

## Pattern Categories

The evolution system tracks these pattern categories:

| Category | Description | Priority |
|----------|-------------|----------|
| `unsafe_map_access` | map.key dot notation | HIGH |
| `infinity_timeout` | :infinity in GenServer/Task | HIGH |
| `process_sleep` | Process.sleep in lib | HIGH |
| `empty_check` | O(n) empty checks | NORMAL |
| `impl_missing` | Missing @impl annotations | NORMAL |
| `missing_spec` | Missing @spec | LOW |
| `path_wildcard` | Path.wildcard in lib | HIGH |

---

## Auto-Evolution Workflow

```mermaid
graph TD
    A[Session Context Files] --> B[Pattern Analyzer]
    B --> C{Threshold Met?}
    C -->|Yes| D[Check Generator]
    C -->|No| E[Track for Later]
    D --> F[Test Generator]
    F --> G[Compilation Test]
    G --> H{Passes?}
    H -->|Yes| I[Update Config]
    H -->|No| J[Rollback]
    I --> K[Evolution Report]
```

---

## Generated Files

When checks are generated, the system creates:

```
lib/prismatic/credo/check/session_pattern/
├── {pattern_name}.ex          # Check module

apps/prismatic_credo/test/credo/check/session_pattern/
├── {pattern_name}_test.exs    # Test file

.claude/reports/credo-evolution/
├── evolution-report-{date}.md # Evolution report
```

---

## Quality Gates

All generated checks must pass:

1. **Compilation**: `mix compile --warnings-as-errors`
2. **Tests**: `mix test apps/prismatic_credo/`
3. **Credo**: Generated check runs without errors
4. **Integration**: Check integrates with existing system

---

## Safety Guarantees

- **No Breaking Changes**: Generated checks are disabled by default
- **Test Coverage**: Every check has corresponding tests
- **Rollback Ready**: Changes can be reverted via git
- **Dry Run Mode**: Preview before generation

---

## Example Output

```
🧬 Quality Evolution Report

📊 Pattern Analysis:
   ├── Patterns Analyzed: 10
   ├── Checks Needed: 2
   └── Coverage: 80%

🔧 Generated Checks:
   ├── RescueWithoutReraise (32 occurrences)
   └── IgnoredReturnValue (28 occurrences)

📋 Files Created:
   ├── lib/prismatic/credo/check/session_pattern/rescue_without_reraise.ex
   ├── lib/prismatic/credo/check/session_pattern/ignored_return_value.ex
   └── Report: .claude/reports/credo-evolution/evolution-report-2025-12-23.md

✅ Evolution cycle complete!
```

---

## Pre-Commit Integration

The evolution system can be triggered in pre-commit:

```bash
# In .githooks/pre-commit
mix credo.evolve --mode status
```

This ensures the quality evolution system stays current with development patterns.

---

**Classification**: AUTO-EVOLUTION | **Authority**: QUALITY ENFORCEMENT
**Domain**: Meta-Evolution | **Integration**: AIAD + Credo + Session Analysis

*Automatic quality tooling evolution based on real development patterns. Part of the AIAD auto-evolution ecosystem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
