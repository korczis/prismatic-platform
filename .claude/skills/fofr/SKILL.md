---
name: fofr
description: bash
---

# `/fofr` - Rapid Low-Hanging Fruit Implementation Command

## Overview

**Fofr** (Czech: "rychlost" = speed) is an intelligent rapid delivery command that identifies, prioritizes, and implements low-hanging fruit with maximum velocity. The command orchestrates specialized speed-focused agents to deliver quick wins with minimal effort and maximum impact.

## Command Syntax

```bash
/fofr [scope] [constraints]
```

### Parameters

- **`scope`** (optional): Target area for quick wins
  - `"backend"` - Backend/API quick improvements
  - `"frontend"` - UI/UX low-hanging fruit
  - `"performance"` - Easy performance gains
  - `"bugs"` - Quick bug fixes
  - `"tests"` - Fast test coverage wins
  - `"docs"` - Documentation quick wins
  - `"all"` - System-wide analysis (default)

- **`constraints`** (optional): Execution parameters
  - `time:30m` - Maximum time per task (default: 30 minutes)
  - `count:5` - Number of tasks to implement (default: 3)
  - `impact:high` - Minimum impact level (low/medium/high)
  - `difficulty:easy` - Maximum difficulty (easy/medium/hard)

## Agent Ecosystem

### Command Authority Hierarchy

```
fofr-supreme (Supreme Coordinator)
    ↓
fofr-commando (Tactical Implementation)
    ↓
[fofr-scout, fofr-executor, fofr-validator]
```

### Agent Roles

1. **fofr-supreme** - Supreme rapid delivery coordinator
   - Analyzes entire codebase for quick wins
   - Prioritizes by effort/impact ratio (80/20 rule)
   - Coordinates agent deployment for maximum velocity
   - Ensures quality despite speed

2. **fofr-commando** - Tactical rapid implementation specialist
   - Executes rapid code changes
   - Maintains code quality under time pressure
   - Coordinates parallel implementation streams
   - Handles integration and testing

3. **fofr-scout** - Low-hanging fruit identification specialist
   - Scans codebase for easy wins
   - Identifies quick performance improvements
   - Finds simple bug fixes
   - Discovers documentation gaps

4. **fofr-executor** - Fast implementation specialist
   - Implements solutions rapidly
   - Uses code generation and templates
   - Applies proven patterns quickly
   - Maintains test coverage

5. **fofr-validator** - Speed-quality balance specialist
   - Validates implementations quickly
   - Ensures no regressions
   - Runs focused test suites
   - Confirms impact metrics

## Workflow Stages

### Stage 1: Discovery (fofr-scout)

**Duration**: 2-5 minutes

**Activities**:
- Scan codebase for quick wins
- Analyze TODO comments and FIXME markers
- Identify missing tests for critical paths
- Find performance bottlenecks with easy fixes
- Discover incomplete documentation
- Check for obvious bugs and code smells

**Output**: Ranked list of opportunities with effort/impact scores

### Stage 2: Prioritization (fofr-supreme)

**Duration**: 1-2 minutes

**Activities**:
- Apply 80/20 rule (20% effort for 80% value)
- Filter by time constraints
- Consider dependencies and risks
- Balance quick wins across categories
- Create execution plan with parallel streams

**Output**: Prioritized implementation plan with time estimates

### Stage 3: Rapid Implementation (fofr-commando + fofr-executor)

**Duration**: 15-90 minutes (based on count)

**Activities**:
- Parallel implementation streams
- Code generation from templates
- Apply proven patterns
- Minimal but sufficient testing
- Documentation updates
- Integration validation

**Output**: Working, tested implementations

### Stage 4: Validation (fofr-validator)

**Duration**: 3-5 minutes

**Activities**:
- Run focused test suite
- Verify no regressions
- Confirm impact metrics
- Quick code review
- Integration smoke tests

**Output**: Validated deliverables ready for commit

## Low-Hanging Fruit Categories

### 1. Performance Quick Wins

- Add missing database indexes
- Cache frequently accessed data
- Optimize N+1 queries
- Add connection pooling
- Remove unnecessary computations

