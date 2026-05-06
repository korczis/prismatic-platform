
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

**MANDATORY FIRST ACTION** (binding for `/cascade`):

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


# /cascade - CASCADE Quality Scanner Command

**Command**: `/cascade`
**Version**: 2.1.0 (Working Implementation - 2026-01-21)
**Agent**: `cascade-quality-specialist.agent.md`
**Authority**: Tactical Quality Expert
**Domain**: Quality Assurance + Pattern Elimination
**Classification**: Zero-Regression Quality Improvement

## Quick Start (New v2.1 Implementation)

```bash
# Scan entire codebase for quality violations
mix cascade.scan

# Scan with summary only
mix cascade.scan --summary

# Critical violations only
mix cascade.scan --critical --min-confidence 0.90

# Auto-fix high-confidence violations
mix cascade.fix

# Preview fixes without applying
mix cascade.fix --dry-run

# Interactive fix review
mix cascade.fix --interactive

# Install pre-commit hooks
./.githooks/install-cascade-hooks.sh

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Implementation Status (v2.1)

| Component | Status | Location |
|-----------|--------|----------|
| PatternDB | **40 patterns** | `apps/prismatic/lib/prismatic/cascade/pattern_db.ex` |
| Scanner | **Working** | `apps/prismatic/lib/prismatic/cascade/scanner.ex` |
| Fixer | **Working** | `apps/prismatic/lib/prismatic/cascade/fixer.ex` |
| Mix Tasks | **Available** | `mix cascade.scan`, `mix cascade.fix` |
| Pre-commit | **Available** | `.githooks/pre-commit-cascade` |
| Tests | **18 passing** | `test/prismatic/cascade/` |

## 13 Quality Domains Covered

| Domain | Patterns | Severity | Example |
|--------|----------|----------|---------|
| Dialyzer (D1) | 4 | High-Critical | Type mismatches |
| Credo (D2) | 5 | Low-Medium | Code style |
| Compilation (D3) | 5 | Low-Critical | Unused vars |
| DateTime (D4) | 1 | Medium | Precision issues |
| Guards (D5) | 4 | High | Invalid guards |
| @impl (D6) | 4 | Low | Missing @impl |
| Memory (D7) | 2 | **Critical** | String.to_atom |
| Performance (D8) | 6 | Medium-High | O(n) patterns |
| Regression (D9) | 1 | Critical | Breaking changes |
| Timing (D10) | 1 | High | Process.sleep |
| TODO (D11) | 1 | Low | Stale TODOs |
| Typespec (D12) | 4 | Low-Medium | Missing @spec |
| Map Access (D13) | 2 | Medium-High | Unsafe access |

## Command Specification

```yaml
command-spec:
  name: "CASCADE Quality Elimination"
  version: "2.0.0"
  agent: "cascade-quality-specialist"
  description: "Systematic CASCADE elimination of quality debt through targeted pattern strikes with zero-regression guarantee"

  parameters:
    scope:
      type: "string"
      description: "Target scope for CASCADE analysis"
      options: ["apps/", "lib/", "test/", "specific-file-path"]
      required: false
      default: "apps/"

    pattern:
      type: "string"
      description: "Quality debt pattern to target"
      options: ["unsafe_map_access", "string_to_atom", "process_sleep", "guard_violations", "datetime_precision", "all"]
      required: false
      default: "unsafe_map_access"

    operation:
      type: "string"
      description: "CASCADE operation to perform"
      options: ["detect", "plan", "strike", "eliminate", "verify", "report"]
      required: false
      default: "detect"

    safety_level:
      type: "string"
      description: "Safety enforcement level"
      options: ["standard", "strict", "zero_tolerance"]
      required: false
      default: "zero_tolerance"

    min_concentration:
      type: "integer"
      description: "Minimum violation concentration per file"
      required: false
      default: 5

    verify_safety:
      type: "boolean"
      description: "Enforce zero-regression verification"
      required: false
      default: true

  integration:
    aiad_ecosystem: true
    archer_supreme: true
    quality_gates: true
    mycelial_propagation: true

  success_metrics:
    elimination_rate: ">50% per session"
    safety_guarantee: "100% zero regression"
    compilation_safety: "100% zero warnings"
    production_impact: "measurable crash prevention"
```

## Command Operations

### 1. CASCADE Detection (`detect`)

Analyze codebase for CASCADE elimination opportunities:

```bash
# Basic CASCADE opportunity detection
/cascade detect

# Focus on high-concentration files
/cascade detect --min-concentration 8 --scope apps/

# Specific pattern detection
/cascade detect --pattern unsafe_map_access --scope apps/prismatic/

# Multi-pattern analysis
/cascade detect --pattern all --scope apps/ --min-concentration 3
```

**Output Example**:
```
🎯 CASCADE DETECTION RESULTS

