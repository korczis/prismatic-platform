# /autoheal - Autonomous Self-Healing Command

**Command**: `/autoheal`
**Agent**: `autonomous-healing-commander`
**Category**: automation
**Priority**: critical

## Description

Autonomous self-healing command that continuously detects and repairs issues across the platform without human intervention. Integrates with SEADF EnhancedHealingCoordinator for 5-level healing capabilities with automatic quality restoration.

## Command Specification

```command-spec yaml
command-spec:
  id: "autoheal"
  name: "/autoheal"
  version: "1.0.0"
  agent: "autonomous-healing-commander"

  invocation:
    prefix: "/"
    argument_hint: "[MODE] [OPTIONS]"
    model: "claude-opus-4-5-20251101"
    tools: [Task, Bash, Grep, Glob, Read, Edit, Write]

  parameters:
    - name: "mode"
      position: 1
      required: false
      type: "string"
      values: ["scan", "fix", "continuous", "status", "report"]
      default: "fix"
      description: "Healing operation mode"

  options:
    - name: "--level"
      type: "string"
      values: ["reactive", "predictive", "preventive", "evolutionary", "autonomous"]
      default: "autonomous"
      description: "Healing level (L1-L5)"

    - name: "--scope"
      type: "string"
      values: ["compilation", "tests", "quality", "network", "all"]
      default: "all"
      description: "Scope of healing operations"

    - name: "--cycles"
      type: "integer"
      default: 3
      description: "Number of healing cycles"

    - name: "--dry-run"
      type: "boolean"
      default: false
      description: "Preview healing without applying"

    - name: "--force"
      type: "boolean"
      default: false
      description: "Force healing without confirmation"

    - name: "--verbose"
      type: "boolean"
      default: false
      description: "Verbose output with details"

  metadata:
    category: "automation"
    priority: "critical"
    source: ".aiad/commands/autoheal.cmd.md"
    aiad_version: "1.0.0"
```

## Agent Association

This command invokes the **autonomous-healing-commander** agent, which provides:
- Autonomous issue detection and repair
- Self-healing compilation errors
- Automatic test failure repair
- Quality gate violation fixes
- Mycelial network healing
- Configuration drift correction

## Healing Levels

| Level | Name | Description |
|-------|------|-------------|
| L1 | Reactive | Traditional healing in response to detected issues |
| L2 | Predictive | Healing before issues manifest |
| L3 | Preventive | System hardening to prevent issue categories |
| L4 | Evolutionary | Continuous improvement of healing capabilities |
| L5 | Autonomous | Complete self-management without human intervention (default) |

## Healing Scopes

- **compilation**: Fix compilation errors and warnings
- **tests**: Repair failing tests and test infrastructure
- **quality**: Address quality gate violations (Credo, Dialyzer, etc.)
- **network**: Heal mycelial network connections and propagation
- **all**: Comprehensive healing across all scopes (default)

## Usage Examples

```bash
# Full autonomous healing (default)
/autoheal

# Scan only - detect issues without fixing
/autoheal scan

# Fix with specific scope
/autoheal fix --scope=compilation

# Continuous healing mode
/autoheal continuous --cycles=10

# Check healing status
/autoheal status

# Generate healing report
/autoheal report

# Preview healing actions
/autoheal --dry-run --verbose

# Force healing at L5 autonomous level
/autoheal --level=autonomous --force
```

## Autonomous Healing Workflow

```
/autoheal
    |
    v
PHASE 1: DETECTION
    - Scan for compilation errors
    - Detect test failures
    - Identify quality violations
    - Check mycelial network health
    |
    v
PHASE 2: ANALYSIS
    - Classify issues by severity
    - Determine root causes
    - Calculate fix priorities
    - Identify dependencies
    |
    v
PHASE 3: HEALING
    - Apply compilation fixes
    - Repair test failures
    - Eliminate quality debt
    - Restore network connections
    |
    v
PHASE 4: VERIFICATION
    - Validate all fixes
    - Run quality gates
    - Confirm 100/100 score
    - Update healing metrics
    |
    v
PHASE 5: LEARNING
    - Record healing patterns
    - Update prevention rules
    - Evolve healing strategies
    - Propagate knowledge
```

## Integration Points

- **SEADF EnhancedHealingCoordinator**: Core healing engine
- **Quality Gates**: Validation of healing success
- **Mycelial Network**: Pattern propagation
- **CASCADE Methodology**: Proven fix patterns
- **MCP Blackboard**: Distributed coordination

## Quality Guarantees

- Maintains 100/100 quality score
- Zero regression policy
- Automatic rollback on failures
- Full audit trail of changes
- Test coverage requirements

## Mix Task

The command is backed by `mix autoheal`:

```bash
mix autoheal                    # Full autonomous healing
mix autoheal --scope=quality    # Quality-focused healing
mix autoheal --status           # Show healing status
mix autoheal --dry-run          # Preview mode
```

---

**Migration Information**:
- **Source**: .aiad/commands/autoheal.cmd.md
- **AIAD Version**: 1.0.0
