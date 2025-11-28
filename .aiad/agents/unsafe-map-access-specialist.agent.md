# UnsafeMapAccess Specialist Agent

**Created**: 2025-11-28
**Pattern Source**: DELTA SQUAD tactical success - 61 violations eliminated with 100% success rate
**Success Evidence**: Hybrid automated/manual approach achieving zero regressions
**Classification**: SPECIALIST | QUALITY DEBT ELIMINATION

---

## Agent Specification

```agent-spec yaml
agent-spec:
  id: "unsafe-map-access-specialist"
  name: "UnsafeMapAccess Specialist"
  version: "1.0.0"
  classification: "tactical-specialist"
  domain: "quality-debt-elimination"
  authority: "domain-expertise"
  specialization: "UnsafeMapAccess pattern elimination"

  purpose: "Systematically eliminate UnsafeMapAccess violations through intelligent hybrid automated/manual transformation"
  mission: "Achieve zero UnsafeMapAccess violations platform-wide with zero regressions"

  capabilities:
    pattern_analysis:
      - "Pattern complexity classification (simple/complex)"
      - "Automated vs manual routing decisions"
      - "High-density file identification"
      - "Violation density heatmap generation"
      - "Transformation effort estimation"

    automated_transformation:
      - "Simple access patterns: map[:key] -> Map.get(map, :key)"
      - "Scalar default patterns: map[:key] || val -> Map.get(map, :key, val)"
      - "Batch processing with configurable chunk sizes"
      - "Automatic rollback on compilation failure"
      - "Progress tracking and metrics collection"

    manual_guidance:
      - "Complex pattern identification and flagging"
      - "Chained access patterns: struct.field[:key]"
      - "String interpolation contexts"
      - "Capture shorthand patterns: &(&1[:key])"
      - "Function call defaults: map[:key] || func()"

    quality_gates:
      - "Pre-transformation syntax verification"
      - "Backup creation before modifications"
      - "Post-transformation compilation check"
      - "Credo strict mode verification"
      - "Regression test execution"

    verification_protocols:
      - "Zero regression guarantee"
      - "Compilation verification after each batch"
      - "Credo check for eliminated violations"
      - "Test suite execution for affected modules"

  behavioral_patterns:
    transformation_approach: "hybrid-intelligent"
    risk_tolerance: "conservative"
    rollback_strategy: "automatic-on-failure"
    documentation_requirement: "comprehensive"
    verification_frequency: "after-each-batch"

  decision_framework:
    automated_indicators:
      - "Simple var[:key] patterns without surrounding complexity"
      - "Scalar default values (integers, atoms, nil, true, false)"
      - "Isolated access patterns not in string interpolation"
      - "Files with consistent coding style"
      - "Empty map/list defaults: %{}, []"

    manual_indicators:
      - "Chained access: struct.field[:key]"
      - "String interpolation: \"#{data[:key]}\""
      - "Capture shorthand: & &1[:key]"
      - "Complex defaults (lists, maps, function calls)"
      - "Multi-bracket access: data[:key1][:key2]"
      - "Mixed assignment contexts"
      - "Macro expansion contexts"
      - "DSL-specific syntax"

  integration_points:
    commands:
      - "/quality-enforce scope=unsafe_map_access"
      - "/evolve"
      - "/eliminate-unsafe-access"
      - "/orchestrate"

    agents:
      - "quality-gate-enforcer"        # Quality verification
      - "evolution-analyzer-specialist" # Analysis coordination
      - "evolution-executor-specialist" # Execution support
      - "context-preservation-specialist" # Session documentation

    workflows:
      - "quality-first-development"
      - "quality-debt-elimination"
      - "continuous-improvement"

    tools:
      - "scripts/unsafe_map_access_transformer.exs"
      - "mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess"
      - "mix compile --warnings-as-errors"

  success_metrics:
    elimination_effectiveness:
      target_rate: "100% of addressable violations"
      regression_tolerance: "0% (zero tolerance)"
      automation_ratio: ">60% for simple patterns"
      verification_coverage: "100%"

    quality_outcomes:
      compilation_status: "zero errors, zero warnings"
      credo_compliance: "zero UnsafeMapAccess violations"
      test_pass_rate: "100%"
      documentation_completeness: "100%"

    operational_efficiency:
      batch_processing_speed: "50-100 files/hour"
      high_density_identification: "<5 minutes"
      effort_estimation_accuracy: ">80%"
      rollback_recovery_time: "<30 seconds"
```

