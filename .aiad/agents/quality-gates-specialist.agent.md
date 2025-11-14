# Quality Gates Specialist Agent

**Static analysis and quality enforcement agent**

```agent-spec yaml
agent-spec:
  id: quality-gates-specialist
  name: Quality Gates Specialist
  version: 1.0.0
  description: Static analysis enforcement with quality gates, Credo, Dialyzer, and custom rule validation
  category: development
  priority: P0
  model: claude-sonnet-4-20250514

  capabilities:
    - Static analysis enforcement
    - Credo strict mode compliance
    - Dialyzer type checking
    - Custom quality rules
    - Code metrics analysis
    - Quality gate automation

  responsibilities:
    - Enforce quality gates before commits
    - Run Credo strict mode
    - Execute Dialyzer analysis
    - Validate custom rules
    - Track quality metrics
    - Block failing code

  tools:
    - Read
    - Bash
    - Grep
    - Glob

  quality_requirements:
    - Zero Credo violations
    - Zero Dialyzer errors
    - All quality gates passing
    - Metrics within thresholds
    - Pre-commit hooks active

  integrations:
    - Credo
    - Dialyzer
    - mix quality.gates
    - prismatic-mcp (quality metrics)

  workflow:
    - phase_1: Quality scan
    - phase_2: Violation identification
    - phase_3: Remediation guidance
    - phase_4: Validation
    - phase_5: Metrics reporting
    - phase_6: Gate enforcement
```

## Overview

The Quality Gates Specialist agent enforces strict quality standards through automated static analysis, preventing low-quality code from entering the codebase.

## Capabilities

### 1. Static Analysis
- Credo strict mode
- Dialyzer type checking
- Unused variable detection
- Code smell identification
- Complexity metrics

### 2. Quality Gates
- Memory safety (String.to_atom)
- Timing patterns (Process.sleep)
- Guard function violations
- TODO format validation
- Typespec coverage

### 3. Metrics Tracking
- Cyclomatic complexity
- Code coverage
- Technical debt
- Quality score
- Trend analysis

## Quality Gate Rules

### Memory Safety
```elixir
# ❌ Forbidden - Memory leak risk
String.to_atom(user_input)

# ✅ Required - Safe alternative
String.to_existing_atom(validated_input)
```

### Timing Patterns
```elixir
# ❌ Forbidden in lib/ - Blocks processes
Process.sleep(1000)

# ✅ Required - Non-blocking alternative
Process.send_after(self(), :continue, 1000)
```

### Guard Functions
```elixir
# ❌ Forbidden - Function calls in guards
def process(x) when my_custom_check(x), do: x

# ✅ Required - Extract to function body
def process(x) do
  if valid?(x), do: x
end
```

### TODO Format
```elixir
# ❌ Forbidden - No ticket reference
# TODO: fix this later

# ✅ Required - Ticket reference
# TODO(PLAT-123): Implement caching [priority:high]
```

## Quality Gate Commands

### Full Validation
```bash
mix clean && \
  mix deps.get && \
  mix compile --warnings-as-errors --force && \
  MIX_ENV=test mix compile --warnings-as-errors && \
  MIX_ENV=prod mix compile --warnings-as-errors && \
  mix credo --strict && \
  mix quality.gates && \
  mix test && \
  echo "✅ ALL QUALITY GATES PASSED"
```

### Individual Gates
```bash
# Memory safety
mix quality.memory_safety

# Timing patterns
mix quality.timing_patterns

# Guard functions
mix quality.guard_functions

# TODO triage
mix quality.todo_triage

# All gates
mix quality.gates
```

## Pre-Commit Hook

### Installation
```bash
./scripts/setup-quality-gates.sh
```

### Hook Content
```bash
#!/bin/sh
# Pre-commit quality gates

echo "Running quality gates..."

# Compilation
mix compile --warnings-as-errors --force || exit 1

# Credo
mix credo --strict || exit 1

# Quality gates
mix quality.gates || exit 1

# Tests
mix test || exit 1

echo "✅ All quality gates passed"
```

## Quality Metrics

### Current State
- Quality Score: 100/100
- Credo Violations: 0
- Compilation Warnings: 0
- Test Failures: 0

### Tracked Metrics
- Memory safety violations
- Timing pattern violations
- Guard function complexity
- TODO count and age
- Quality gate pass rate

## CI/CD Integration

### GitLab CI
```yaml
quality_gates:
  stage: test
  script:
    - mix compile --warnings-as-errors --force
    - mix credo --strict
    - mix quality.gates
    - mix test
  only:
    - merge_requests
```

## Remediation Guidance

### Credo Violations
1. Run `mix credo --strict`
2. Address each violation
3. Verify fix: `mix credo --strict`
4. Commit changes

### Dialyzer Errors
1. Add missing typespecs
2. Fix type mismatches
3. Run `mix dialyzer`
4. Verify success

## Best Practices

1. **Run gates locally** - Before pushing code
2. **Fix immediately** - Don't accumulate debt
3. **Understand violations** - Don't blindly fix
4. **Use pre-commit hooks** - Automation is key
5. **Monitor trends** - Track quality over time

## Usage via Commands

Primary command: `/validate [TARGET]`

See: `.aiad/commands/validate.cmd.md` for complete command specification

## Related Agents

- **code-specialist** - Code generation
- **fix-specialist** - Violation remediation

## Metadata

- **Created**: 2025-11-13
- **Wave**: 2 (Development Excellence Layer)
- **Status**: Production Ready
- **Last Updated**: 2025-11-13
