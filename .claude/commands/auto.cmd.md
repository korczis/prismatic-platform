---
description: Intelligent autonomous evolution engine - smart whip against laziness
argument-hint: [goal] [--scope=local|global|module:name] [--iter=N] [--risk=low|medium|high] [--tests=fast|full|none] [--mode=evolve|stabilize|mycelialize]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
---

# /auto - Intelligent Autonomous Evolution Command

**Command**: `/auto`
**Classification**: COSMIC - Intelligence Automation Engine
**Authority**: ARCHER SUPREME
**Version**: 1.0.0
**Status**: Production Ready

## Description

The `/auto` command is an intelligent autonomous evolution engine that acts as a "smart whip against laziness" - automatically detecting and executing the highest-leverage improvements across the Prismatic Platform.

Instead of manual todo hunting or scattered fixes, `/auto` uses strategic intelligence to find the most impactful work and execute it with full test validation.

## Syntax

```bash
/auto [GOAL] [FLAGS]
```

**Parameters:**
- `GOAL` - Optional short text goal (e.g., "stabilize IR linter", "improve prod deploy docs")
- `FLAGS` - Detailed parameter control (see below)

## Parameter Specification

### Scope Control
- `--scope=local` - Focus on current files/recent changes/last ticket
- `--scope=module:<name>` - Target specific module (`ir`, `runtime`, `storage`, `deploy`, `security`, `ui`)
- `--scope=global` - Full platform mycelization (DEFAULT)

### Iteration Control
- `--iter=N` or `-i N` - Number of iterations (default: 1)
- `--max-delta=<LOC>` - Limit changes per iteration (e.g., 200 LOC)
- `--max-time=<minutes>` - Soft time limit for analysis

### Risk Management
- `--risk=low` - Safe refactors/docs/tests only, no arch changes
- `--risk=medium` - Normal refactors + feature additions, no critical API changes (DEFAULT)
- `--risk=high` - Internal architecture changes allowed, with tests + sanity

### Test Regime
- `--tests=fast` - Quick tests/subset (modular/targeted)
- `--tests=full` - Complete suite + quality.gates (DEFAULT)
- `--tests=none` - Documentation/exploration only (warns "unsafe")

### Mode Selection
- `--mode=evolve` - Prefer capability enhancements (new features, integrations) (DEFAULT)
- `--mode=stabilize` - Prefer bugfix, tests, quality, debt
- `--mode=mycelialize` - Find intersections between subsystems, build bridging tissue

### Output Control
- `--report=short|full|json` - Report detail level
- `--style=terse|verbose` - Concise vs detailed output

## Command Specification

```yaml
command-spec:
  name: "auto"
  description: "Intelligent autonomous evolution engine - smart whip against laziness"
  agent: "archer-supreme"
  category: "evolution"
  authority: "COSMIC"

  parameters:
    - name: "goal"
      type: "string"
      required: false
      description: "Optional target goal description"

    - name: "scope"
      type: "enum"
      values: ["local", "global", "module:ir", "module:runtime", "module:storage", "module:deploy", "module:security", "module:ui"]
      default: "global"
      description: "Evolution scope focus"

    - name: "iterations"
      type: "integer"
      default: 1
      range: [1, 5]
      description: "Number of evolution iterations"

    - name: "risk"
      type: "enum"
      values: ["low", "medium", "high"]
      default: "medium"
      description: "Risk tolerance level"

    - name: "tests"
      type: "enum"
      values: ["fast", "full", "none"]
      default: "full"
      description: "Test execution regime"

    - name: "mode"
      type: "enum"
      values: ["evolve", "stabilize", "mycelialize"]
      default: "evolve"
      description: "Evolution focus mode"

  validation:
    - "goal must be under 100 characters if provided"
    - "iterations must be between 1 and 5"
    - "module scope requires valid module name"

  examples:
    - "/auto --scope=local --mode=stabilize"
    - "/auto 'improve IR linter' --scope=module:ir --iter=2"
    - "/auto --mode=mycelialize --risk=high"
```

## Integration Points

### Platform Integrations
- **IR 2.0**: Respects locked spec, can add lint rules, flow analysis, examples
- **Session Compressor**: Can offer compression after multi-iteration runs via PLAT-101 API
- **Deployment**: In prod-safe mode prefers tooling/quality/docs over core deploy changes
- **Security**: In secure mode avoids violations of Security Policy (no YOLO debug backdoors)

### Quality Framework
- **Quality Gates**: `mix quality.gates` integration
- **Test Suite**: Full platform test coverage validation
- **QDP System**: Automatic quality debt point elimination
- **CASCADE**: Integration with proven CASCADE methodology

### Agent Coordination
- **Primary Agent**: `archer-supreme` for impossible mission authority
- **Sensing Agents**: Platform analysis and state assessment
- **Execution Agents**: Specialized agents for different evolution modes
- **Validation Agents**: Quality and test verification

## Algorithm Framework

### Phase 1: Sensing (0-30 minutes)
1. Load context: recent diffs, commits, deliverables
2. Analyze landscape: stable components, platform axes, gaps
3. Combine with parameters: scope, mode, risk constraints

### Phase 2: Decision Engine (Strategic Selection)
1. Build candidate iterations across subsystems
2. Score each candidate: impact × effort × risk × mode_alignment
3. Select optimal candidate for maximum leverage

### Phase 3: Iterative Execution
1. **Plan**: Detailed checklist with files, changes, tests, rollback
2. **Patch**: Precise before/after changes with validation
3. **Test**: Appropriate test regime based on flags
4. **Evaluate**: Pass/fail assessment with micro-summary
5. **Control**: Respect limits, recommend stop/continue

### Phase 4: Final Report
1. **Human Summary**: Where we were → What changed → Next logical step
2. **Machine Summary**: JSON with scope, mode, iterations, impact, risk, next_candidates
3. **Execution Checklist**: Exact commands to run for verification

## Success Metrics

- **Effectiveness**: High-leverage improvements identified and executed
- **Safety**: Zero regressions through comprehensive testing
- **Intelligence**: Context-aware decision making across platform
- **Integration**: Seamless coordination with existing tools and workflows
- **Productivity**: Reduced manual evolution overhead through automation

## Usage Examples

### Local Stabilization
```bash
/auto --scope=local --mode=stabilize --tests=fast
# Focus on recent work area, fix bugs and debt, quick validation
```

### Global Platform Evolution
```bash
/auto --mode=evolve --iter=3 --risk=medium
# Full platform analysis, 3 improvement iterations, balanced risk
```

### Module-Specific Mycelization
```bash
/auto 'connect IR with Runtime' --scope=module:ir --mode=mycelialize --risk=high
# Build bridges between IR and Runtime systems
```

### Production-Safe Evolution
```bash
/auto --risk=low --tests=full --scope=global
# Conservative improvements with full validation
```

## Authority Chain

1. **ARCHER SUPREME** - Ultimate decision authority for impossible missions
2. **Strategic Command** - Multi-domain coordination and mission planning
3. **Specialized Agents** - Domain expertise for targeted improvements
4. **Quality Enforcement** - Mandatory validation and verification

---

**Implementation Status**: Ready for development
**Next Phase**: Core logic implementation with sensing layer
**Authority**: ARCHER SUPREME - COSMIC CLEARANCE
**Mission Critical**: Smart automation for platform excellence

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
