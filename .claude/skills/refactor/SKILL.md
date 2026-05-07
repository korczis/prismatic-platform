---
"name": "refactor"
"description": "Safe refactoring with multi-agent analysis, zero-downtime migration, and comprehensive safety guarantees"
"argument-hint": "[TARGET] [GOAL]"
"allowed-tools": "Task, Read, Write, Edit, MultiEdit, Grep, Glob, Bash"
"version": "1.0.0"
"category": "developer-experience"
"classification": "CODE TRANSFORMATION & MIGRATION"
"operational-authority": "Multi-Agent Refactoring + Safety Validation"
"mission-type": "Safe Code Transformation with Zero-Downtime Migration"
"auto-routing": "INTELLIGENT EXPERT DISCOVERY"
"output": "REFACTORED CODE + MIGRATION GUIDE + ROLLBACK PLAN + TEST SUITE"
"requires-user-input": "true"
"interactive": "true"
"estimated-duration": "10-60 minutes"
"success-metrics": "All tests passing, performance maintained or improved, zero regressions"
"quality-gates": "Impact analysis, safety validation, test coverage, performance comparison"
---

## Core Workflow

When `/refactor` is invoked with "$ARGS" (a target description like "extract common patterns from controllers"):

### Step 1: Understand the Target
- Parse $ARGS to identify what to refactor
- Read the target files/modules
- Identify the specific smell: duplication, long functions, god module, tight coupling, etc.

### Step 2: Analyze Impact
- Use Grep to find all callers of functions being refactored
- Identify test files that cover the target code
- Assess risk: how many files will change?

### Step 3: Plan the Refactoring
- Describe the transformation clearly (before -> after)
- List all files that need to change
- Identify the safe order of changes (dependencies first)

### Step 4: Execute
- Apply changes in dependency order
- After EACH file change, run `mix compile` to catch errors immediately
- Never change behavior - refactoring preserves semantics

### Step 5: Verify
- Run `mix compile --warnings-as-errors`
- Run `mix test` for all affected test files
- Compare before/after behavior is identical

### Step 6: Report
Output: What was refactored, why, files changed, tests passing.

Key rules:
- NEVER change behavior during refactoring
- If tests fail, the refactoring is wrong - fix or revert
- Prefer small, incremental changes over big-bang rewrites

---

### Example 2: Extract Shared Components
```bash
/refactor "navigation-components extract-shared"
```

**Goal**: Extract common navigation patterns into reusable components

**Refactoring Plan**:

**Before**:
```elixir
# Duplicated in multiple LiveView modules
def render(assigns) do
  ~H"""
  <nav class="bg-white border-b border-gray-200">
    <div class="px-4 mx-auto max-w-7xl sm:px-6 lg:px-8">
      <!-- Duplicated navigation HTML -->
    </div>
  </nav>
  """
end
```

**After**:
```elixir
# Extracted component
defmodule PrismaticWeb.Components.Navigation do
  use Phoenix.Component

  def main_nav(assigns) do
    ~H"""
    <nav class="bg-white border-b border-gray-200">
      <.nav_content items={@items} current_path={@current_path} />
    </nav>
    """
  end
end

# Usage in LiveView
def render(assigns) do
  ~H"""
  <.main_nav items={@nav_items} current_path={@current_path} />
  """
end
```

**Benefits**:
- Reduced code duplication (450 LOC → 120 LOC shared)
- Single source of truth for navigation
- Easier to maintain and update

---

### Example 3: Performance Refactoring
```bash
/refactor "osint-pipeline performance"
```

**Goal**: 10x performance improvement

**Before**:
```elixir
def enrich_sources(sources) do
  sources
  |> Enum.map(&validate_source/1)
  |> Enum.filter(&valid?/1)
  |> Enum.map(&enrich_metadata/1)
  |> Enum.map(&fetch_details/1)  # Slow HTTP calls
end
```

**After**:
```elixir
def enrich_sources(sources) do
  sources
  |> Flow.from_enumerable(stages: 8)
  |> Flow.map(&validate_source/1)
  |> Flow.filter(&valid?/1)
  |> Flow.map(&enrich_metadata/1)
  |> Flow.partition()
  |> Flow.map(&fetch_details_async/1)  # Parallel HTTP calls
  |> Enum.to_list()
end
```

