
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

**MANDATORY FIRST ACTION** (binding for `/quality-hbfs`):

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


# /quality-hbfs - HBFS Quality Enforcement Command

| Attribute | Value |
|-----------|-------|
| **Classification** | QUALITY OPERATIONAL |
| **Operational Authority** | ARCHER SUPREME Quality Enforcement |
| **Mission Type** | Harder, Better, Faster, Stronger Assessment |
| **Auto-Routing** | quality-enforcement-commander |
| **Execution Model** | PARALLEL VALIDATION |

HBFS (Harder, Better, Faster, Stronger) quality assessment command for comprehensive code quality enforcement with progressive improvement tracking.

## Command Specification

```yaml
command-spec:
  id: "quality-hbfs"
  name: "HBFS Quality Assessment"
  version: "1.0.0"
  category: "quality"
  priority: "P1-HIGH"

  parameters:
    - name: "mode"
      type: "string"
      required: false
      default: "full"
      enum: ["full", "quick", "compare", "baseline"]
      description: "Assessment mode"

    - name: "verbose"
      type: "boolean"
      required: false
      default: false
      description: "Show detailed output"

    - name: "json"
      type: "boolean"
      required: false
      default: false
      description: "Output as JSON"

  routing:
    primary_agent: "quality-enforcement-commander"
    fallback_agent: "supreme-coordinator"

  execution:
    timeout_ms: 300000
    parallel: true
    cache_enabled: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Mode** | $1 (full, quick, compare, baseline) |
| **Output** | HBFS Score + Dimension Breakdown |
| **Execution** | Parallel validation with caching |

## Usage

```bash
# Full HBFS assessment
/quality-hbfs

# Quick check (faster, less thorough)
/quality-hbfs quick

# Compare with baseline
/quality-hbfs compare

# Save new baseline
/quality-hbfs baseline

# JSON output for CI/CD
/quality-hbfs full --json
```

## HBFS Dimensions

### 🔒 HARDER (25%)
Zero-tolerance for critical violations:
- `String.to_atom` in production code (-5 points each)
- `Process.sleep` in lib directories (-3 points each)
- Debug code (`dbg`, `IEx.pry`) (-10 points each)
- `IO.inspect` without label (-1 point each)
- Hardcoded credentials patterns (-20 points)

### 📈 BETTER (25%)
Continuous improvement tracking:
- Warning count trend vs baseline
- TODO count trajectory
- Credo issue count delta
- Overall improvement status

### ⚡ FASTER (25%)
Build efficiency metrics:
- Compilation time (target: <30s)
- Test execution time (target: <60s)
- Incremental build capability
- Efficiency rating (excellent/good/fair/slow)

### 💪 STRONGER (25%)
Gate compliance:
- Format check status
- Credo strict mode
- Dialyzer analysis
- Full test suite

## Scoring

**Total HBFS Score = (HARDER × 0.25) + (BETTER × 0.25) + (FASTER × 0.25) + (STRONGER × 0.25)**

| Score Range | Status | Exit Code |
|-------------|--------|-----------|
| 90-100 | 🏆 EXCELLENT | 0 |
| 80-89 | ✅ GOOD | 0 |
| 60-79 | ⚠️ NEEDS WORK | 1 |
| 0-59 | ❌ CRITICAL | 2 |

## Command Workflow

```
USER INPUT (/quality-hbfs [mode] [options])
    |
PHASE 1: INITIALIZATION
    |-- Parse mode: $1 (full|quick|compare|baseline)
    |-- Load HBFS state from .claude/hbfs-state/
    |-- Initialize parallel validation engine
    |
PHASE 2: HARDER ASSESSMENT
    |-- Scan for String.to_atom violations
    |-- Scan for Process.sleep violations
    |-- Scan for debug code
    |-- Scan for IO.inspect without labels
    |-- Calculate HARDER score
    |
PHASE 3: BETTER ASSESSMENT (parallel)
    |-- Load baseline metrics
    |-- Count current compile warnings
    |-- Count current TODOs
    |-- Count current Credo issues
    |-- Calculate deltas and trends
    |-- Calculate BETTER score
    |
PHASE 4: FASTER ASSESSMENT (parallel)
    |-- Time compilation
    |-- Time test execution
    |-- Calculate efficiency rating
    |-- Calculate FASTER score
    |
PHASE 5: STRONGER ASSESSMENT (parallel)
    |-- Run format check
    |-- Run Credo (mode-dependent strictness)
    |-- Run Dialyzer (skip in quick mode)
    |-- Run test suite
    |-- Calculate STRONGER score
    |