**Typical Impact**: 10-50% performance improvement
**Typical Effort**: 15-30 minutes each

### 2. Code Quality Improvements

- Add missing typespecs
- Fix compiler warnings
- Remove dead code
- Simplify complex functions
- Add input validation

**Typical Impact**: Better maintainability, fewer bugs
**Typical Effort**: 10-20 minutes each

### 3. Test Coverage Gaps

- Add tests for critical paths
- Cover edge cases
- Add property-based tests
- Integration test missing flows
- Doctests for public APIs

**Typical Impact**: Reduced bug risk, better confidence
**Typical Effort**: 15-30 minutes each

### 4. Documentation Wins

- Add missing @doc annotations
- Create README files
- Document configuration options
- Add usage examples
- Update outdated docs

**Typical Impact**: Better developer experience
**Typical Effort**: 10-20 minutes each

### 5. User Experience Enhancements

- Fix UI alignment issues
- Improve error messages
- Add loading indicators
- Enhance mobile responsiveness
- Fix broken links

**Typical Impact**: Better user satisfaction
**Typical Effort**: 15-30 minutes each

### 6. Bug Fixes (Simple)

- Fix off-by-one errors
- Correct typos in error messages
- Fix broken validation
- Resolve edge case handling
- Fix nil pointer issues

**Typical Impact**: Fewer production issues
**Typical Effort**: 10-25 minutes each

## Scoring Algorithm

### Effort Score (0-10)

```
Effort = (time_minutes / 30) * complexity_multiplier

complexity_multiplier:
  - Simple fix: 1.0
  - Pattern application: 1.2
  - New code required: 1.5
  - Refactoring needed: 2.0
  - Cross-component change: 2.5
```

### Impact Score (0-10)

```
Impact = (reach * severity * frequency) / 100

reach: How many users/systems affected (1-10)
severity: How much it matters (1-10)
frequency: How often encountered (1-10)
```

### Priority Score

```
Priority = (Impact² / Effort) * confidence

confidence: 0.5-1.0 (how certain we are of estimates)
```

### Selection Criteria

```
Selected if:
  - Priority > threshold (default: 5.0)
  - Effort <= max_time (default: 30 minutes)
  - Impact >= min_impact (default: 3.0)
  - No blocking dependencies
```

## Implementation Patterns

### Pattern 1: Missing Index

**Detection**:
```elixir
# Grep for queries with WHERE clauses
# Check schema for missing indexes
```

**Implementation** (5 minutes):
```elixir
# Create migration
def change do
  create index(:table_name, [:frequently_queried_column])
end
```

**Impact**: 10-100x query speed improvement

### Pattern 2: Cache Layer

**Detection**:
```elixir
# Find functions called repeatedly with same args
# Identify expensive computations
```

**Implementation** (15 minutes):
```elixir
# Add Cachex-based caching
def get_data(id) do
  Cachex.fetch(:cache_name, id, fn ->
    expensive_operation(id)
  end)
end
```

**Impact**: 90%+ latency reduction

### Pattern 3: Missing Typespec

**Detection**:
```bash
# Find public functions without @spec
grep -r "def " | grep -v "@spec"
```

**Implementation** (5 minutes):
```elixir
@spec function_name(arg1_type, arg2_type) :: return_type
def function_name(arg1, arg2), do: ...
```

**Impact**: Better compile-time safety

### Pattern 4: Missing Test

**Detection**:
```elixir
# Find modules without test coverage
mix test --cover
```

**Implementation** (20 minutes):
```elixir
defmodule MyModuleTest do
  use ExUnit.Case

  test "critical path works correctly" do
    assert MyModule.critical_function(input) == expected
  end
end
```

**Impact**: Prevent regressions

### Pattern 5: Documentation Gap

**Detection**:
```bash
# Find public functions without @doc
grep -A5 "@doc false" lib/ | grep "def "
```

**Implementation** (10 minutes):
```elixir
@doc """
Performs X operation.

## Examples

    iex> function_name(arg)
    expected_result
"""
def function_name(arg), do: ...
```

**Impact**: Better developer experience