Scope: apps/
Pattern: unsafe_map_access
Total Violations: 144

HIGH CONCENTRATION FILES (≥8 violations):
┌─────────────────────────────────────────────────────────┬─────────────┬────────────┐
│ File                                                    │ Violations  │ Priority   │
├─────────────────────────────────────────────────────────┼─────────────┼────────────┤
│ apps/prismatic_ir_pvm/lib/workflow_executor.ex         │ 16          │ CRITICAL   │
│ apps/prismatic/lib/error_ledger/event.ex               │ 15          │ HIGH       │
│ apps/prismatic/test/orchestrator_dag_test.exs          │ 10          │ HIGH       │
│ apps/prismatic/lib/chaos/ledger.ex                     │ 10          │ HIGH       │
│ apps/prismatic/test/mycelial_hub/events_test.exs       │ 12          │ HIGH       │
│ apps/prismatic/lib/mycelial_hub/events.ex              │ 9           │ MEDIUM     │
│ apps/prismatic/lib/modalities/modality.ex              │ 9           │ MEDIUM     │
└─────────────────────────────────────────────────────────┴─────────────┴────────────┘

📊 CASCADE OPPORTUNITY:
  • Total files with ≥5 violations: 15
  • Maximum elimination potential: 88 violations (61%)
  • Estimated runtime crash prevention: 88 points
  • Production impact: MASSIVE stability improvement

🎯 RECOMMENDED ACTION:
  /cascade eliminate --files high_concentration.txt --verify-safety
```

### 2. CASCADE Planning (`plan`)

Generate systematic elimination plan:

```bash
# Generate CASCADE strike plan
/cascade plan --scope apps/ --pattern unsafe_map_access

# Multi-pattern elimination plan
/cascade plan --pattern all --min-concentration 5

# Safety-verified plan
/cascade plan --scope apps/critical/ --safety-level zero_tolerance
```

**Output Example**:
```
🛡️ CASCADE ELIMINATION PLAN

Mission Classification: QUALITY IMPROVEMENT
Safety Level: ZERO_TOLERANCE
Pattern: unsafe_map_access

STRIKE SEQUENCE (8 phases):
┌────────┬─────────────────────────────────────────────────┬─────────────┬─────────────┐
│ Phase  │ Target File                                     │ Violations  │ ETA         │
├────────┼─────────────────────────────────────────────────┼─────────────┼─────────────┤
│ 1      │ workflow_executor.ex                            │ 16          │ 3 min       │
│ 2      │ error_ledger/event.ex                          │ 15          │ 3 min       │
│ 3      │ orchestrator_dag_test.exs                      │ 10          │ 2 min       │
│ 4      │ chaos/ledger.ex                                │ 10          │ 2 min       │
│ 5      │ mycelial_hub/events_test.exs                   │ 12          │ 3 min       │
│ 6      │ mycelial_hub/events.ex                         │ 9           │ 2 min       │
│ 7      │ modalities/modality.ex                         │ 9           │ 2 min       │
│ 8      │ pvm_storage.ex                                 │ 7           │ 2 min       │
└────────┴─────────────────────────────────────────────────┴─────────────┴─────────────┘

⏱️ TOTAL DURATION: 19 minutes
🎯 ELIMINATION TARGET: 88 violations (61% reduction)
🔒 SAFETY GUARANTEE: Zero regression enforcement enabled
✅ VERIFICATION: Post-strike compilation + test safety checks
```

### 3. CASCADE Strike (`strike`)

Execute targeted elimination on specific file:

```bash
# Single file CASCADE strike
/cascade strike apps/prismatic/lib/error_ledger/event.ex --pattern unsafe_map_access

# Strike with verification
/cascade strike workflow_executor.ex --verify-safety

# Multiple pattern strike
/cascade strike chaos/ledger.ex --pattern all --safety-level zero_tolerance
```

**Execution Flow**:
```
🎯 CASCADE STRIKE: error_ledger/event.ex

Pre-Strike Analysis:
  • Pattern: unsafe_map_access
  • Violations detected: 15
  • Safety level: zero_tolerance

Executing Strike:
  ✅ [1/15] Line 224: map["ts"] → Map.get(map, "ts")
  ✅ [2/15] Line 225: map["level"] → Map.get(map, "level")
  ✅ [3/15] Line 226: map["node"] → Map.get(map, "node")
  ... [continuing systematically]
  ✅ [15/15] Line 242: map["pid"] → Map.get(map, "pid")

Safety Verification:
  ✅ Compilation: 0 warnings (PASS)
  ✅ Tests: All passing (PASS)
  ✅ Quality gates: Strict mode (PASS)