**Performance Improvement**:
- Before: 27,000 sources in 15 minutes
- After: 27,000 sources in 90 seconds
- **Improvement**: 10x faster

---

## Safety Guarantees

### Pre-Refactoring Checklist
```
✓ Full test suite passing
✓ Git branch created
✓ Impact analysis complete
✓ Rollback plan documented
✓ Migration phases defined
```

### During Refactoring
```
✓ Run tests after each phase
✓ Maintain backward compatibility
✓ Document all changes
✓ Performance monitoring
✓ Error rate monitoring
```

### Post-Refactoring Validation
```
✓ All tests passing
✓ Performance maintained/improved
✓ No new warnings
✓ Documentation updated
✓ Migration guide complete
```

## Quality Gates

Every refactoring must pass:

```
GATE 1: IMPACT ANALYSIS
├── All affected code identified
├── Dependency map complete
├── Test coverage assessed
├── Migration effort estimated
└── PASS/FAIL

GATE 2: SAFETY VALIDATION
├── All tests passing
├── No regressions introduced
├── Performance maintained or improved
├── Security not compromised
└── PASS/FAIL

GATE 3: MIGRATION READINESS
├── Migration guide complete
├── Rollback plan documented
├── Breaking changes documented
├── Deployment steps clear
└── PASS/FAIL

GATE 4: DOCUMENTATION
├── Code changes documented
├── API changes documented
├── Architecture diagrams updated
├── Examples updated
└── PASS/FAIL
```

## Deliverable Structure

```
refactoring-deliverable-[target]-[timestamp]/
├── analysis/
│   ├── impact-analysis.md
│   ├── dependency-map.md
│   ├── risk-assessment.md
│   └── coverage-gaps.md
├── plan/
│   ├── refactoring-strategy.md
│   ├── migration-phases.md
│   ├── timeline-estimate.md
│   └── rollback-triggers.md
├── code/
│   ├── phase-1/ (refactored files)
│   ├── phase-2/ (refactored files)
│   └── adapters/ (compatibility shims)
├── tests/
│   ├── new-tests/
│   ├── updated-tests/
│   └── test-results.txt
├── migration/
│   ├── MIGRATION-GUIDE.md
│   ├── breaking-changes.md
│   ├── deployment-steps.md
│   └── rollback-plan.md
├── performance/
│   ├── before-benchmarks.txt
│   ├── after-benchmarks.txt
│   └── comparison-report.md
└── REFACTORING-SUMMARY.md
```

## Performance

- **Impact Analysis**: 2-5s (dependency scanning)
- **Agent Discovery**: <500ms (architecture + QA experts)
- **Refactoring Planning**: 5-15s (strategy generation)
- **Code Transformation**: Varies (5 min to 2 weeks)
- **Validation**: 10-30s (tests + performance)

## Related Commands

- `/refactor` → `/test` (ensure comprehensive test coverage)
- `/refactor` → `/doc` (update documentation)
- `/fix` → `/refactor` (fix then improve design)
- `/code` → `/refactor` (implement then optimize)

## Configuration

**Customize via flags**:
```bash
/refactor "target goal" --strategy=strangler --phases=3 --safety=maximum
```

**Flags**:
- `--strategy=[bigbang|strangler|branch|toggle]` - Migration strategy
- `--phases=N` - Number of migration phases
- `--safety=[maximum|high|medium]` - Safety level
- `--auto-test` - Run tests automatically after each phase

## Tips for Best Results

1. **Small Steps**: Prefer multiple small refactorings over one large
2. **Test First**: Ensure comprehensive test coverage before refactoring
3. **Backward Compatibility**: Maintain compatibility during migration
4. **Monitor**: Track error rates and performance during rollout
5. **Rollback Ready**: Always have a rollback plan

**Good Examples**:
```bash
/refactor "storage-adapter-interface simplify"
/refactor "navigation-components extract-shared"
/refactor "osint-pipeline performance --strategy=strangler --phases=3"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