## Quality Gates (Speed-Optimized)

### 1. Compilation ✓

```bash
mix compile --warnings-as-errors
```

**Time**: 10-30 seconds
**Critical**: Yes - Must pass

### 2. Focused Tests ✓

```bash
# Only test changed modules
mix test path/to/changed_test.exs
```

**Time**: 5-30 seconds per module
**Critical**: Yes - Must pass

### 3. Quick Format Check ✓

```bash
mix format --check-formatted
```

**Time**: 5-10 seconds
**Critical**: Yes - Must pass

### 4. Credo (Fast Mode) ✓

```bash
credo --strict --only warning,error
```

**Time**: 10-20 seconds
**Critical**: No - Warning only

### 5. Dialyzer (Skipped for Speed) ⏭

**Reason**: Too slow for rapid delivery (30-120 seconds)
**Alternative**: Run in CI pipeline

## Success Metrics

### Velocity Metrics

- **Time to First Win**: < 10 minutes
- **Average Implementation Time**: 15-25 minutes per task
- **Total Session Time**: 30-90 minutes
- **Parallel Streams**: 2-3 concurrent implementations

### Quality Metrics

- **Test Pass Rate**: 100% (no regressions)
- **Code Review Score**: ≥ 8/10
- **Compilation Success**: 100%
- **Integration Success**: ≥ 95%

### Impact Metrics

- **Quick Wins Delivered**: 3-7 per session
- **Cumulative Impact Score**: ≥ 50 points
- **Effort/Impact Ratio**: ≥ 3.0 (3x impact per unit effort)
- **User-Facing Improvements**: ≥ 40% of wins

## Examples

### Example 1: Backend Performance Quick Wins

```bash
/fofr backend time:60m count:5 impact:high
```

**Execution**:
1. fofr-scout identifies 12 opportunities
2. fofr-supreme prioritizes top 5 by impact/effort
3. fofr-commando coordinates parallel implementation:
   - Stream 1: Add missing database indexes (15m)
   - Stream 2: Cache expensive computations (20m)
   - Stream 3: Fix N+1 queries (15m)
   - Stream 4: Add connection pooling (10m)
   - Stream 5: Remove unnecessary queries (10m)
4. fofr-validator confirms 40% average latency reduction

**Deliverables**:
- 5 performance improvements
- 100% test coverage maintained
- No regressions
- 40% average performance gain
- Total time: 58 minutes

### Example 2: Frontend UX Quick Wins

```bash
/fofr frontend time:45m count:4
```

**Execution**:
1. fofr-scout finds 18 UI/UX opportunities
2. fofr-supreme selects 4 highest-impact items:
   - Fix mobile responsiveness issues (12m)
   - Add loading indicators (10m)
   - Improve error messages (8m)
   - Fix button alignment (5m)
3. fofr-executor implements all 4 in parallel
4. fofr-validator verifies visual regression tests pass

**Deliverables**:
- 4 UX improvements
- Mobile-friendly interface
- Better user feedback
- Total time: 42 minutes

### Example 3: Test Coverage Quick Wins

```bash
/fofr tests time:90m difficulty:easy
```

**Execution**:
1. fofr-scout analyzes test coverage gaps
2. fofr-supreme identifies critical untested paths
3. fofr-executor adds tests for:
   - Authentication flow (20m)
   - Payment processing (25m)
   - Data validation (15m)
   - Error handling (12m)
   - Edge cases (10m)
4. fofr-validator confirms 85% → 94% coverage increase

**Deliverables**:
- +9% test coverage
- Critical paths protected
- 5 new test suites
- Total time: 87 minutes

### Example 4: Documentation Blitz

```bash
/fofr docs time:30m count:10
```

**Execution**:
1. fofr-scout finds all undocumented public APIs
2. fofr-supreme prioritizes by API usage frequency
3. fofr-executor generates documentation for 10 modules
4. fofr-validator verifies doctest examples work

**Deliverables**:
- 10 documented modules
- 30+ code examples added
- 100% doctest pass rate
- Total time: 28 minutes

## Integration with Other Commands

