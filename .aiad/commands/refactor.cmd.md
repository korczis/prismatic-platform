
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

**MANDATORY FIRST ACTION** (binding for `/refactor`):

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


# /refactor - Command Specification

**Command**: `/refactor` **Agent**: `refactoring-coordinator` **Category**: intelligence
**Priority**: normal

## Description

Safe refactoring with multi-agent analysis, zero-downtime migration, and comprehensive safety
guarantees

## Command Specification

`command-spec yaml command-spec: id: "refactor" name: "/refactor" version: "1.0.0" agent: "refactoring-coordinator" invocation: prefix: "/" argument_hint: "[TARGET] [GOAL]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, MultiEdit, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/refactor.md" migrated_at: "2025-11-13T20:33:01.439608Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **refactoring-coordinator** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/refactor "storage-adapter-interface simplify"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🔄 /refactor - Safe Refactoring Command

| Attribute | Value | |-----------|-------| | **Classification** | CODE TRANSFORMATION & MIGRATION |
| **Operational Authority** | Multi-Agent Refactoring + Safety Validation | | **Mission Type** |
Safe Code Transformation | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** |
REFACTORED CODE + MIGRATION + TESTS |

Multi-agent refactoring with comprehensive safety guarantees, zero-downtime migration, and rollback
capabilities.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Target** | $1 (module, component, or system to
refactor) | | **Goal** | $2 (simplify, extract, performance, modernize, etc.) | | **Agent
Discovery** | AUTOMATIC (architecture + QA + domain experts) | | **Safety Level** | MAXIMUM
(comprehensive validation and rollback) |

## Command Workflow

```
USER INPUT: /refactor "storage-adapter-interface simplify"
    ↓
PHASE 1: IMPACT ANALYSIS
    ├── Identify all affected code
    ├── Map dependencies (callers + callees)
    ├── Analyze breaking change risk
    ├── Identify test coverage gaps
    ├── Assess migration complexity
    └── Present impact report
    ↓
PHASE 2: AGENT DISCOVERY & PLANNING
    ├── Discover architecture experts
    ├── Select domain specialists
    ├── Include QA team (mandatory)
    ├── Generate refactoring plan
    └── Present plan to user for approval
    ↓
PHASE 3: REFACTORING STRATEGY
    ├── Choose refactoring approach
    │   ├── Big-bang (all at once)
    │   ├── Strangler fig (gradual replacement)
    │   ├── Branch by abstraction
    │   └── Feature toggle
    ├── Plan migration phases
    ├── Define rollback triggers
    └── User validates strategy
    ↓
PHASE 4: CODE TRANSFORMATION
    ├── Execute refactoring in phases
    ├── Update all affected files
    ├── Maintain backward compatibility
    ├── Generate adapter/shim code
    └── Document all changes
    ↓
PHASE 5: SAFETY VALIDATION
    ├── Run full test suite
    ├── Generate new tests for changes
    ├── Performance comparison
    ├── Security analysis
    └── Contract validation
    ↓
PHASE 6: MIGRATION PREPARATION
    ├── Generate migration guide
    ├── Create rollback plan
    ├── Prepare deployment steps
    ├── Document breaking changes
    └── Deliverable: Complete refactoring package
```

## Agent Discovery Algorithm

**Refactoring Team Selection** based on target and goal:

1. **Architecture Expertise** (40%): - Always include: Architecture coordinator for domain - Pattern
experts: Design pattern specialists - Migration specialists: For large-scale refactorings

2. **Domain Matching** (35%): - "storage" → storage-core-architect, database-core-specialist -
"LiveView" → phoenix-liveview-specialist, ui-consistency-coordinator - "OSINT" →
analytics-intelligence-commander, intel-osint-specialist

3. **QA & Safety** (25%): - Always include: qa-review-specialist (mandatory) - Always include:
qa-testing-specialist (mandatory) - Performance: backend-performance-engineer

## Refactoring Patterns Supported

### 1. Extract Component

```
BEFORE:
  MonolithModule (1000 LOC, multiple responsibilities)

AFTER:
  CoreModule (200 LOC, focused)
  FeatureAModule (300 LOC, extracted)
  FeatureBModule (300 LOC, extracted)
  SharedUtils (200 LOC, extracted)
```

### 2. Simplify Interface

```
BEFORE:
  def complex_function(arg1, arg2, arg3, arg4, opts \\ [])

AFTER:
  def simplified_function(params)
  # Where params = %{required: ..., optional: ...}