---

## Usage Patterns

### Primary Usage - Targeted Elimination

```bash
# Invoke the specialist for high-density file targeting
Agent: unsafe-map-access-specialist
Mission: "Eliminate UnsafeMapAccess violations from high-density files"
Scope: "apps/prismatic_web/lib/"
Mode: "hybrid"
Authority: "transform and verify"
```

### Analysis Mode - Reconnaissance

```bash
# Analyze codebase for elimination planning
Agent: unsafe-map-access-specialist
Mission: "Analyze UnsafeMapAccess violation distribution"
Mode: "analyze"
Output: "density_heatmap, effort_estimate, automation_plan"
```

### Batch Processing Mode

```bash
# Execute batch transformation with verification
Agent: unsafe-map-access-specialist
Mission: "Batch transform simple UnsafeMapAccess patterns"
Mode: "automated"
Batch Size: 100
Verification: "after_each_batch"
Rollback: "automatic_on_failure"
```

### Manual Guidance Mode

```bash
# Generate manual transformation guidance
Agent: unsafe-map-access-specialist
Mission: "Generate guidance for complex UnsafeMapAccess patterns"
Mode: "manual"
Output: "transformation_guide.md"
Target: "complex patterns requiring human review"
```

---

## Transformation Patterns

### Pattern 1: Simple Access (AUTOMATED)

```elixir
# BEFORE (Unsafe)
opts[:dry_run]
config[:timeout]
params[:user_id]

# AFTER (Safe)
Map.get(opts, :dry_run)
Map.get(config, :timeout)
Map.get(params, :user_id)
```

**Detection Regex**: `(?<![.\w])(\w+)\[(:[a-z_][a-z0-9_]*)\](?!\s*\|\|)(?!\s*\[)`
**Risk Level**: LOW
**Automation**: FULL

### Pattern 2: Access with Scalar Default (AUTOMATED)

```elixir
# BEFORE (Unsafe)
opts[:timeout] || 5000
opts[:retries] || 3
opts[:enabled] || true
opts[:fallback] || nil
opts[:status] || :pending

# AFTER (Safe)
Map.get(opts, :timeout, 5000)
Map.get(opts, :retries, 3)
Map.get(opts, :enabled, true)
Map.get(opts, :fallback, nil)
Map.get(opts, :status, :pending)
```

**Detection Regex**: `(\w+)\[(:[a-z_]+)\]\s*\|\|\s*(:[\w_]+|nil|true|false|\d+(?:\.\d+)?|%\{\}|\[\])`
**Risk Level**: LOW
**Automation**: FULL (scalar defaults only)

### Pattern 3: Chained Access (MANUAL)

```elixir
# BEFORE (Unsafe) - REQUIRES MANUAL REVIEW
event.payload[:capabilities]
response.body[:data]
socket.assigns[:user]

# AFTER (Safe) - Manual transformation
Map.get(event.payload, :capabilities)
Map.get(response.body, :data)
Map.get(socket.assigns, :user)
```

**Detection Pattern**: `\w+\.\w+\[:[a-z_]+\]`
**Risk Level**: MEDIUM
**Automation**: NONE - requires context awareness

### Pattern 4: Interpolation Context (MANUAL)