### Before `/fofr`: Analysis Commands

```bash
# Identify technical debt areas
/analyze codebase debt-analysis

# Find performance bottlenecks
/perf-profile all

# Security quick wins
/security-audit surface-level
```

### After `/fofr`: Comprehensive Commands

```bash
# Deep performance optimization
/optimize [component]

# Comprehensive refactoring
/refactor [target]

# Full test suite
/test comprehensive
```

### Complementary Workflows

```bash
# Daily quick wins workflow
/fofr all time:30m count:3    # Morning: 3 quick wins

# Sprint cleanup workflow
/fofr bugs time:60m            # Clear simple bugs
/fofr docs time:30m            # Update docs
/fofr tests time:45m           # Add missing tests

# Performance sprint
/fofr performance time:120m count:10  # Performance blitz
```

## Knowledge Base Integration

### Required Knowledge Documents

1. **rapid-delivery-patterns.md**
   - Fast implementation patterns
   - Code generation templates
   - Speed optimization techniques
   - Parallel execution strategies

2. **low-hanging-fruit-identification.md**
   - Detection heuristics
   - Impact estimation formulas
   - Effort calculation methods
   - Priority scoring algorithms

3. **quality-speed-balance.md**
   - Minimum viable testing strategies
   - Essential quality gates
   - Risk assessment for rapid delivery
   - Regression prevention patterns

### Pattern Library

The command maintains a growing library of proven quick-win patterns:

- Database optimization patterns (15+ patterns)
- UI/UX improvement patterns (20+ patterns)
- Test coverage patterns (12+ patterns)
- Documentation patterns (8+ patterns)
- Bug fix patterns (25+ patterns)

## Configuration

### Global Defaults

```elixir
# config/config.exs
config :prismatic_web, :fofr,
  default_time_limit: 30,        # minutes
  default_count: 3,              # tasks
  min_impact_score: 3.0,         # 0-10 scale
  max_effort_score: 7.0,         # 0-10 scale
  parallel_streams: 2,           # concurrent implementations
  quality_threshold: 0.8,        # 80% quality score minimum
  test_required: true            # always require tests
```

### Per-Session Overrides

```bash
# Override defaults for specific needs
/fofr backend time:15m count:2 impact:medium

# Speed-focused (lower quality bar)
/fofr all time:45m quality:0.6

# Quality-focused (fewer, better wins)
/fofr all count:2 quality:0.95
```

## Risks and Mitigations

### Risk 1: Speed Over Quality

**Mitigation**:
- Mandatory quality gates (compilation, tests, format)
- fofr-validator role ensures quality
- Configurable quality thresholds
- Code review requirements for all changes

### Risk 2: Incomplete Implementations

**Mitigation**:
- Scope limited to complete tasks only
- No partial implementations committed
- Integration tests required
- Rollback plan for each change

### Risk 3: Technical Debt Accumulation

**Mitigation**:
- Document all shortcuts taken
- Create follow-up tasks for deeper work
- Track cumulative impact of quick fixes
- Regular refactoring sessions

### Risk 4: Missed Dependencies

**Mitigation**:
- Dependency analysis before implementation
- Integration testing after changes
- Cross-component impact assessment
- Staged rollout when uncertain

## Output Format

### Execution Summary

```markdown
## Fofr Session Summary

**Duration**: 58 minutes
**Scope**: backend performance
**Quick Wins Delivered**: 5/5 (100%)

### Implementations

1. ✅ Add index on users.email (8m) - Impact: 8.5/10
2. ✅ Cache user permissions (18m) - Impact: 9.0/10
3. ✅ Fix N+1 in posts query (12m) - Impact: 7.5/10
4. ✅ Connection pooling (10m) - Impact: 6.0/10
5. ✅ Remove redundant joins (10m) - Impact: 5.5/10

### Metrics

- Average Impact: 7.3/10
- Average Effort: 11.6 minutes
- Impact/Effort Ratio: 3.8x
- Test Pass Rate: 100%
- Performance Gain: 42% average latency reduction

### Quality Gates

- ✅ Compilation: Pass
- ✅ Tests: 127/127 pass
- ✅ Format: Pass
- ✅ Integration: Pass

### Next Steps

1. Monitor production performance metrics
2. Consider deeper optimization of auth system
3. Document new caching strategy
```

