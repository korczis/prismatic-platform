# Unsafe Map Access Elimination Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Systematic elimination of UnsafeMapAccess violations with intelligent automated/manual routing**

## Machine-Readable Specification

`pipeline-spec yaml id: "unsafe-map-access-elimination" version: "1.0.0" name: "UnsafeMapAccess Elimination Pipeline" description: "Multi-phase pipeline for systematic elimination of bracket map access patterns" steps: - id: "reconnaissance" action: "Scan codebase for UnsafeMapAccess violations and classify complexity" agent: "unsafe-map-access-specialist.v1" inputs: ["apps/**/*.ex", "apps/**/*.exs"] outputs: [".claude/reports/unsafe-map-access/reconnaissance.md"] policies: ["policies/quality.md"] - id: "complexity_classification" action: "Classify violations into automatable vs manual categories" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/reconnaissance.md"] outputs: [".claude/reports/unsafe-map-access/classification.md"] condition: "reconnaissance.success" - id: "high_density_targeting" action: "Identify and prioritize high-density files (20+ violations)" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/classification.md"] outputs: [".claude/reports/unsafe-map-access/targets.md"] condition: "complexity_classification.success" - id: "backup_creation" action: "Create backup files for all targeted files" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/targets.md"] outputs: ["apps/**/*.ex.bak"] condition: "high_density_targeting.success" - id: "automated_transformation" action: "Execute automated transformations on simple patterns" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/targets.md", "apps/**/*.ex"] outputs: ["apps/**/*.ex"] condition: "backup_creation.success" command: "/eliminate-unsafe-access --mode=auto --no-dry-run --batch_size=50 --verify" - id: "batch_verification" action: "Verify compilation after automated batch" agent: "quality-gate-enforcer.v1" inputs: ["apps/**/*.ex"] outputs: [".claude/reports/unsafe-map-access/batch_verification.md"] condition: "automated_transformation.success" gate: "compilation_check" - id: "rollback_on_failure" action: "Restore from backups if compilation fails" agent: "unsafe-map-access-specialist.v1" inputs: ["apps/**/*.ex.bak"] outputs: ["apps/**/*.ex"] condition: "batch_verification.failure" rollback: true - id: "manual_guidance_generation" action: "Generate guidance for complex patterns requiring manual review" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/classification.md"] outputs: [".claude/reports/unsafe-map-access/manual_guidance.md"] condition: "batch_verification.success" command: "/eliminate-unsafe-access --mode=manual" - id: "credo_verification" action: "Verify Credo compliance improvement" agent: "quality-gate-enforcer.v1" inputs: ["apps/**/*.ex"] outputs: [".claude/reports/unsafe-map-access/credo_results.md"] condition: "manual_guidance_generation.success" gate: "credo_check" - id: "test_execution" action: "Run test suite to verify no regressions" agent: "qa-testing-specialist.v1" inputs: ["test/**/*.exs"] outputs: [".claude/reports/unsafe-map-access/test_results.md"] condition: "credo_verification.success" gate: "test_pass" - id: "cleanup" action: "Remove backup files after successful verification" agent: "unsafe-map-access-specialist.v1" inputs: ["apps/**/*.ex.bak"] outputs: [] condition: "test_execution.success" - id: "documentation" action: "Generate comprehensive elimination report" agent: "unsafe-map-access-specialist.v1" inputs: [".claude/reports/unsafe-map-access/*.md"] outputs: [".claude/reports/unsafe-map-access/YYYY-MM-DD-elimination-report.md"] condition: "cleanup.success" - id: "qpd_calculation" action: "Calculate QDP impact and update platform metrics" agent: "quality-gate-enforcer.v1" inputs: [".claude/reports/unsafe-map-access/YYYY-MM-DD-elimination-report.md"] outputs: [".claude/reports/unsafe-map-access/qdp_impact.md"] condition: "documentation.success" policies: ["policies/quality.md"] metadata: priority: 1 enforcement_level: "recommended" quality_gates: ["compilation_check", "credo_check", "test_pass"] estimated_duration: "1-4 hours depending on violation count" automation_ratio: "60% automated, 40% manual guidance"`

## Pipeline Overview

**MISSION**: Systematically eliminate UnsafeMapAccess violations (bracket map access `map[:key]`)
through intelligent hybrid automated/manual approach

**PRIORITY**: P1 - Quality Debt Elimination

**PHASES**: 1. **Reconnaissance**: Scan and classify all violations 2. **Targeting**: Identify
high-density files for maximum impact 3. **Automated Transformation**: Process simple patterns
automatically 4. **Manual Guidance**: Generate guidance for complex patterns 5. **Verification**:
Ensure quality gates pass 6. **Documentation**: Report results and QDP impact

## Detailed Step Descriptions

### Phase 1: Reconnaissance

**Objective**: Scan entire codebase for UnsafeMapAccess violations

**Operations**:

```bash
# Execute analysis
mix run scripts/unsafe_map_access_transformer.exs --analyze --verbose

# Or via command
/eliminate-unsafe-access --mode=analyze
```

**Outputs**: - Total violation count - Pattern complexity breakdown - File density heatmap - QDP
impact estimation

### Phase 2: Complexity Classification

**Objective**: Classify each violation as automatable or manual

**Classification Categories**:

