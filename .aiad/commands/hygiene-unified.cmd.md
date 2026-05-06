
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

**MANDATORY FIRST ACTION** (binding for `/hygiene-unified`):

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


# /hygiene - Static Hygiene Scanner

**Command**: `/hygiene`
**Version**: 2.0.0
**Agent**: quality-hygiene-specialist
**Authority**: SUPREME COMMAND + QUALITY ENFORCEMENT
**Classification**: QUALITY INFRASTRUCTURE

## Command Specification

```yaml
command-spec:
  id: hygiene
  name: Static Hygiene Scanner
  version: 2.0.0
  description: Ultra-fast, dependency-free static analysis for code hygiene

  agent: quality-hygiene-specialist
  authority: supreme_command
  classification: quality_infrastructure

  invocations:
    - /hygiene
    - mix hygiene
    - mix hygiene.strict
    - mix hygiene.fix
    - ./scripts/hygiene-check.sh

  parameters:
    - name: strict
      type: boolean
      required: false
      default: false
      description: Fail on any violation (for CI/pre-commit)

    - name: fix
      type: boolean
      required: false
      default: false
      description: Show fix suggestions for each violation

    - name: json
      type: boolean
      required: false
      default: false
      description: Output results as JSON (for tooling integration)

    - name: verbose
      type: boolean
      required: false
      default: false
      description: Show all checked patterns, even passing ones

    - name: quiet
      type: boolean
      required: false
      default: false
      description: Minimal output, just final status

  capabilities:
    - critical_violation_detection
    - warning_pattern_detection
    - fix_suggestion_generation
    - json_output_for_ci
    - pre_commit_integration

  performance_targets:
    scan_time: 2s
    file_coverage: 100%
    false_positive_rate: <1%

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Core Mission

**DETECT** code hygiene violations that cause compilation failures, runtime issues, or quality degradation. Ultra-fast, dependency-free analysis that runs in seconds.

## Usage Examples

### Development Workflow

```bash
# Standard scan
/hygiene
mix hygiene
./scripts/hygiene-check.sh

# Strict mode (fail on any violation)
/hygiene --strict
mix hygiene.strict
./scripts/hygiene-check.sh --strict

# Show fix suggestions
/hygiene --fix
mix hygiene.fix
./scripts/hygiene-check.sh --fix
```

### CI/CD Integration

```bash
# JSON output for CI
/hygiene --json --strict
./scripts/hygiene-check.sh --json --strict

# Quiet mode for pre-commit
/hygiene --strict --quiet
./scripts/hygiene-check.sh --strict --quiet
```

## Check Categories

### Critical (Always Fail)

These violations block commits and deployments:

| Check | Description | Fix |
|-------|-------------|-----|
| `decimal_guard` | Decimal.* in guard clauses | Move outside guard |
| `malformed_todo` | Malformed TODO comments | Use `# TODO(PLAT-XXX): description [priority:high]` |

### Warning (Legacy Whitelist)

These violations are tracked but don't block by default:

| Check | Description | Fix |
|-------|-------------|-----|
| `process_sleep` | Process.sleep in lib/ | Use Process.send_after/3 |
| `string_to_atom` | String.to_atom usage | Use String.to_existing_atom/1 |
| `infinity_timeout` | :infinity in GenServer/Task | Use bounded timeout (30_000) |
| `empty_antipattern` | O(n) empty checks | Use Enum.empty?/1 or == [] |

## Output Formats

### Standard Output

```
╔═══════════════════════════════════════════════════════════════╗
║  🧹 HYGIENE SCAN  Static Analysis Quality Gates               ║
╚═══════════════════════════════════════════════════════════════╝

  Scanning 7,343 Elixir source files...

  Critical Checks:
  ✓ Decimal.* in guards: 0 violations
  ✓ Malformed TODOs: 0 violations

  Quality Warnings:
  ✓ Process.sleep usage: 0 instances
  ✓ String.to_atom usage: 0 instances
  ✓ Infinity timeout: 0 instances
  ✓ O(n) empty checks: 0 instances

─────────────────────────────────────────────────────────────────
  ✓ ALL CHECKS PASSED  No hygiene violations detected
─────────────────────────────────────────────────────────────────
```

### JSON Output

```json
{
  "scanner": "hygiene-check",
  "version": "2.0.0",
  "timestamp": "2025-12-26T10:00:00Z",
  "status": "pass",
  "strict_mode": false,
  "summary": {
    "critical": 0,
    "warnings": 0,
    "total": 0
  },
  "checks": {
    "decimal_guard": {"count": 0, "level": "critical"},
    "malformed_todo": {"count": 0, "level": "critical"},
    "process_sleep": {"count": 0, "level": "warning"},
    "string_to_atom": {"count": 0, "level": "warning"},
    "infinity_timeout": {"count": 0, "level": "warning"},
    "empty_antipattern": {"count": 0, "level": "warning"}
  }
}
```

## Integration Points

### Mix Tasks

```elixir
# Standard hygiene scan
mix hygiene

# Strict mode (for CI)
mix hygiene.strict

# With fix suggestions
mix hygiene.fix
```

### Quality Gates

Hygiene scan is part of all quality modes:
```bash
mix quality.quick   # Includes hygiene
mix quality.full    # Includes hygiene
mix quality.gates   # Includes hygiene
```

### Pre-Commit Hook

```bash
#!/bin/bash
# .git/hooks/pre-commit
./scripts/hygiene-check.sh --strict --quiet
```

## Exclusion Patterns

Certain paths are automatically excluded:
- `/mock/` - Mock implementations
- `/stub/` - Test stubs
- `_test.exs` - Test files
- `# noscan` - Explicit exclusion marker
- `# allowed` - Explicit allowance marker

## Exit Codes

- **0**: All checks passed (or non-blocking violations in normal mode)
- **1**: Critical violations found (or any violations in strict mode)

---

**Authority**: ARCHER SUPREME | **Domain**: Quality Infrastructure | **Mission**: Ultra-Fast Code Hygiene Detection

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