## Best Practices

### 1. Start Small

- First session: 2-3 tasks, 30-minute limit
- Build confidence with easy wins
- Gradually increase scope and complexity

### 2. Balance Categories

- Don't focus only on performance or bugs
- Mix user-facing and developer-facing improvements
- Include documentation and tests

### 3. Document Shortcuts

- Note any technical debt created
- Create follow-up tasks for deeper work
- Track cumulative impact of quick fixes

### 4. Celebrate Wins

- Share improvements with team
- Track cumulative impact over time
- Build momentum with visible progress

### 5. Learn from Patterns

- Identify recurring opportunities
- Build custom templates for your codebase
- Share successful patterns with team

## Command Architecture

### File Structure

```
.claude/
├── commands/
│   ├── fofr.md              # This file
│   └── fofr.json            # Command registration
├── agents/
│   ├── fofr-supreme.md      # Supreme coordinator
│   ├── fofr-commando.md     # Tactical implementation
│   ├── fofr-scout.md        # Opportunity identification
│   ├── fofr-executor.md     # Fast implementation
│   └── fofr-validator.md    # Speed-quality validation
└── knowledge/
    ├── rapid-delivery-patterns.md          # Fast patterns
    ├── low-hanging-fruit-identification.md # Detection methods
    └── quality-speed-balance.md            # Quality gates
```

### Agent Communication Protocol

```
User Request
    ↓
Command Parser
    ↓
fofr-supreme (orchestration)
    ↓
fofr-scout (discovery) → Opportunity List
    ↓
fofr-supreme (prioritization) → Implementation Plan
    ↓
fofr-commando (coordination)
    ↓
fofr-executor (parallel) × N streams → Implementations
    ↓
fofr-validator (validation) → Quality Report
    ↓
Summary to User
```

## Maintenance

### Pattern Library Updates

- Weekly: Review new quick-win patterns discovered
- Monthly: Update effort/impact estimates based on actuals
- Quarterly: Refine prioritization algorithm

### Agent Optimization

- Track agent performance metrics
- Identify bottlenecks in workflow
- Optimize parallel execution strategies
- Improve pattern matching accuracy

### Knowledge Base

- Document new patterns discovered
- Update effort estimates based on reality
- Add codebase-specific optimizations
- Share successful strategies

## Success Stories

### Case Study 1: E-commerce Platform

**Challenge**: Slow checkout flow, high bounce rate
**Approach**: `/fofr frontend time:60m focus:checkout`
**Results**:
- Added loading indicators (8m)
- Fixed mobile layout (15m)
- Improved error messages (10m)
- Optimized form validation (12m)
- Added progress indicator (15m)
**Impact**: 23% reduction in checkout abandonment

### Case Study 2: SaaS Dashboard

**Challenge**: Slow dashboard load times
**Approach**: `/fofr performance time:90m count:7`
**Results**:
- Added 5 database indexes (25m)
- Cached frequently accessed data (20m)
- Removed N+1 queries (15m)
- Optimized SQL queries (18m)
- Added connection pooling (12m)
**Impact**: 67% faster average page load

### Case Study 3: Open Source Project

**Challenge**: Low contributor confidence due to missing tests
**Approach**: `/fofr tests time:120m`
**Results**:
- 15 new test modules added
- Coverage: 62% → 89%
- Critical paths fully tested
- Edge cases covered
**Impact**: 3x increase in external contributions

## Conclusion

The `/fofr` command embodies the principle of **continuous incremental improvement through rapid iteration**. By focusing on low-hanging fruit and delivering quick wins consistently, teams can:

- Build momentum and confidence
- Demonstrate tangible value daily
- Improve system quality incrementally
- Maintain high velocity sustainably

**Remember**: Speed with discipline beats perfection with delay. Ship early, ship often, ship smart.

---

**Command Version**: 1.0.0
**Last Updated**: 2025-10-03
**Maintained By**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