| Category | Pattern | Automation | |----------|---------|------------| | A1 | Simple `map[:key]` |
AUTO | | A2 | Scalar default `map[:key] \|\| 5` | AUTO | | A3 | String key `map["key"]` | AUTO | |
B1 | Nested `struct.field[:key]` | SEMI | | B2 | Conditional `if map[:key]` | SEMI | | C1 | Chained
`map[:a][:b]` | MANUAL | | C2 | Function default `map[:k] \|\| f()` | MANUAL | | C3 | Interpolation
`"#{map[:k]}"` | MANUAL | | C4 | Multi-bracket `map[:a][:b]` | MANUAL | | C5 | Capture `& &1[:key]`
| MANUAL |

**Pattern Reference**: `.aiad/patterns/map-access-safety.md`

### Phase 3: High-Density Targeting

**Objective**: Prioritize files with highest violation density

**Selection Criteria**: - Files with 20+ violations = CRITICAL - Files with 10-20 violations = HIGH
- Files with 5-10 violations = MEDIUM - Files with <5 violations = LOW

**Impact Calculation**:

```
File Impact Score = Violation Count × Complexity Factor
Complexity Factor = (Simple × 1.0) + (Complex × 0.5)
```

### Phase 4: Automated Transformation

**Objective**: Transform simple patterns in batches

**Safety Protocol**: 1. Create backups before modification 2. Transform batch of files 3. Verify
compilation after each batch 4. Rollback on failure 5. Continue to next batch on success

**Batch Configuration**: - Batch size: 50 files (default) - Verification: After each batch -
Rollback: Automatic on compilation failure

### Phase 5: Manual Guidance Generation

**Objective**: Produce actionable guidance for complex patterns

**Output Format**:

```markdown
## Complex Pattern: CHAINED ACCESS

### Location: apps/prismatic_web/lib/navigation.ex:45

**Current**: `socket.assigns[:user]`
**Suggested**: `Map.get(socket.assigns, :user)`
**Context**: LiveView socket assigns
**Risk**: Medium - assigns always a map
**Action**: Safe to transform

---
```

### Phase 6: Verification

**Objective**: Ensure all quality gates pass

**Quality Gates**:

```bash
# Compilation
mix compile --warnings-as-errors --force

# Credo
mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess

# Tests
mix test
```

### Phase 7: Documentation

**Objective**: Generate comprehensive elimination report

**Report Contents**: - Violations eliminated (count and details) - Violations remaining (with manual
guidance) - QDP impact (before/after) - Files modified - Time elapsed - Next steps

## Pipeline Execution Modes

### Full Execution (Recommended)

```bash
# Execute complete pipeline with all phases
/orchestrate "Execute unsafe-map-access-elimination pipeline"
```

### Analysis Only

```bash
# Reconnaissance and classification only
/eliminate-unsafe-access --mode=analyze
```

### Targeted Execution

```bash
# Target specific high-density file
/eliminate-unsafe-access --target=apps/prismatic/lib/module.ex --mode=hybrid
```

### Manual Guidance Only

```bash
# Generate guidance without transformations
/eliminate-unsafe-access --mode=manual
```

## Error Handling & Recovery

### Compilation Failure

**Trigger**: Transformed code fails to compile **Action**: Automatic rollback from backup files
**Recovery**:

```bash
# Manual recovery if needed
find . -name "*.ex.bak" | while read backup; do
  mv "$backup" "${backup%.bak}"
done
mix compile --warnings-as-errors
```

### Credo Violations Increase

**Trigger**: More violations after transformation **Action**: Investigate transformation logic
**Recovery**: Rollback and investigate pattern matching

### Test Failures

**Trigger**: Tests fail after transformation **Action**: Identify affected tests and code
**Recovery**: Fix semantics or rollback specific files

## Integration with Platform

### Commands

- `/eliminate-unsafe-access` - Primary elimination command - `/quality-enforce
scope=unsafe_map_access` - Quality enforcement integration - `/evolve --include-unsafe-access` -
Evolution system integration

### Agents

- `unsafe-map-access-specialist` - Primary specialist agent - `quality-gate-enforcer` - Verification
support - `evolution-analyzer` - Analysis coordination

### Policies

- `policies/quality.md` - UnsafeMapAccess enforcement rules - `policies/security.md` - Security
considerations

### Patterns

- `.aiad/patterns/map-access-safety.md` - Transformation patterns

## Success Metrics

| Metric | Target | Measurement | |--------|--------|-------------| | Elimination rate | 100% simple
patterns | Credo scan before/after | | Automation ratio | >60% | Simple/total violations | |
Regression rate | 0% | Test pass rate | | Compilation | Zero warnings | `mix compile
--warnings-as-errors` | | Documentation | 100% coverage | Report completeness |

## QDP Impact Calculation

```
QDP Before = Violations × 2
QDP After = Remaining Violations × 2
QDP Eliminated = QDP Before - QDP After
QDP Impact = (QDP Eliminated / QDP Before) × 100%
```

**Current Platform State**: - Violations: ~3,132 - QDP: 6,264 - Target: 0 QDP

---

**Pipeline Priority**: P1 - Quality Debt Elimination **Agent Dependency**:
unsafe-map-access-specialist **Quality Gates**: Compilation + Credo + Tests **Automation Level**:
Hybrid (60% auto, 40% manual guidance) **Estimated Duration**: 1-4 hours depending on violation
count

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