PHASE 6: SCORING & REPORTING
    |-- Calculate weighted total score
    |-- Compare with baseline if requested
    |-- Save baseline if requested
    |-- Output results (formatted or JSON)
    |
EXIT (code based on score)
```

## Mix Task Integration

```bash
# Direct Mix task execution
mix quality.hbfs
mix quality.hbfs --quick
mix quality.hbfs --verbose
mix quality.hbfs --save-baseline
mix quality.hbfs --compare
mix quality.hbfs --json
```

## Pre-Commit Integration

HBFS automatically integrates with git pre-commit hooks:

```bash
# Install HBFS enforcement
./scripts/setup-hbfs.sh

# Pre-commit hook behavior:
# - HARDER: Block on critical violations
# - BETTER: Block on quality regression
# - FASTER: Parallel validation
# - STRONGER: All compound gates must pass
```

## Pre-Push Integration

Full quality gates run before push:

```bash
# Pre-push enforces:
# - Full quality.gates execution
# - Minimum score threshold (60 normal, 80 protected branches)
# - Complete test suite
# - All compilation warnings addressed
```

## State Management

HBFS maintains state in `.claude/hbfs-state/`:

```
.claude/hbfs-state/
├── quality-baseline.json    # Baseline metrics
├── session-YYYY-MM-DD.json  # Session tracking
├── push-history.log         # Push event log
├── validation-cache.json    # Validation cache
└── .format_result           # Temp files
```

## CI/CD Integration

```yaml
# Example GitLab CI job
hbfs-quality:
  stage: quality
  script:
    - mix quality.hbfs --json > hbfs-report.json
    - cat hbfs-report.json
  artifacts:
    reports:
      metrics: hbfs-report.json
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
```

## Output Examples

### Formatted Output
```
╔══════════════════════════════════════════════════════════════════╗
║                    HBFS QUALITY ASSESSMENT                       ║
║         Harder • Better • Faster • Stronger                      ║
╚══════════════════════════════════════════════════════════════════╝

🔒 HARDER: Zero-Tolerance Violations
   Score: 95/100
   String.to_atom: 1
   Process.sleep: 0
   Debug code: 0
   IO.inspect: 0

📈 BETTER: Improvement Tracking
   Score: 100/100
   Warnings: 48 (Δ-10)
   TODOs: 15 (Δ-3)
   Credo: 5 (Δ-2)
   Improving: ✓ Yes

⚡ FASTER: Build Efficiency
   Score: 85/100
   Compile time: 25.3s
   Test time: 45.2s
   Efficiency: good

💪 STRONGER: Gate Compliance
   Score: 75/100
   Gates passing: 3/4
   ✓ format
   ✓ credo
   ✗ dialyzer
   ✓ tests

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

   HBFS TOTAL SCORE: 89/100 ✅ GOOD
   Duration: 72.5s
```

### JSON Output
```json
{
  "hbfs_version": "1.0.0",
  "timestamp": "2025-12-06T10:30:00Z",
  "duration_ms": 72500,
  "total_score": 89,
  "scores": {
    "harder": 95,
    "better": 100,
    "faster": 85,
    "stronger": 75
  },
  "results": {
    "harder": {
      "string_to_atom": 1,
      "process_sleep": 0,
      "debug_code": 0,
      "io_inspect": 0
    },
    "better": {
      "warnings": {"current": 48, "baseline": 58, "delta": -10},
      "todos": {"current": 15, "baseline": 18, "delta": -3},
      "credo": {"current": 5, "baseline": 7, "delta": -2},
      "improving": true
    },
    "faster": {
      "compile_time_ms": 25300,
      "test_time_ms": 45200,
      "efficiency_rating": "good"
    },
    "stronger": {
      "gates": [
        ["format", true],
        ["credo", true],
        ["dialyzer", false],
        ["tests", true]
      ],
      "passing": 3,
      "total": 4
    }
  }
}
```

---

**HBFS PHILOSOPHY**: Quality is not a destination but a continuous journey. Every commit should be HARDER on violations, BETTER than before, FASTER in validation, and STRONGER in compliance. The mycelial network propagates these patterns across the entire codebase, ensuring consistent quality evolution.

**MYCELIAL INTEGRATION**: HBFS patterns propagate through the `/mycelialize` command, enabling cross-domain quality enforcement and emergent quality behaviors across the platform.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
