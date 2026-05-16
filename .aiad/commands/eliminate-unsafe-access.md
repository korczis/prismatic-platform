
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

**MANDATORY FIRST ACTION** (binding for `/eliminate-unsafe-access`):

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


# Eliminate Unsafe Access Command

**Created**: 2025-11-28
**Pattern Source**: DELTA SQUAD tactical success - hybrid automated/manual transformation
**Classification**: QUALITY DEBT ELIMINATION

---

## Command Specification

```command-spec yaml
command-spec:
  id: "eliminate-unsafe-access"
  name: "/eliminate-unsafe-access"
  version: "1.0.0"
  description: "Systematic UnsafeMapAccess elimination with intelligent automated/manual routing"

  parameters:
    - name: mode
      type: enum
      values: ["analyze", "auto", "manual", "hybrid"]
      default: "hybrid"
      description: "Operation mode - analyze only, auto-transform, manual guidance, or hybrid approach"

    - name: target
      type: string
      default: "high-density"
      description: "Target path, 'high-density' for auto-selection, or 'all' for codebase-wide"

    - name: batch_size
      type: integer
      default: 50
      description: "Number of files to process per batch (auto mode)"

    - name: dry_run
      type: boolean
      default: true
      description: "Preview changes without writing (default: true for safety)"

    - name: verify
      type: boolean
      default: true
      description: "Run compilation verification after each batch"

    - name: output
      type: string
      default: ".claude/reports/unsafe-map-access/"
      description: "Output directory for reports"

  agent: "unsafe-map-access-specialist"

  quality_gates:
    pre_execution:
      - "compilation_check"
      - "git_status_clean"
    post_execution:
      - "compilation_verification"
      - "credo_check"
      - "test_execution"

  examples:
    - name: "Analyze codebase"
      command: "/eliminate-unsafe-access --mode=analyze"
      description: "Scan and report on all UnsafeMapAccess violations"

    - name: "Automated transformation (dry run)"
      command: "/eliminate-unsafe-access --mode=auto --dry-run"
      description: "Preview automated transformations without writing"

    - name: "Execute automated transformations"
      command: "/eliminate-unsafe-access --mode=auto --no-dry-run --batch_size=100"
      description: "Transform simple patterns in batches of 100 files"

    - name: "Target specific file"
      command: "/eliminate-unsafe-access --target=apps/prismatic/lib/module.ex"
      description: "Transform specific file with verification"

    - name: "Manual guidance"
      command: "/eliminate-unsafe-access --mode=manual"
      description: "Generate guidance for complex patterns requiring manual review"

    - name: "Full hybrid approach"
      command: "/eliminate-unsafe-access --mode=hybrid --no-dry-run"
      description: "Execute automated transforms + generate manual guidance"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage Guide

### Mode: analyze

Scans the codebase and generates a comprehensive report on UnsafeMapAccess violations.

**Output includes**:
- Total violation count
- Pattern complexity breakdown (simple vs complex)
- High-density file identification
- QDP impact calculation
- Automation ratio estimation

**Example**:
```bash
/eliminate-unsafe-access --mode=analyze

# Output:
# ======================================================================
# ANALYSIS COMPLETE
# ======================================================================
# Total files scanned:    1,459
# Files with violations:  234
# Total violations:       1,847
#
# PATTERN COMPLEXITY BREAKDOWN:
#   Simple (automatable):  1,203 (65.1%)
#   Complex (manual):      644 (34.9%)
#
# QDP Impact:             3,694 (1,847 x 2 QDP each)
# Automatable QDP:        2,406
# Manual Review QDP:      1,288
```

### Mode: auto

Executes automated transformations on simple patterns only.

**Safety features**:
- Dry-run mode by default
- Backup files created before modification
- Compilation verification after each batch
- Automatic rollback on failure

**Example**:
```bash
# Preview changes
/eliminate-unsafe-access --mode=auto --dry-run

# Execute transformations
/eliminate-unsafe-access --mode=auto --no-dry-run --batch_size=50 --verify
```

### Mode: manual

Generates detailed guidance for complex patterns requiring human review.

**Output includes**:
- List of complex patterns by category
- Transformation examples for each category
- Priority ordering by file density
- Suggested approach for each pattern type

**Example**:
```bash
/eliminate-unsafe-access --mode=manual