🏆 CASCADE STRIKE COMPLETE
  • Violations eliminated: 15 → 0 (100%)
  • Runtime crashes prevented: 15
  • Regression incidents: 0
  • Production safety: ENHANCED
```

### 4. CASCADE Elimination (`eliminate`)

Systematic multi-file elimination:

```bash
# Eliminate all high-concentration files
/cascade eliminate --min-concentration 8 --verify-safety

# Complete pattern elimination
/cascade eliminate --pattern unsafe_map_access --scope apps/

# Batch elimination from file list
/cascade eliminate --files cascade_targets.txt --safety-level zero_tolerance
```

### 5. CASCADE Verification (`verify`)

Post-elimination safety and impact verification:

```bash
# Verify elimination success
/cascade verify --before-count 144 --after-count 56

# Complete safety verification
/cascade verify --safety-level zero_tolerance

# Production readiness verification
/cascade verify --production-ready --crash-prevention
```

### 6. CASCADE Reporting (`report`)

Generate comprehensive elimination report:

```bash
# Generate elimination report
/cascade report --session latest

# Historical comparison report
/cascade report --compare-sessions --timeframe 30d

# Production impact report
/cascade report --impact-analysis --crash-prevention
```

## Safety Guarantees

### Zero-Regression Policy
Every CASCADE operation enforces absolute safety:

```bash
# Mandatory verification after each strike
mix compile --warnings-as-errors --force  # Must pass
mix credo --strict                         # Must pass
mix test                                   # Must pass
mix quality.gates                          # Must pass
```

### Automatic Rollback
If any safety check fails:
```bash
# Automatic rollback triggered
git checkout HEAD -- <modified_files>
echo "CASCADE STRIKE ROLLED BACK - Safety violation detected"
```

### Production Safety
- **Runtime Crash Prevention**: Each elimination prevents specific crash scenarios
- **Defensive Programming**: Systematic application of safe patterns
- **Quality Improvement**: Measurable reduction in technical debt
- **Stability Enhancement**: Improved production reliability

## Integration Examples

### ARCHER SUPREME Coordination
```bash
# ARCHER SUPREME can invoke CASCADE operations
/archer-supreme "Execute CASCADE elimination mission targeting UnsafeMapAccess violations"

# CASCADE reports to ARCHER SUPREME for impossible missions
```

### Quality Gates Integration
```toml
# .aiad/policies/quality.md integration
[quality_gates.cascade]
enabled = true
enforce_zero_regression = true
block_on_violations = true
patterns = ["unsafe_map_access", "string_to_atom", "process_sleep"]
```

### CI/CD Integration
```yaml
# GitLab CI integration
cascade_quality_check:
  script:
    - /cascade detect --min-concentration 3
    - /cascade verify --safety-level strict
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
```

## Historical Success

### ARCHER SUPREME Session (2025-11-30)
**Mission**: Impossible CASCADE elimination of UnsafeMapAccess violations
**Command Used**: `/cascade eliminate --pattern unsafe_map_access --safety-level zero_tolerance`

**Results**:
- **Files Hardened**: 8 production-critical files
- **Violations Eliminated**: 88 (61% of 144 total)
- **Regression Incidents**: 0 (100% safety maintained)
- **Production Impact**: 88 potential crashes prevented
- **Compilation Safety**: 100% zero warnings maintained

**CASCADE Pattern Library Established**:
1. **Simple Map Access**: `map["key"]` → `Map.get(map, "key")`
2. **Default Value**: `map["key"] || default` → `Map.get(map, "key", default)`
3. **Dual Key Support**: Safe atom/string key handling
4. **Test Assertions**: Safe test data access patterns
5. **Nested Access**: Safe nested map navigation

## Evolution Integration

### Mycelial Propagation
CASCADE patterns automatically propagate across domains:
```bash
# Propagate safe patterns
/mycelialize propagate cascade_safe_map_access --from quality --to osint,nabla,catch
```

### MENDEL Genetic Optimization
CASCADE patterns evolve through genetic operations:
```bash
# Genetic optimization of elimination strategies
/mendel genetic --optimize cascade_elimination_patterns --fitness safety_efficiency
```

### Cross-Editor Support
CASCADE operations available across all AIAD-compatible editors:
- **Claude Code**: Native CASCADE command integration
- **Zed**: Real-time CASCADE suggestions
- **Aide**: Automated CASCADE detection
- **Windsurf**: CASCADE pattern recommendations

---

**Classification**: Tactical Quality Expert | **Domain**: Pattern Elimination | **Safety**: Zero-Regression Guarantee

*Systematic quality debt elimination through CASCADE strikes - evolved from ARCHER SUPREME success to provide zero-regression quality improvement with measurable production impact.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