```

### 3. Performance Optimization

```
BEFORE:
  Enum.map(list, fn x -> ... end)
  |> Enum.filter(fn x -> ... end)

AFTER:
  Flow.from_enumerable(list, stages: 4)
  |> Flow.map(fn x -> ... end)
  |> Flow.filter(fn x -> ... end)
```

### 4. Modernize Code

```
BEFORE:
  @behaviour OldBehaviour

AFTER:
  use ModernMacro
  # With default implementations
```

## Usage Examples

### Example 1: Simplify Storage Interface

```bash
/refactor "storage-adapter-interface simplify"
```

**Impact Analysis**: - **Affected Modules**: 12 adapters, 45 calling modules - **Test Coverage**:
87% (needs improvement) - **Breaking Changes**: Medium risk - **Migration Effort**: 1-2 weeks

**Refactoring Plan**:

**Strategy**: Strangler Fig Pattern 1. Create new simplified interface alongside old one 2. Migrate
adapters one-by-one 3. Migrate callers gradually 4. Deprecate old interface 5. Remove old interface
(after 2 releases)

**Phase 1: New Interface** (Week 1)

```elixir
# Old interface (keep for compatibility)
defmodule PrismaticStorage.Adapter.Old do
  @callback get(adapter :: pid(), key :: term()) :: {:ok, term()} | {:error, term()}
  @callback put(adapter :: pid(), key :: term(), value :: term(), opts :: keyword()) :: :ok | {:error, term()}
  @callback delete(adapter :: pid(), key :: term()) :: :ok | {:error, term()}
end

# New simplified interface
defmodule PrismaticStorage.Adapter do
  @callback get(key :: term()) :: {:ok, term()} | {:error, term()}
  @callback put(key :: term(), value :: term()) :: :ok | {:error, term()}
  @callback delete(key :: term()) :: :ok | {:error, term()}

  # Adapter is now implicit via process context
end
```

**Phase 2: Migration** (Week 1-2)

```elixir
# Adapter implementation using new interface
defmodule PrismaticStorageETS.Adapter do
  use PrismaticStorage.Adapter  # New interface

  def get(key) do
    # Implementation without explicit adapter param
  end
end

# Backward compatibility shim
defmodule PrismaticStorageETS.AdapterOld do
  @behaviour PrismaticStorage.Adapter.Old

  def get(adapter, key) do
    # Delegate to new implementation
    PrismaticStorageETS.Adapter.get(key)
  end
end
```

**Phase 3: Caller Migration** - Update callers module-by-module - Run tests after each module -
Maintain old API as deprecated

**Rollback Plan**: - Keep old interface for 2 releases - Monitor error rates - If errors spike > 1%,
halt migration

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

**Benefits**: - Reduced code duplication (450 LOC → 120 LOC shared) - Single source of truth for
navigation - Easier to maintain and update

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

**Performance Improvement**: - Before: 27,000 sources in 15 minutes - After: 27,000 sources in 90
seconds - **Improvement**: 10x faster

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

- **Impact Analysis**: 2-5s (dependency scanning) - **Agent Discovery**: <500ms (architecture + QA
experts) - **Refactoring Planning**: 5-15s (strategy generation) - **Code Transformation**: Varies
(5 min to 2 weeks) - **Validation**: 10-30s (tests + performance)

## Related Commands

- `/refactor` → `/test` (ensure comprehensive test coverage) - `/refactor` → `/doc` (update
documentation) - `/fix` → `/refactor` (fix then improve design) - `/code` → `/refactor` (implement
then optimize)

## Configuration

**Customize via flags**:

```bash
/refactor "target goal" --strategy=strangler --phases=3 --safety=maximum
```

**Flags**: - `--strategy=[bigbang|strangler|branch|toggle]` - Migration strategy - `--phases=N` -
Number of migration phases - `--safety=[maximum|high|medium]` - Safety level - `--auto-test` - Run
tests automatically after each phase

## Tips for Best Results

1. **Small Steps**: Prefer multiple small refactorings over one large 2. **Test First**: Ensure
comprehensive test coverage before refactoring 3. **Backward Compatibility**: Maintain compatibility
during migration 4. **Monitor**: Track error rates and performance during rollout 5. **Rollback
Ready**: Always have a rollback plan

**Good Examples**:

```bash
/refactor "storage-adapter-interface simplify"
/refactor "navigation-components extract-shared"
/refactor "osint-pipeline performance --strategy=strangler --phases=3"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/refactor.md - **Migrated**:
2025-11-13T20:33:01.440943Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