# Output:
# MANUAL TRANSFORMATION GUIDANCE
# ==============================
#
# CHAINED ACCESS PATTERNS (234 occurrences):
#   apps/prismatic_web/lib/components/navigation.ex:45
#     socket.assigns[:user] -> Map.get(socket.assigns, :user)
#
# CAPTURE SHORTHAND PATTERNS (89 occurrences):
#   apps/prismatic/lib/entity/processor.ex:128
#     Enum.map(items, & &1[:name]) -> Enum.map(items, &Map.get(&1, :name))
```

### Mode: hybrid

Combines automated transformation with manual guidance generation.

**Workflow**:
1. Analyze codebase for all violations
2. Execute automated transformations for simple patterns
3. Generate guidance for complex patterns
4. Verify all quality gates
5. Generate comprehensive report

**Example**:
```bash
/eliminate-unsafe-access --mode=hybrid --no-dry-run --verify
```

---

## Integration Points

### Agent Coordination

```yaml
primary_agent: unsafe-map-access-specialist
supporting_agents:
  - quality-gate-enforcer      # Verification
  - evolution-analyzer         # Analysis support
  - context-preservation       # Documentation
```

### Quality Gate Integration

```yaml
quality_gates:
  pre_execution:
    compilation_check:
      command: "mix compile"
      blocking: true

    git_status_clean:
      command: "git status --porcelain"
      recommendation: true  # Warning only

  post_execution:
    compilation_verification:
      command: "mix compile --warnings-as-errors --force"
      blocking: true

    credo_check:
      command: "mix credo --strict --only Credo.Check.Regression.UnsafeMapAccess"
      blocking: true

    test_execution:
      command: "mix test"
      blocking: true
```

### Pipeline Integration

Can be used as a step in larger elimination pipelines:

```yaml
pipeline: quality-debt-elimination
step: unsafe_map_access_elimination
  command: "/eliminate-unsafe-access --mode=hybrid --no-dry-run"
  depends_on: ["compilation_baseline"]
  required_for: ["quality_score_improvement"]
```

---

## Best Practices

### Recommended Workflow

1. **Start with analysis**: Always run `--mode=analyze` first
2. **Review high-density files**: Focus on files with 20+ violations
3. **Execute in batches**: Use `--batch_size=50` for safe incremental progress
4. **Verify continuously**: Always use `--verify` flag
5. **Document decisions**: Complex patterns inform future automation

### Safety Checklist

- [ ] Run `git status` - ensure clean working directory
- [ ] Run analysis mode first
- [ ] Start with dry-run
- [ ] Verify batch size is reasonable (50-100)
- [ ] Have rollback plan ready
- [ ] Run full test suite after completion

### When to Use Each Mode

| Situation | Recommended Mode |
|-----------|------------------|
| Initial assessment | `analyze` |
| High simple pattern ratio (>70%) | `auto` |
| High complex pattern ratio (>50%) | `manual` |
| Balanced codebase | `hybrid` |
| Single file fix | `--target=path/to/file.ex` |

---

## Output Reports

### Analysis Report

Generated in: `.claude/reports/unsafe-map-access/YYYY-MM-DD-analysis.md`

Contents:
- Violation summary
- Pattern complexity breakdown
- File density heatmap
- QDP impact calculation
- Automation recommendations

### Transformation Report

Generated in: `.claude/reports/unsafe-map-access/YYYY-MM-DD-transformation.md`

Contents:
- Files modified
- Patterns transformed
- Patterns skipped (complex)
- Verification results
- QDP eliminated

### Manual Guidance Report

Generated in: `.claude/reports/unsafe-map-access/YYYY-MM-DD-manual-guidance.md`

Contents:
- Complex patterns by category
- Transformation examples
- Priority ordering
- Estimated effort

---

## Error Handling

### Common Issues

| Error | Cause | Resolution |
|-------|-------|------------|
| Compilation failure | Transformation broke code | Automatic rollback from .bak files |
| Regex match failure | Complex pattern not detected | Report as complex, manual review |
| Backup exists | Previous run incomplete | Remove .bak files or restore |

### Recovery Procedure

```bash
# If transformation fails, restore from backups:
find . -name "*.ex.bak" | while read backup; do
  original="${backup%.bak}"
  mv "$backup" "$original"
  echo "Restored: $original"
done

# Verify restoration:
mix compile --warnings-as-errors
```

---

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Elimination rate | 100% of simple patterns | Credo violation count |
| Regression rate | 0% | Test pass rate |
| Automation ratio | >60% | Simple/total patterns |
| Verification coverage | 100% | Post-batch compilation |

---

**Command Priority**: P1 - Quality Debt Elimination
**Agent Dependency**: unsafe-map-access-specialist
**Quality Gates**: Compilation + Credo + Tests
**Automation Level**: Hybrid (intelligent routing)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