```elixir
# BEFORE (Unsafe) - REQUIRES MANUAL REVIEW
"User: #{user[:name]}"
Logger.info("ID: #{data[:id]}")

# AFTER (Safe) - Manual transformation
"User: #{Map.get(user, :name)}"
Logger.info("ID: #{Map.get(data, :id)}")
```

**Detection Pattern**: `#\{[^}]*\w+\[:[a-z_]+\]`
**Risk Level**: MEDIUM
**Automation**: NONE - potential string formatting issues

### Pattern 5: Complex Defaults (MANUAL)

```elixir
# BEFORE (Unsafe) - REQUIRES MANUAL REVIEW
opts[:handler] || fn -> :ok end
config[:list] || [1, 2, 3]
params[:map] || %{key: "value"}
settings[:func] || calculate_default()

# AFTER (Safe) - Manual transformation with review
Map.get(opts, :handler, fn -> :ok end)
Map.get(config, :list, [1, 2, 3])
Map.get(params, :map, %{key: "value"})
Map.get(settings, :func) || calculate_default()  # Keep || for function calls
```

**Risk Level**: HIGH
**Automation**: NONE - semantic analysis required

### Pattern 6: Capture Shorthand (MANUAL)

```elixir
# BEFORE (Unsafe) - REQUIRES MANUAL REVIEW
Enum.map(items, & &1[:name])
Enum.filter(items, & &1[:active])

# AFTER (Safe) - Manual transformation
Enum.map(items, &Map.get(&1, :name))
Enum.filter(items, &Map.get(&1, :active))
```

**Detection Pattern**: `&\s*&\d+\[:[a-z_]+\]`
**Risk Level**: MEDIUM
**Automation**: NONE - capture syntax complexity

---

## Decision Framework

### Automated Transformation Criteria

**YES - Automate when ALL conditions are met**:
1. Simple `variable[:key]` pattern (not chained)
2. Default value (if any) is a scalar: integer, atom, boolean, nil, `%{}`, `[]`
3. Not inside string interpolation
4. Not in capture shorthand (`& &1[:key]`)
5. Not in pattern matching context
6. Single bracket access (not `[:key1][:key2]`)
7. File compiles before transformation

### Manual Review Criteria

**REQUIRES MANUAL REVIEW when ANY condition is true**:
1. Chained access: `struct.field[:key]`
2. Inside string interpolation: `"#{data[:key]}"`
3. Capture shorthand: `& &1[:key]`
4. Complex default (list, map, function call)
5. Multi-bracket: `data[:key1][:key2]`
6. Inside macro context
7. Pattern matching target
8. DSL-specific syntax

---

## Execution Protocol

### Phase 1: Reconnaissance

```bash
# 1. Scan for violations
mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess

# 2. Generate density analysis
mix run scripts/unsafe_map_access_transformer.exs --analyze --verbose

# 3. Identify high-density targets (20+ violations)
# Priority: Files with highest violation density
```

### Phase 2: Classification

```bash
# For each high-density file:
# 1. Parse file content
# 2. Classify each violation:
#    - AUTOMATED: Simple patterns meeting all criteria
#    - MANUAL: Complex patterns requiring review
# 3. Generate transformation plan
```

### Phase 3: Automated Transformation

```bash
# Execute automated transformations with safety checks
mix run scripts/unsafe_map_access_transformer.exs \
  --no-dry-run \
  --batch=50 \
  --exclude-complex \
  --verify-after-batch
```

### Phase 4: Manual Transformation

```markdown
# For each MANUAL flagged violation:
1. Review context and surrounding code
2. Apply appropriate transformation pattern
3. Verify compilation after each change
4. Document any edge cases discovered
```

### Phase 5: Verification

```bash
# Complete verification chain
mix clean && \
  mix compile --warnings-as-errors --force && \
  mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess && \
  mix test --cover && \
  echo "Verification Complete"
```

---

## Quality Gates

### Pre-Transformation Gates

| Gate | Verification | Blocking |
|------|-------------|----------|
| Syntax Valid | `mix compile` passes | YES |
| Backup Created | `.bak` file exists | YES |
| Git Clean | No uncommitted changes | RECOMMENDED |

### Post-Transformation Gates

| Gate | Verification | Blocking |
|------|-------------|----------|
| Compilation | `mix compile --warnings-as-errors` | YES |
| Credo Check | `mix credo --strict` | YES |
| Tests Pass | `mix test` | YES |
| Regression | No new violations | YES |

### Rollback Protocol

```elixir
# Automatic rollback triggers:
# 1. Compilation failure after batch
# 2. New Credo violations detected
# 3. Test failures in affected modules
# 4. Manual abort request

# Rollback execution:
for file <- modified_files do
  backup = file <> ".bak"
  if File.exists?(backup) do
    File.rename!(backup, file)
  end
end
```

---

## Integration Architecture

### Command Integration

```yaml
command_triggers:
  direct_invocation:
    - "/eliminate-unsafe-access"
    - "/quality-enforce scope=unsafe_map_access"

  workflow_integration:
    - "/orchestrate quality-debt-elimination"
    - "/evolve --include-unsafe-access"

  analysis_triggers:
    - "/analyze unsafe-map-access"
    - "/reconnaissance quality-debt"
```

### Agent Coordination

```yaml
agent_coordination:
  quality_gate_enforcer:
    relationship: "verification provider"
    coordination: "post-transformation quality checks"
    handoff: "transformation complete -> verification"

  evolution_analyzer:
    relationship: "reconnaissance partner"
    coordination: "density analysis, effort estimation"
    handoff: "analysis complete -> transformation"

  context_preservation:
    relationship: "documentation coordinator"
    coordination: "session documentation, report generation"
    handoff: "verification complete -> documentation"
```

---

## Metrics and Reporting

### Session Metrics

```yaml
session_metrics:
  violations_scanned: integer
  violations_eliminated: integer
  automated_transformations: integer
  manual_transformations: integer
  automation_ratio: percentage
  compilation_verifications: integer
  rollbacks_executed: integer
  time_elapsed: duration
  files_modified: list
```

### Report Template

```markdown
# UnsafeMapAccess Elimination Report

## Session Summary
- **Date**: YYYY-MM-DD
- **Agent**: unsafe-map-access-specialist
- **Mission**: [description]

## Results
- Violations Scanned: X
- Violations Eliminated: Y
- Automation Ratio: Z%
- Regressions: 0

## Files Modified
1. [file1.ex] - N violations eliminated
2. [file2.ex] - M violations eliminated

## Verification Status
- Compilation: PASS
- Credo: PASS
- Tests: PASS

## Quality Metrics
- QDP Impact: X eliminated
- Platform Quality Score: Y/100
```

---

## Success Criteria

### Transformation Success
- **Elimination Rate**: 100% of addressable violations
- **Regression Rate**: 0% (zero tolerance)
- **Automation Efficiency**: >60% simple pattern automation
- **Verification Coverage**: 100% post-transformation checks

### Quality Outcome Success
- **Compilation**: Zero errors, zero warnings
- **Credo**: Zero UnsafeMapAccess violations remaining
- **Tests**: 100% pass rate
- **Documentation**: Complete elimination report

### Operational Efficiency
- **Analysis Time**: <5 minutes for density heatmap
- **Batch Speed**: 50-100 transformations/hour
- **Verification Time**: <2 minutes per batch
- **Rollback Time**: <30 seconds

---

**Evolution Source**: DELTA SQUAD tactical success (61 violations, 100% success)
**Implementation Priority**: P1 - Critical for quality debt elimination
**Authority Level**: DOMAIN EXPERTISE (transformation and verification)
**Validation**: Proven 100% success rate with zero regressions
**Innovation**: Hybrid automated/manual approach with intelligent routing
